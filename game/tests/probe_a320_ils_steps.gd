extends RefCounted
## Probe helper of probe_a320_ils.gd: the crew of an A320 ILS approach from 10,000 ft, one step at a time, as the handbook tells
## a player (docs/site/index.html "An ILS from 10,000 ft"). Every action is a cockpit action (FCU buttons, knobs turned then
## pushed or pulled through ControlActions.SETS, the levers, the autobrake); nothing is written behind the cockpit's back. Each
## step checks what the player should see (the FMA, the lights) into `checks`. `managed` = the trap: managed speed and flaps
## early, so the open descent levels above the glide slope; the crew recovers (ALT above, V/S down through the beam).
## Reads one dictionary per tick (`s`, built by the probe).

const VFE := [999.0, 230.0, 215.0, 200.0, 185.0, 177.0]  # lever 0..5 (UP, 1, 1+F, 2, 3, FULL), kt
var intercept_ft := 3000.0  # the ATC descent and go-around altitude; per field at the start (Rules.intercept_ft)
const SLOW_NM := 15.0  # the default start slows to SLOW_KT by here (a usual 210 kt by 15 nm, 180 by 10)
const SLOW_KT := 210.0
const DESCENT_KT := 240.0  # the clean start's descent speed: under VLO, so the gear can go down at once
const VLO_KT := 250.0  # the A320 gear extension limit
const Rules := preload("res://tests/probe_a320_ils_rules.gd")
const FLAP_GAP_S := 6.0  # one flap step at a time
const FULL_NM := 5.0  # FULL inside 5 nm (about 1,600 ft on the path), not at the glide slope capture
const SB_DWELL_S := 3.0  # the speedbrake lever is not moved again within 3 s
const LEVERS := ["controls/throttle", "controls/throttle_1", "controls/throttle_2"]

var managed := false
var own_start := false  # the start screen's In the air: 160 kt, gear down, CONF 2 (managed speed; stay in CONF 2 for the speedbrake)
var step := "start"
var dip_kt := 0.0  # worst speed below the target in OP DES (the first 60 s, the speedbrake going out)
var checks: Array = []  # [step, ok, text]
var log: Array = []
var _t_step := 0.0
var _flaps := 0
var _gear := 0
var _sb := 0.0
var _sb_t := -100.0
var _flap_t := -100.0
var _vs_t := -100.0
var _seen := {}  # FMA words seen, and the once() keys


func say(t: float, msg: String) -> void:
	log.append("ILS %7.1f %s" % [t, msg])
	print(log.back())


func check(t: float, ok: bool, text: String) -> void:
	checks.append([step, ok, text])
	say(t, "%s [%s] %s" % ["OK  " if ok else "FAIL", step, text])


## A button on the FCU pressed to the state `on` (the key toggles it; the light shows what the autoflight accepted).
func button(k: String, on: bool) -> void:
	if Props.get_b("controls/fcu/" + k) != on:
		Props.set_v("controls/fcu/" + k, on)


## A knob push or pull: the same Props writes as the key (ControlActions.SETS).
func knob(action: String) -> void:
	var w: Dictionary = ControlActions.SETS[action]
	for k in w:
		Props.set_v(k, w[k])


## True the first time it is asked with `key` in this step (an action done once, a check made once).
func once(key: String) -> bool:
	var k := step + "/" + key
	if _seen.has(k):
		return false
	_seen[k] = true
	return true


func seen(w: String) -> bool:
	return _seen.has(w)


func _go(next: String, s: Dictionary) -> void:
	step = next
	_t_step = s.t
	say(s.t, "--- step %s (%.1f nm, %.0f ft, %.0f ft above the path, %.0f kt, FMA %s)" % [next, s.dest_nm, s.alt_ft,
		s.alt_ft - s.path_ft, s.ias, s.fma])


