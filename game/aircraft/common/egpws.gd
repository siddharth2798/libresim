class_name Egpws
extends RefCounted
## Enhanced ground proximity warning, modes 1 to 5 and the terrain clearance floor. Pure: no Props, no nodes (gpws_player.gd
## feeds it, voice_arbiter.gd decides what is heard, terrain_ahead.gd is the look-ahead). Feet, ft/min, knots.
## Rules and figures: Honeywell MK V / MK VII EGPWS Pilot Guide 060-4241-000 rev D. Boundary lines the guide only draws (modes
## 1, 2, 3 and 5) are read off as straight lines and agree with the FlyByWire A32NX envelopes. Not in the guide, so libresim's
## own choice: TAKEOFF_*, GS_BIAS_FPM, the closure-rate filter.
##
## step(i, dt) -> Dictionary of the alerts that are on now: alert key -> "again" counter. The counter goes up each time the
## penetration gets 20 % worse; the arbiter speaks an alert when it appears and again when its counter moves.
## Keys: pull_up, terrain, too_low_terrain, too_low_gear, too_low_flaps, sink_rate, dont_sink, glideslope, glideslope_hard.
## i: ra (ft above ground, wheels), alt (ft, barometric), vs (fpm), cas (kt), wow, gear (bool, down and locked),
##   flaps (bool, landing setting), gs_valid, gs_dots (+ = below the beam), loc_dots, toga (bool), field_nm (distance to the
##   nearest aerodrome, INF unknown).

const RA_MIN := 10.0
const RA_MAX := 2450.0
const WORSE := 0.8  # a 20 % smaller margin speaks again
const TAKEOFF_TOP_FT := 1500.0  # the take-off phase ends above this
const TAKEOFF_LONG := [700.0, 60.0]  # or after this many seconds above this height (a circuit)
const GO_AROUND_FT := 245.0
const MTC_TAU := 15.0  # s: the minimum terrain clearance follows 75 % of the radio height averaged over this
const MTC_MAX := 500.0
const GS_BIAS_FPM := 300.0  # sink rate forgiven while coming down onto the beam from above
const CLOSURE_TAU := 1.0
const MODE2_MIN_FPM := 2000.0
const MODE2A_TOP := 1250.0  # with the terrain look-ahead available
const MODE2B_TOP := 789.0
const PULL_UP_AFTER := 1.6  # s of TERRAIN TERRAIN before PULL UP

var takeoff := false  # take-off or low go-around phase: modes 3 and 4C
var closure := 0.0  # ft/min, how fast the ground comes up
var _t_high := 0.0
var _since_liftoff := INF
var _ra := NAN
var _wow := true
var _first := true
var _peak_alt := -INF
var _ra_avg := 0.0
var _mtc := 0.0
var _mode2 := 0.0  # s inside the mode 2 envelope
var _mode2_out := INF  # s since it was left
var _mode2_alt := 0.0
var _again := {}  # key -> [counter, margin at the last call]


func reset() -> void:
	_first = true
	_ra = NAN
	_again.clear()


func step(i: Dictionary, dt: float) -> Dictionary:
	_phase(i, dt)
	var on := {}
	var ra: float = i.ra
	if i.wow or ra < RA_MIN or ra > RA_MAX:
		_mode2 = 0.0
		_mode2_out = INF
	else:
		_mode1(i, on)
		_mode2_step(i, on, dt)
		if takeoff:
			_mode3(i, on)
		_mode4(i, on)
		_mode5(i, on)
		_floor(i, on)
	for k in _again.keys():
		if not on.has(k):
			_again.erase(k)
	return on


## Marks alert `key` on; `margin` shrinks as things get worse.
func _raise(on: Dictionary, key: String, margin: float) -> void:
	if not _again.has(key):
		_again[key] = [0, margin]
	elif margin < float(_again[key][1]) * WORSE:
		_again[key] = [int(_again[key][0]) + 1, margin]
	on[key] = int(_again[key][0])


func _phase(i: Dictionary, dt: float) -> void:
	var ra: float = i.ra
	if _first:
		_first = false
		takeoff = false
		_wow = i.wow
	if not is_nan(_ra) and dt > 0.0:
		var rate := (_ra - ra) / dt * 60.0
		closure = 0.0 if absf(_ra - ra) > 400.0 else lerpf(closure, rate, 1.0 - exp(-dt / CLOSURE_TAU))
	_ra = ra
	_since_liftoff += dt
	var landing: bool = i.gear and i.flaps
	if _wow and not i.wow:
		_since_liftoff = 0.0
		_begin_takeoff(i)
	elif not takeoff and not i.wow and i.toga and ra < GO_AROUND_FT and not landing:
		_begin_takeoff(i)
	_wow = i.wow
	if not takeoff:
		return
	_t_high = _t_high + dt if ra > float(TAKEOFF_LONG[0]) else 0.0
	if ra > TAKEOFF_TOP_FT or _t_high > float(TAKEOFF_LONG[1]) or (landing and ra > GO_AROUND_FT and float(i.vs) < 0.0):
		takeoff = false
	_ra_avg = lerpf(_ra_avg, ra, 1.0 - exp(-dt / MTC_TAU))
	_mtc = minf(maxf(_mtc, 0.75 * _ra_avg), MTC_MAX)


func _begin_takeoff(i: Dictionary) -> void:
	takeoff = true
	_t_high = 0.0
	_peak_alt = i.alt
	_ra_avg = i.ra
	_mtc = 0.0


## Radio height (ft) below which a sink rate (fpm, positive down) gives SINK RATE and PULL UP; -INF = never.
static func mode1_limits(sink: float) -> Vector2:
	if sink <= 1000.0:
		return Vector2(-INF, -INF)
	var pull := 1.3 * sink - 1940.0 if sink < 1700.0 else 0.4 * sink - 410.0
	return Vector2(0.61 * sink - 600.0, pull)


