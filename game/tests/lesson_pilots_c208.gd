extends RefCounted
## Scripted turboprop crew for tests/landing_probe.gd (LessonPilots.tick hands a turboprop flight here): flies the Caravan
## lessons through the property tree like the keyboard would. What it does comes from the lesson's own data and the aircraft,
## never from lesson ids:
##   levers   the current step's "done" conditions name them: battery, "ng >=" (starter, released at STARTER_OFF % Ng),
##            condition, reverse, feathered, flaps, throttle
##   speeds   the step's ias gauge target; on the approach performance.vref_kias (+2 above 400 m out); rotate at limits.vr_kias
##   heading  a step's "crab" condition (heading off the runway), else the heading it had when the step began; final: centreline
##   phase    ground (take-off when a step asks for "wow == 0", else taxi / start), climb (a step's "agl >="), level (an "agl
##            between" or "d_alt" step), descent (a "crab" step with flaps), approach (gp_dev / along / touchdown), roll-out
## Pilot kinds (--pilot=): good; hot (fuel in at 5 % Ng: the start lesson must end early); nofeather (never feathers).
## The air phases are tests/c208_crew_air.gd.

const Air := preload("res://tests/c208_crew_air.gd")
const STARTER_OFF := 47.0  # % Ng: starter released (the lesson says 46)
const LIGHT_NG := 13.0  # % Ng: fuel in (above the 12 % the lesson asks for)


static func tick(p: Node, dt: float) -> void:
	var s: Dictionary = p.ts._snapshot()
	var st: Dictionary = p.st
	var run: Dictionary = p.ts.run
	var steps: Array = p.ts._lesson.steps
	var idx := mini(int(run.step), steps.size() - 1)
	var cur: Dictionary = steps[idx]
	if int(st.get("step", -1)) != idx:  # a new step: remember where it began
		st.step = idx
		var rwy: float = float(p.ts._rw.get("hdg", s.hdg))  # near the runway heading: hold it exactly (no drift off the climb-out)
		st.step_hdg = rwy if absf(float(s.crab)) < 15.0 else float(s.hdg)
		st.step_alt = float(s.agl)
	var done: Array = cur.get("done", [])
	var band := find(done, "ias", "between")
	if not band.is_empty():
		st.ias_band = band[2]  # the approach speed a step asks for (a short-field Vapp below vref); kept for the steps after it
	var pilot := str(p.args.get("pilot", "good"))
	if p.t < 0.5:
		return  # the first frames still hold the scene's placeholder state
	levers(s, st, done, pilot)
	p.pl.active = true
	if s.wow < 0.5 and float(s.agl) > 10.0:
		st.flown = true
	if not st.get("flown", false):
		if flies(p.ts._lesson):
			_takeoff_roll(p, s, st, done, dt)
		else:
			_taxi(p, s, st, cur, dt)
		return
	st.wow_t = float(st.get("wow_t", 0.0)) + dt if s.wow > 0.5 else 0.0  # a bounce is not a landing
	if (float(st.wow_t) > 0.4 or st.has("td_t")) and float(s.along) > -50.0 and float(s.agl) < 20.0:
		_rollout(p, s, st, done, dt)
		return
	var w := find(done, "wow")
	if not w.is_empty() and float(w[2]) > 0.5:
		st.landing = true  # from the touchdown step on, a bounce is still the landing: flare, never climb away
	if st.get("landing", false):
		Air.approach(p, s, st, dt)
		return
	Air.fly(p, s, st, cur, dt)


## The first condition on `metric` (with operator `op` when given), [] when the step has none.
static func find(done: Array, metric: String, op := "") -> Array:
	return Air.find(done, metric, op)


## A lesson that takes off (a step waits for the wheels to leave the ground) or starts in the air.
static func flies(lesson: Dictionary) -> bool:
	if str(lesson.get("setup", {}).get("start", "runway")) == "air":
		return true
	for stp in lesson.get("steps", []):
		var c := find(stp.get("done", []), "wow")
		if not c.is_empty() and float(c[2]) < 0.5:
			return true
	return false


## Engine and switch levers the step asks for.
static func levers(s: Dictionary, st: Dictionary, done: Array, pilot: String) -> void:
	if not find(done, "battery").is_empty():
		Props.set_v("controls/electrical/master_bat", true)
		Props.set_v("controls/electrical/master_alt", true)
	var ng := float(s.ng)
	var c := find(done, "ng", ">=")
	if not c.is_empty() and float(c[2]) < 40.0 and not st.get("started", false):
		st.cranking = true
	if st.get("cranking", false):
		var off := ng >= STARTER_OFF
		Props.set_v("controls/starter", not off)
		if off:
			st.cranking = false
			st.started = true
	if pilot == "hot" and st.get("cranking", false) and ng >= 5.0:  # fuel in far too early, whatever the step says
		Props.set_v("controls/condition", 1)
	c = find(done, "condition", ">=")
	if not c.is_empty():
		var want := int(c[2])
		var light := 5.0 if pilot == "hot" else LIGHT_NG
		if want >= 2 or s.running > 0.5 or ng >= light:
			Props.set_v("controls/condition", maxi(int(Props.get_f("controls/condition")), want))
	if not find(done, "condition", "<").is_empty():
		Props.set_v("controls/condition", 0)
	if not find(done, "feathered").is_empty() and pilot != "nofeather":
		Props.set_v("controls/prop_lever", 0.0)
	if not find(done, "ignition").is_empty():
		Props.set_v("controls/ignition", true)


