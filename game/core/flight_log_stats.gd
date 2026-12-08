class_name FlightLogStats
extends RefCounted
## The digest's running numbers (flight_log_digest.gd turns them into the summary). Updated at the sample tick from the sampler's
## members and on each event, so the end of the flight is a few dozen string formats and the file is never read back.
## One section = one attempt (F5 / Try again start a new one; reset()). FLAGS are deterministic rule checks that say where to look:
## each is {t, code, text}; a code is flagged once per section except damage and abort rules.
##   limits: hard_fpm (the aircraft's hard-landing sink), side_deg (its side-load damage slip angle), ias_hi (approach speed + 15
##           or the top of the grade's ok band), stop_m (a challenge's red line, 0 = none). A new attempt is a new object.

const GATE_FT := 500.0
const MAX_FLAGS := 14
const UNSTABLE_S := 3.0

var limits := {"hard_fpm": 600.0, "side_deg": 8.0, "ias_hi": 999.0, "stop_m": 0.0}
var n := 0  # samples
var t0 := 0.0  # logger time the section began
var t_end := 0.0
var counts := {}  # event type -> count
var flags: Array = []
var flags_dropped := 0
var ias_max := 0.0
var ias_min := 9999.0
var ias_max_t := 0.0
var ias_min_t := 0.0
var bank_max := 0.0
var gate := {}  # {t, ias, vs, gp_dev, crab}: the first sample below 500 ft AGL on the way down
var app_ias_max := 0.0
var app_ias_min := 9999.0
var sink_max := 0.0  # fpm (positive) below 500 ft AGL before touchdown
var sink_max_t := 0.0
var crab_max := 0.0
var drift_max := 0.0
var gp_max := 0.0
var td := {}  # the landing touchdown record (event fields)
var td_t := -1.0
var landed := false
var stop := {}  # {t, along_m, roll_m, rem_m}
var cross_roll_max := 0.0
var along_last := 0.0
var has_rw := false
var rw_length := 0.0
var unstable_t := 0.0
var _prev_agl := 99999.0
var _unstable_from := -1.0


func flag(t: float, code: String, text: String, once := true) -> void:
	if once:
		for f in flags:
			if f.code == code:
				return
	if flags.size() >= MAX_FLAGS:
		flags_dropped += 1
		return
	flags.append({"t": snappedf(t, 0.1), "code": code, "text": text})


## One sample (the sampler's members), logger time `t`, `dt` since the last sample.
func update(s: FlightLogSampler, t: float, dt: float) -> void:
	n += 1
	t_end = t
	has_rw = s.has_rw
	bank_max = maxf(bank_max, absf(s.bank))
	if s.airborne and s.ias > 30.0:
		if s.ias > ias_max:
			ias_max = s.ias
			ias_max_t = t
		if s.ias < ias_min:
			ias_min = s.ias
			ias_min_t = t
	if s.has_rw:
		along_last = s.along
		if landed:
			cross_roll_max = maxf(cross_roll_max, absf(s.cross))
	var final := s.agl < GATE_FT and not landed and (s.airborne or s.agl > 5.0) and s.gear > 0.5 and s.vs < 0.0
	if final:
		if gate.is_empty() and _prev_agl >= GATE_FT:
			gate = {"t": snappedf(t, 0.1), "ias": snappedf(s.ias, 0.1), "vs": int(s.vs), "gp_dev": snappedf(s.gp_dev, 0.01) if s.has_gp else null, "bank": snappedf(s.bank, 0.1)}
		app_ias_max = maxf(app_ias_max, s.ias)
		app_ias_min = minf(app_ias_min, s.ias)
		if -s.vs > sink_max:
			sink_max = -s.vs
			sink_max_t = t
		crab_max = maxf(crab_max, absf(s.crab))
		drift_max = maxf(drift_max, absf(s.drift))
		if s.has_gp:
			gp_max = maxf(gp_max, absf(s.gp_dev))
		_check_final(s, t, dt)
	_prev_agl = s.agl
	if landed and stop.is_empty() and s.wow and s.gs <= 2.0 and t - td_t > 1.0:
		stop = {"t": snappedf(t, 0.1), "along_m": snappedf(s.along, 1.0) if s.has_rw else null, "rem_m": snappedf(rw_length - s.along, 1.0) if s.has_rw and rw_length > 0.0 else null}
		_check_stop(t)