func _mode1(i: Dictionary, on: Dictionary) -> void:
	var sink := -float(i.vs)
	var lim := mode1_limits(sink)
	if float(i.ra) <= lim.y:
		on["pull_up"] = 0
		return
	if i.gs_valid and float(i.gs_dots) < 0.0:  # above the beam: coming down onto it
		lim = mode1_limits(sink - GS_BIAS_FPM * clampf(-float(i.gs_dots), 0.0, 1.0))
	if float(i.ra) <= lim.x:
		_raise(on, "sink_rate", float(i.ra) / lim.x)


## Radio height (ft) below which a closure rate (fpm) is excessive, before the upper limit of the form in use.
static func mode2_limit(rate: float) -> float:
	if rate <= MODE2_MIN_FPM:
		return -INF
	return 0.7937 * rate - 1557.5 if rate < 3500.0 else 0.19166 * rate + 610.0


func _mode2_step(i: Dictionary, on: Dictionary, dt: float) -> void:
	var ra: float = i.ra
	var on_ils: bool = i.gs_valid and absf(float(i.gs_dots)) < 2.0 and absf(float(i.loc_dots)) < 2.0
	var form_b: bool = i.flaps or on_ils or _since_liftoff < 60.0
	var top := MODE2B_TOP if form_b else MODE2A_TOP
	var bottom := 30.0
	if i.flaps:  # landing flaps raise the lower limit with the sink rate (200 ft at 400 fpm to 600 ft at 1,000 fpm)
		bottom = remap(clampf(-float(i.vs), 400.0, 1000.0), 400.0, 1000.0, 200.0, 600.0)
	var inside := ra < minf(mode2_limit(closure), top) and ra > bottom
	if inside:
		_mode2 += dt
		_mode2_out = 0.0
		_mode2_alt = i.alt
		if i.gear and i.flaps:  # configured to land: TERRAIN only
			on["terrain"] = int(_mode2 / 2.0)
		elif _mode2 >= PULL_UP_AFTER:
			on["pull_up"] = 0
		else:
			on["terrain"] = 0
		return
	_mode2 = 0.0
	_mode2_out += dt
	# after the envelope: TERRAIN goes on until the ground stops coming up, 300 ft are gained or 45 s have passed
	if _mode2_out < 45.0 and closure > 0.0 and float(i.alt) < _mode2_alt + 300.0 and not i.flaps:
		on["terrain"] = int(_mode2_out / 2.0) + 1
	else:
		_mode2_out = INF


## Altitude (ft) that may be lost after take-off at radio height `ra`: 10 ft at 30 ft, 143 ft at 1,500 ft.
static func mode3_loss(ra: float) -> float:
	return 0.09 * ra + 7.1


func _mode3(i: Dictionary, on: Dictionary) -> void:
	_peak_alt = maxf(_peak_alt, i.alt)
	var lost := _peak_alt - float(i.alt)
	if float(i.vs) >= 0.0 or (i.gear and i.flaps):
		_peak_alt = i.alt if lost > 0.0 and float(i.vs) > 0.0 else _peak_alt  # climbing again: the loss starts afresh
	elif lost > mode3_loss(i.ra):
		_raise(on, "dont_sink", mode3_loss(i.ra) / lost)


func _mode4(i: Dictionary, on: Dictionary) -> void:
	var ra: float = i.ra
	if ra < 30.0 or (i.gear and i.flaps):
		return
	if takeoff:
		if ra < _mtc:
			_raise(on, "too_low_terrain", ra / _mtc)
	elif not i.gear and not i.flaps:  # 4A
		if ra < 500.0:
			_raise(on, "too_low_gear" if float(i.cas) < 190.0 else "too_low_terrain", ra / 500.0)
	elif ra < 245.0:  # 4B: one of the two is not set
		var key := "too_low_terrain"
		if float(i.cas) < 159.0:
			key = "too_low_flaps" if i.gear else "too_low_gear"
		_raise(on, key, ra / 245.0)


func _mode5(i: Dictionary, on: Dictionary) -> void:
	var ra: float = i.ra
	var dots: float = i.gs_dots
	if not i.gs_valid or not i.gear or takeoff or absf(float(i.loc_dots)) > 2.0 or ra < 30.0:
		return
	var top := remap(clampf(-float(i.vs), 0.0, 500.0), 0.0, 500.0, 500.0, 1000.0)
	if dots >= 2.0 and ra < 300.0 and ra > maxf(-66.66 * dots + 283.33, 30.0):
		on["glideslope_hard"] = 0
	elif dots >= 1.3 and ra < top and ra > maxf(-75.0 * dots + 247.5, 30.0):
		_raise(on, "glideslope", 1.0 / dots)


## Terrain clearance floor (ft) at `nm` from the nearest runway, whatever the configuration: nothing within 1 NM, rising to
## 400 ft at 4 NM, 400 ft to 12 NM, 700 ft from 15 NM.
static func floor_ft(nm: float) -> float:
	if nm < 1.0 or is_inf(nm):
		return 0.0
	if nm < 4.0:
		return remap(nm, 1.0, 4.0, 0.0, 400.0)
	return remap(clampf(nm, 12.0, 15.0), 12.0, 15.0, 400.0, 700.0)


func _floor(i: Dictionary, on: Dictionary) -> void:
	var lim := floor_ft(float(i.get("field_nm", INF)))
	if not takeoff and float(i.ra) < lim and float(i.ra) > 30.0 and float(i.vs) < -100.0 and not on.has("too_low_terrain"):
		_raise(on, "too_low_terrain", float(i.ra) / lim)