func decide(s: Dictionary) -> void:
	for w in [s.thr_fma, s.vert_fma, s.lat_fma, s.appr_fma]:
		for x in str(w).split("\n", false):
			_seen[x] = true
	var dt: float = s.t - _t_step
	if s.lat_fma.begins_with("LOC") and int(Props.get_v("controls/autobrake", 0)) == 0:  # handbook step 5: autobrake MED at LOC
		Props.set_v("controls/autobrake", 2)
		say(s.t, "LOC captured: autobrake MED")
	match step:
		"start":
			_flaps = int(Props.get_v("controls/flaps", 0))
			_gear = int(Props.get_v("controls/gear", 0))
			var want := [1, 3, 160.0] if own_start else [0, 0, 250.0]
			intercept_ft = Rules.intercept_ft(s)  # the start height is above the field (Pune: 11,940 ft MSL)
			check(s.t, _gear == want[0] and _flaps == want[1] and absf(s.alt_ft - Rules.field_ft(s) - 10000.0) < 300.0 and absf(s.ias - want[2]) < 10.0,
				"gear %d, flaps %d, %.0f ft, %.0f kt (FMA %s)" % [_gear, _flaps, s.alt_ft, s.ias, s.fma])
			_go("engage", s)
		"engage": _engage(s, dt)
		"appr": _appr(s, dt)
		"descend": _descend(s, dt)
		"recover": _recover(s, dt)
		"glideslope": _glideslope(s, dt)
		"final": _final(s)
		"goaround": _goaround(s, dt)
		"land": _land(s)
		"rollout":
			if dt > 5.0 and once("decel"):  # ground spoilers out at touchdown, then the autobrake (MED waits 2 s for them)
				var sp: Array = Props.get_v("fdm/spoiler", [])
				check(s.t, not sp.is_empty() and sp.min() > 20.0 and Props.get_b("fdm/autobrake_on"),
					"ground spoilers out and autobrake braking 5 s after touchdown (spoilers %s)" % str(sp))
			if s.gs < 1.0:
				_go("stopped", s)


## 1. ALT knob to the present altitude, levers to CL, A/THR, AP1: FMA SPEED / ALT / HDG.
func _engage(s: Dictionary, dt: float) -> void:
	if once("do"):
		Props.set_v("controls/fcu/alt_ft", roundf(s.alt_ft / 100.0) * 100.0)
		for k in LEVERS:
			Props.set_v(k, AfThrust.CL)
		button("athr", true)
		button("ap1", true)
		say(s.t, "ALT knob to %.0f, levers CL, A/THR on, AP1 on" % Props.get_f("controls/fcu/alt_ft"))
	elif dt > 4.0:
		check(s.t, Props.get_b("ap/ap1") and Props.get_b("ap/athr_active"), "AP1 and A/THR engaged (FMA %s)" % s.fma)
		check(s.t, s.thr_fma == "SPEED" and (s.vert_fma.begins_with("ALT") or Rules.high_field_vs(s)) and s.lat_fma == "HDG", "FMA SPEED / ALT / HDG, got %s" % s.fma)
		_go("appr", s)


## 2. LS on, APPR, AP2: arming APPR tunes the ILS of the runway ahead (no route), LOC and G/S armed, AP1+2.
func _appr(s: Dictionary, dt: float) -> void:
	if once("do"):
		Props.set_v("controls/efis/ls", true)
		button("appr", true)
		button("ap2", true)
		say(s.t, "LS on, APPR, AP2")
	elif dt > 2.0:
		check(s.t, s.misc_fma.find("AP1+2") >= 0, "AP1+2 in column 5, got %s" % s.misc_fma)
		check(s.t, s.vert_fma.ends_with("\nG/S") and s.lat_fma.ends_with("\nLOC"), "G/S and LOC armed, got %s" % s.fma)
		_go("descend", s)


