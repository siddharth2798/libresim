extends RefCounted
## The air phases of the scripted turboprop crew (tests/lesson_pilots_c208.gd): climb, level legs, turns onto a "crab"
## heading, descent, the engine-out glide and the approach to a landing. Targets come from the lesson step and the aircraft
## (see lesson_pilots_c208.gd); `p` is the probe (pl = tests/e2e/e2e_pilot.gd attitude loops, ts, st, t).

const LEVEL_KT := 115.0  # level legs without a speed gauge


## The first condition on `metric` (with operator `op` when given), [] when the step has none.
static func find(done: Array, metric: String, op := "") -> Array:
	for c in done:
		if str(c[0]) == metric and (op == "" or str(c[1]) == op):
			return c
	return []


## The target a step's gauge on `metric` shows, else `default`.
static func _gauge(cur: Dictionary, metric: String, default: float) -> float:
	for g in cur.get("gauges", []):
		if str(g.metric) == metric:
			return float(g.target)
	return default


static func fly(p: Node, s: Dictionary, st: Dictionary, cur: Dictionary, dt: float) -> void:
	var pl: Node = p.pl
	var done: Array = cur.get("done", [])
	pl.air_rudder = false
	pl.hdg_tgt = -1.0
	if _approach(p.ts._lesson, cur):
		approach(p, s, st, dt)
		return
	LandingAids.end_flare(p)
	var rwy: float = float(p.ts._rw.hdg)
	var crab := find(done, "crab")
	var hdg := float(st.get("step_hdg", s.hdg))
	if not crab.is_empty():
		hdg = rwy + (180.0 if str(crab[1]) == "abs>" else (float(crab[2][0]) + float(crab[2][1])) * 0.5)
	pl.roll_tgt = pl.bank_for_track(hdg, 25.0 if not crab.is_empty() else 20.0)
	var v := _gauge(cur, "ias", LEVEL_KT)
	if float(s.agl) > 300.0:  # flaps up only above 300 ft
		_flaps(s, done)
	if s.running < 0.5:  # engine out: power lever idle, the nose holds the glide speed
		Props.set_v("controls/throttle", 0.0)
		_pitch_for(pl, st, s, v, dt)
		return
	var climb := find(done, "agl", ">=")
	if climb.is_empty():
		climb = find(done, "agl", ">")
	var level := find(done, "agl", "between")
	var flap_c := find(done, "flaps", ">=")
	if not climb.is_empty() and level.is_empty() and float(s.agl) < float(climb[2]) + 50.0:
		Props.set_v("controls/throttle", 1.0)
		var low := float(s.agl) < 300.0  # close to the ground: flaps-20 climb speed, never a descent
		_pitch_for(pl, st, s, minf(v, 92.0) if low else (v if v != LEVEL_KT else 104.0), dt)
		if low:
			pl.pitch_tgt = maxf(pl.pitch_tgt, 4.0)
	elif not crab.is_empty() and not flap_c.is_empty() and int(flap_c[2]) >= 2:  # base: down at about 700 fpm
		_pitch_for(pl, st, s, v, dt)
		pl.pitch_tgt = minf(pl.pitch_tgt, 0.0)  # slowing on base must not climb: idle does it
		Props.set_v("controls/throttle", clampf(0.08 + 0.0004 * (-700.0 - float(s.vs)), 0.0, 0.4))
	else:  # level: the nose holds the height, power the speed
		var alt := _gauge(cur, "agl", float(st.get("step_alt", s.agl)))
		if not level.is_empty():
			alt = (float(level[2][0]) + float(level[2][1])) * 0.5
		if not climb.is_empty() and float(climb[2]) > alt:
			alt = float(climb[2]) + 60.0
		var e := alt - float(s.agl)
		st.ai = clampf(float(st.get("ai", 0.0)) + 0.002 * e * dt, -3.0, 3.0)
		pl.pitch_tgt = clampf(2.0 + 0.02 * e - 0.005 * float(s.vs) + float(st.ai), -5.0, 10.0)
		var ve := v - float(s.ias)
		st.thr = clampf(float(st.get("thr", 0.4)) + 0.006 * ve * dt, 0.05, 1.0)
		Props.set_v("controls/throttle", clampf(float(st.thr) + 0.02 * ve, 0.03, 1.0))