func _check_final(s: FlightLogSampler, t: float, dt: float) -> void:
	if s.ias > float(limits.ias_hi) and s.agl > 50.0:
		flag(t, "ias_high_below_500", "IAS %d kt at %d ft AGL, above %d kt" % [s.ias, s.agl, limits.ias_hi])
	var unstable := s.agl > 50.0 and (-s.vs > 1200.0 or absf(s.bank) > 20.0 or (s.has_gp and absf(s.gp_dev) > 1.5) or s.ias > float(limits.ias_hi))
	if not unstable:
		_unstable_from = -1.0
		return
	if _unstable_from < 0.0:
		_unstable_from = t
	unstable_t += dt
	if t - _unstable_from >= UNSTABLE_S:
		flag(t, "unstable_below_gate", "unstable from t=%.0f below 500 ft AGL: sink %d fpm, bank %d deg, glide-path %.1f deg, IAS %d kt" % [_unstable_from, -s.vs, s.bank, s.gp_dev, s.ias])


func _check_stop(t: float) -> void:
	var red := float(limits.stop_m)
	if red > 0.0 and stop.along_m != null and float(stop.along_m) > red:
		flag(t, "stop_past_red_line", "stopped %d m past the threshold, the red line is %d m" % [stop.along_m, red])
	if stop.get("rem_m") != null and float(stop.rem_m) < 0.0:
		flag(t, "stop_off_runway_end", "stopped %d m beyond the end of the runway" % -float(stop.rem_m))


## An event of the log: counted, and the ones that carry a flag raise it. `f` is the event's fields.
func on_event(type: String, f: Dictionary, t: float) -> void:
	counts[type] = int(counts.get(type, 0)) + 1
	match type:
		"touchdown":
			_touchdown(f, t)
		"damage":
			flag(t, "damage", str(f.get("msg", "")), false)
		"crash":
			flag(t, "crash", str(f.get("reason", "")))
		"abort":
			flag(t, "abort_rule", "%s" % str(f.get("reason", "")), false)
		"bounce":
			flag(t, "bounce", "bounced %.1f s, up to %d ft" % [f.get("air_s", 0.0), f.get("peak_ft", 0)])
		"slowdown":
			if not bool(f.get("on", false)):
				flag(t, "slowdown", "frame rate under 15 fps for %.0f s (lowest %d fps)" % [f.get("dur_s", 0.0), f.get("min_fps", 0)], false)
		"pause":
			if not bool(f.get("on", true)) and float(f.get("dur_s", 0.0)) > 60.0:
				flag(t, "long_pause", "paused for %.0f s" % f.dur_s, false)
		"result":
			_result(f, t)


func _touchdown(f: Dictionary, t: float) -> void:
	if int(f.get("landing", 0)) != 1:
		return  # a spawn, a roll-on or a second wheel, not the landing
	landed = true
	td = f
	td_t = t
	if float(f.get("sink_fpm", 0.0)) > float(limits.hard_fpm):
		flag(t, "sink_over_hard_landing", "sink %d fpm, the hard-landing limit is %d fpm" % [f.sink_fpm, limits.hard_fpm])
	if float(f.get("slip_deg", 0.0)) > float(limits.side_deg):
		flag(t, "slip_over_damage_line", "slip angle %.1f deg, the side-load damage line is %.0f deg" % [f.slip_deg, limits.side_deg])


func _result(f: Dictionary, t: float) -> void:
	for it in f.get("items", []):
		if it.has("pct") and int(it.pct) < 100:
			flag(t, "item_outside_good_band", "%s = %s%s (%d%%)" % [it.label, it.value, str(it.get("unit", "")), int(it.pct)], false)