## 3. ALT knob to 3,000 ft and pull: OP DES, THR IDLE. Speed selected 250 kt (pulled), speedbrake by the height above the path.
## The trap (`managed`): SPD pushed and the flaps out on the way down. Next: G/S captured, or ALT above the beam (recover).
func _descend(s: Dictionary, dt: float) -> void:
	if s.dest_nm < IlsPick.LINEUP_NM - 1.0 and once("tuned"):  # with no route the ILS ahead is tuned within 25 nm
		check(s.t, str(Props.get_v("avionics/ils_auto/ident", "")) != "", "APPR tunes the ILS ahead: %s" % s.ils_auto)
	if once("do"):
		Props.set_v("controls/fcu/alt_ft", intercept_ft)
		knob("fcu_alt_pull")
		if managed or own_start:
			knob("fcu_spd_push")
		else:
			Props.set_v("controls/fcu/spd_kt", DESCENT_KT)
			knob("fcu_spd_pull")
		say(s.t, "ALT %.0f pulled, SPD %s" % [intercept_ft, "pushed (managed)" if managed or own_start else "%.0f pulled (selected)" % DESCENT_KT])
		return
	if dt > 3.0 and once("check"):
		check(s.t, s.vert_fma.begins_with("OP DES") and s.thr_fma == "THR IDLE", "FMA THR IDLE / OP DES, got %s" % s.fma)
	if s.vert_fma.begins_with("OP DES") and dt > 2.0 and not managed:
		dip_kt = minf(dip_kt, s.ias - s.spd_tgt_kt)
	if dt > 60.0 and once("dip") and not managed:  # OP DES and the speedbrake at once: the push-over (0.2 g) lets the speed sag a while
		say(s.t, "OP DES with the speedbrake out: worst %.1f kt below the target speed (not a check)" % -dip_kt)
	if not managed and not own_start and s.dest_nm < SLOW_NM and once("slow"):  # slow down by 15 nm, as a crew does
		Props.set_v("controls/fcu/spd_kt", SLOW_KT)
		say(s.t, "%.1f nm: SPD %.0f (selected)" % [s.dest_nm, SLOW_KT])
	if not managed and _gear == 0 and s.alt_ft - s.path_ft > 1000.0 and s.ias < VLO_KT - 5.0:  # high: the gear down early (drag)
		_gear = 1
		Props.set_v("controls/gear", 1)
		say(s.t, "%.0f ft above the path at %.1f nm: gear down early at %.0f kt" % [s.alt_ft - s.path_ft, s.dest_nm, s.ias])
	_speedbrake(s)
	if managed:
		_configure(s)
	if s.vert_fma.begins_with("G/S"):
		_go("glideslope", s)
	elif s.vert_fma.begins_with("ALT\n") and s.alt_ft - s.path_ft > 150.0:
		check(s.t, managed, "levelled at the FCU altitude %.0f ft above the glide slope (expected only in the trap)" % (s.alt_ft - s.path_ft))
		_go("recover", s)


## 3b. Above the beam and level: ALT knob above the aircraft (no ALT capture), speed back to SLOW_KT, V/S down through the beam:
## the path's own sink at this ground speed plus the height above it spread over the distance to RECOVER_TO_NM (worked out again
## every 10 s); G/S captures through the beam. Too close to make it: the stability check at 1,000 ft sends the crew around.
func _recover(s: Dictionary, dt: float) -> void:
	if once("do"):
		Props.set_v("controls/fcu/alt_ft", ceilf((s.alt_ft + 500.0) / 1000.0) * 1000.0)
		Props.set_v("controls/fcu/vs_fpm", Rules.recover_vs(s))
		knob("fcu_vs_pull")
		if s.spd_tgt_kt > SLOW_KT:
			Props.set_v("controls/fcu/spd_kt", SLOW_KT)
			knob("fcu_spd_pull")
		_vs_t = s.t
		say(s.t, "ALT knob to %.0f (above), V/S %.0f pulled, SPD %.0f" % [Props.get_f("controls/fcu/alt_ft"),
			Props.get_f("controls/fcu/vs_fpm"), s.spd_tgt_kt])
		return
	if dt > 3.0 and once("check"):
		check(s.t, s.vert_fma == "V/S\nG/S", "FMA V/S with G/S armed and no ALT armed, got %s" % s.fma.replace("\n", " "))
	if s.t - _vs_t > 10.0:
		_vs_t = s.t
		Props.set_v("controls/fcu/vs_fpm", Rules.recover_vs(s))
	_speedbrake(s)
	_configure(s)
	if s.vert_fma.begins_with("G/S") or s.ra < 1000.0:  # 1,000 ft without G/S: the stable gates fail and it goes around
		_go("glideslope" if s.vert_fma.begins_with("G/S") else "final", s)


## 4. G/S captured (from above): ALT knob to the go-around altitude, SPD pushed (managed: green dot, then each flap speed); gear
## down, flaps as the speed allows, speedbrake while fast; autobrake MED.
func _glideslope(s: Dictionary, dt: float) -> void:
	if once("do"):
		check(s.t, s.vert_fma.begins_with("G/S"), "G/S captured %.1f nm out at %.0f ft, %.0f kt" % [s.dest_nm, s.alt_ft, s.ias])
		Props.set_v("controls/fcu/alt_ft", intercept_ft)
		knob("fcu_spd_push")
		say(s.t, "ALT knob to %.0f (go-around altitude), SPD pushed (managed)" % intercept_ft)
	_speedbrake(s)
	_configure(s)
	if s.ra < 2000.0:
		_go("final", s)