## Lined up: the flaps and condition lever the step asks for first, then full power, the centreline, rotate at Vr.
static func _takeoff_roll(p: Node, s: Dictionary, st: Dictionary, done: Array, dt: float) -> void:
	var pl: Node = p.pl
	var rwy: float = float(p.ts._rw.hdg)
	pl.hdg_tgt = rwy - clampf(float(s.cross) * 1.0, -6.0, 6.0)
	pl.roll_tgt = 0.0
	var fl := find(done, "flaps", ">=")
	var to_flaps := int(fl[2]) if not fl.is_empty() else int(AircraftDef.current().section("start").get("air", {}).get("flaps", 1))
	if int(Props.get_v("controls/flaps", 0)) < to_flaps:
		Props.set_v("controls/flaps", to_flaps)
	if Props.get_f("controls/condition") < 2.0:
		Props.set_v("controls/condition", 2)  # HIGH IDLE for take-off (the checklist)
	if not fl.is_empty() or not find(done, "condition").is_empty():
		return  # the configuration step first
	Props.set_v("controls/parking_brake", false)
	Props.set_v("controls/brake_left", 0.0)
	Props.set_v("controls/brake_right", 0.0)
	st.thr = minf(float(st.get("thr", 0.0)) + dt * 0.4, 1.0)
	Props.set_v("controls/throttle", st.thr)
	var vr := float(AircraftDef.current().section("limits").get("vr_kias", 70.0))
	if s.ias >= vr and not st.has("rot_t"):
		st.rot_t = p.t
	pl.pitch_tgt = minf((p.t - float(st.rot_t)) * 3.0, 8.0) if st.has("rot_t") else 0.0


## On the ground without a take-off (start, taxi): steer the centreline; speed with power, beta and the brakes as the step asks.
static func _taxi(p: Node, s: Dictionary, st: Dictionary, cur: Dictionary, dt: float) -> void:
	var pl: Node = p.pl
	var done: Array = cur.get("done", [])
	var rwy: float = float(p.ts._rw.hdg)
	pl.hdg_tgt = rwy - clampf(float(s.cross) * 2.0, -10.0, 10.0)
	pl.roll_tgt = 0.0
	pl.pitch_tgt = 0.0
	var gs_c := find(done, "gs")
	if gs_c.is_empty() and not st.get("rolling", false):
		return  # a start on the spot: the parking brake stays set
	st.rolling = true
	Props.set_v("controls/parking_brake", false)
	var want := _gauge(cur, "gs", 5.0)
	var r := find(done, "reverse", ">=")
	var brake := 0.0
	if not r.is_empty():
		st.beta = true
		var lo := float(r[2]) + 0.05
		st.rev = clampf(float(st.get("rev", 0.5)) + 0.06 * (float(s.gs) - want) * dt, lo, 0.95)
		Props.set_v("controls/reverse_1", st.rev)
		Props.set_v("controls/throttle", 0.0)
	elif st.get("beta", false):  # stopping after the beta steps: more reverse, then the brakes
		Props.set_v("controls/reverse_1", 0.8 if s.gs > 2.0 else 0.5)
		brake = 1.0 if s.gs < 3.0 else 0.0
	elif not find(done, "throttle", "<=").is_empty():
		Props.set_v("controls/throttle", 0.0)
	else:
		Props.set_v("controls/throttle", 0.08 if s.gs < 3.0 and p.t > 3.0 else 0.0)
	Props.set_v("controls/brake_left", brake)
	Props.set_v("controls/brake_right", brake)


## After touchdown: idle, nose down, reverse while a step asks for it (else beta) above 40 kt, brakes below.
static func _rollout(p: Node, s: Dictionary, st: Dictionary, done: Array, _dt: float) -> void:
	var pl: Node = p.pl
	if not st.has("td_t"):
		st.td_t = p.t
	var since: float = p.t - float(st.td_t)
	pl.air_rudder = s.wow < 0.5  # bounced: the rudder keeps the nose on the runway and a wing down stops the drift (no crab
	pl.hdg_tgt = float(p.ts._rw.hdg) - clampf(float(s.cross) * 1.0, -5.0, 5.0)  # comes back for the second touch)
	pl.roll_tgt = clampf(-8.0 * float(s.drift), -8.0, 8.0) if pl.air_rudder else 0.0
	pl.pitch_tgt = clampf(4.0 - since * 1.5, 0.0, 4.0)
	Props.set_v("controls/throttle", 0.0)
	var rev := 0.0
	if since > 1.0 and s.gs > 40.0 and s.wow > 0.5:
		rev = 1.0 if not find(done, "reverse").is_empty() or st.get("reversed", false) else 0.5
	if rev >= 1.0:
		st.reversed = true
	Props.set_v("controls/reverse_1", rev)
	var b := 1.0 if since > 2.5 and s.gs < 45.0 else 0.0
	Props.set_v("controls/brake_left", b)
	Props.set_v("controls/brake_right", b)


static func _gauge(cur: Dictionary, metric: String, default: float) -> float:
	return Air._gauge(cur, metric, default)