## A step that is part of the approach: it names the glide path, the runway or the touchdown, or it is the start of an
## approach lesson that begins in the air (configuration steps before the glide path).
static func _approach(lesson: Dictionary, cur: Dictionary) -> bool:
	var done: Array = cur.get("done", [])
	for m in ["gp_dev", "dist"]:
		if not find(done, m).is_empty():
			return true
	var a := find(done, "along")
	if not a.is_empty() and str(a[1]).begins_with(">"):  # reaching the runway ("along <": flying away from it, downwind)
		return true
	var w := find(done, "wow")
	if not w.is_empty() and float(w[2]) > 0.5:
		return true
	if str(lesson.get("setup", {}).get("start", "")) != "air":
		return false
	for stp in lesson.steps:  # an air start that lands (a glide path or a touchdown step): every step before it is the approach
		var wow := find(stp.get("done", []), "wow")
		if not find(stp.get("done", []), "gp_dev").is_empty() or (not wow.is_empty() and float(wow[2]) > 0.5):
			return true
	return false


## Pitch holds `v` (kt): too fast -> nose up.
static func _pitch_for(pl: Node, st: Dictionary, s: Dictionary, v: float, dt: float) -> void:
	var err := float(s.ias) - v
	st.ip = clampf(float(st.get("ip", 0.0)) + 0.08 * err * dt, -8.0, 8.0)
	pl.pitch_tgt = clampf(1.0 + 0.3 * err + float(st.ip), -12.0, 12.0)


## Flaps up in steps once fast enough when the step asks for them up; down when it asks and the speed allows.
static func _flaps(s: Dictionary, done: Array) -> void:
	var f := int(Props.get_v("controls/flaps", 0))
	var up := find(done, "flaps", "<=")
	if not up.is_empty() and f > int(up[2]):
		if (f >= 2 and s.ias >= 95.0) or (f == 1 and s.ias >= 108.0):
			Props.set_v("controls/flaps", f - 1)
	var dn := find(done, "flaps", ">=")
	if not dn.is_empty() and f < int(dn[2]) and s.ias < 140.0:
		Props.set_v("controls/flaps", f + 1)


## The approach: flaps 20 then FULL, speed with the nose (95 kt, then vref + 2, vref on short final), the 3° path with the
## power lever, the centreline by heading, the flare (LandingAids) over the runway.
static func approach(p: Node, s: Dictionary, st: Dictionary, dt: float) -> void:
	var pl: Node = p.pl
	var rwy: float = float(p.ts._rw.hdg)
	var cross := float(s.cross)
	Props.set_v("controls/reverse_1", 0.0)  # never behind IDLE in the air
	var lim := 45.0 if absf(cross) > 300.0 else 25.0
	pl.roll_tgt = pl.bank_for_track(rwy - clampf(cross * 0.12, -lim, lim), 20.0)
	pl.air_rudder = s.agl < 60.0 and s.along > -300.0
	if pl.air_rudder:
		pl.hdg_tgt = rwy
		pl.roll_tgt = clampf(-8.0 * float(s.drift) - 0.4 * cross, -8.0, 8.0)
	var vref := float(AircraftDef.current().section("performance").get("vref_kias", 78.0))
	var f := int(Props.get_v("controls/flaps", 0))
	if f < 2 and s.ias < 145.0:
		Props.set_v("controls/flaps", 2)
	elif f == 2 and s.ias < 120.0 and (absf(cross) < 400.0 or float(s.gp_dev) > 1.0):
		Props.set_v("controls/flaps", 3)
	var v := 95.0 if f < 3 else (vref if float(s.along) > -400.0 else vref + 2.0)
	if st.has("ias_band") and f >= 2:  # the step's own speed band (short field: Vapp below vref)
		var b: Array = st.ias_band
		v = minf(v, (float(b[0]) + float(b[1])) * 0.5) if f >= 3 else v
	_pitch_for(pl, st, s, v, dt)
	var tg := LandingAids.targets(p)
	var along := float(s.along)
	var h_path := maxf(float(tg.aim) - along, 0.0) * tan(deg_to_rad(3.0))
	var h_err: float = (s.pos.z - float(p.ts._rw.elev)) - h_path
	if along > 0.0:
		h_err = Units.ft_to_m(float(s.agl) - LandingAids.gear_ft(p)) - h_path
	var vs_want := -Props.get_f("fdm/groundspeed_mps") * tan(deg_to_rad(3.0))
	var vs_err := Props.get_f("fdm/vs_mps") - vs_want
	st.ti = clampf(float(st.get("ti", 0.0)) - 0.0006 * h_err * dt, -0.15, 0.3)
	var thr := clampf(0.18 + float(st.ti) - (0.006 * h_err + 0.08 * vs_err), 0.0, 0.8)
	if f < 3 and s.ias > v + 8.0:
		thr = minf(thr, 0.05)  # slowing down for the flaps	if h_err > 20.0 and along < -300.0:
		pl.pitch_tgt = minf(pl.pitch_tgt, 0.0)  # high: never climb to slow down, idle and the flaps do it
	Props.set_v("controls/throttle", thr)
	if s.agl < 25.0 and along > -30.0:
		LandingAids.flare(p, s, dt)
	else:
		LandingAids.end_flare(p)