## The speedbrake lever as Rules.speedbrake says; it stays put for SB_DWELL_S after a move (it goes in at once when it must).
func _speedbrake(s: Dictionary) -> void:
	var want := Rules.speedbrake(s, _sb, _flaps)
	if want != 0.0 and s.t - _sb_t < SB_DWELL_S:
		return
	var high: float = s.alt_ft - s.path_ft
	if want != _sb:
		_sb = want
		_sb_t = s.t
		Props.set_v("controls/speedbrake", want)
		say(s.t, "speedbrake %s (%.0f ft above the path, %.0f kt for %.0f)" % ["in" if want == 0.0 else ("half" if want < 1.0 else "full"),
			high, s.ias, s.spd_tgt_kt])


func _configure(s: Dictionary) -> void:
	if _gear == 0 and (s.vert_fma.begins_with("G/S") or _flaps >= 2 or s.ra < 2500.0) and s.ias < 250.0:
		_gear = 1
		Props.set_v("controls/gear", 1)
		say(s.t, "gear down at %.0f kt, %.0f ft" % [s.ias, s.alt_ft])
	var next := mini(_flaps + 1, 5)
	if next != _flaps and s.ias < VFE[next] - 8.0 and (next <= 3 or _gear == 1) and s.t - _flap_t >= FLAP_GAP_S \
			and (next < 5 or s.dest_nm < FULL_NM or s.ra < 1500.0):
		_flaps = next
		_flap_t = s.t
		Props.set_v("controls/flaps", next)
		say(s.t, "flaps %d at %.0f kt (target %.0f), %.0f ft" % [next, s.ias, s.spd_tgt_kt, s.alt_ft])


## 5. Below 2,000 ft: stabilised by 1,000 ft (gear down, CONF 3 or FULL, LOC and G/S, at the approach speed, on the path, sink
## under 1,100 ft/min, speedbrake in), with CAT3 DUAL and the autobrake MED. Not stable: a go-around (TOGA), never a landing.
func _final(s: Dictionary) -> void:
	_speedbrake(s)
	_configure(s)
	if s.ra < 1000.0:
		var gates := Rules.stable_gates(s, _gear, _flaps, Props.get_f("controls/speedbrake"))
		for g in gates:
			check(s.t, gates[g], g)
		check(s.t, s.appr_fma.find("CAT3") >= 0, "CAT3 DUAL at 1,000 ft, got %s" % s.appr_fma)
		check(s.t, int(Props.get_v("controls/autobrake", 0)) == 2, "autobrake MED at 1,000 ft")
		if gates.values().has(false):
			_go("goaround", s)
			return
		Props.set_v("controls/spoilers_armed", true)  # handbook: arm the ground spoilers on final (the autobrake waits for them)
		say(s.t, "ground spoilers armed")
		_go("land", s)


## 5b. Not stable at 1,000 ft: TOGA (SRS from G/S; from any other mode OP CLB to the go-around altitude), flaps one step up,
## gear up with a climb. Ends in "went_around" (the probe reports FAIL: unstable approach) when 1,000 ft above the field again.
func _goaround(s: Dictionary, dt: float) -> void:
	if once("do"):
		for k in LEVERS:
			Props.set_v(k, 1.0)
		Props.set_v("controls/speedbrake", 0.0)
		say(s.t, "not stable at 1,000 ft: GO AROUND, levers TOGA")
	if dt > 2.0 and once("srs") and not s.vert_fma.begins_with("SRS"):
		Props.set_v("controls/fcu/alt_ft", intercept_ft)
		knob("fcu_alt_pull")
		say(s.t, "no SRS (FMA %s): ALT %.0f pulled" % [s.fma, intercept_ft])
	if dt > 3.0 and once("flaps") and _flaps > 0:
		_flaps -= 1
		Props.set_v("controls/flaps", _flaps)
	if dt > 5.0 and s.vs > 500.0 and _gear == 1:
		_gear = 0
		Props.set_v("controls/gear", 0)
		say(s.t, "positive climb: gear up")
	if s.ra > 1000.0 and dt > 10.0:
		_go("went_around", s)


## 6. LAND at 400 ft, FLARE, RETARD (levers to idle), touchdown, ROLL OUT.
func _land(s: Dictionary) -> void:
	if s.thr_fma == "RETARD" and Props.get_f("controls/throttle_1") > 0.0:
		for k in LEVERS:
			Props.set_v(k, 0.0)
		say(s.t, "RETARD: levers to idle at %.0f ft RA" % s.ra)
	if s.wow:
		for w in ["LAND", "FLARE"]:
			check(s.t, _seen.has(w), "%s was shown" % w)
		_go("rollout", s)
