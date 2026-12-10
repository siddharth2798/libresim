extends RefCounted
## The air phases of the scripted turboprop crew (tests/lesson_pilots_c208.gd): climb, level legs, turns onto a "crab"
## heading, descent, the engine-out glide and the approach to a landing. Targets come from the lesson step and the aircraft
## (see lesson_pilots_c208.gd); `p` is the probe (pl = tests/e2e/e2e_pilot.gd attitude loops, ts, st, t).

const LEVEL_KT := 115.0  # level legs without a speed gauge
const SPEED_WINDOW_KT := 6.0  # approach: the speed integral runs only below this much above the target
const THR_PATH := 0.35  # approach: power lever a 3° path at vref, flaps FULL, starts from (flown 0.3-0.45; the integral learns it)
const PITCH_PER_POWER := 10.0  # approach: deg of nose per unit of power lever away from the path's power (idle ~ -8°, path ~ -4°)
const LOW_M := 30.0  # approach: wheel height (about 100 ft) below which the nose stops chasing the speed
const LOW_NOSE_DEG := 1.5  # ... and stays at most this far below the approach attitude
const LOW_SPEED_POWER := 0.03  # ... while power makes up the speed: lever per kt below the target
const SINK_ESCAPE_M := 6.0  # approach: m below the path (or the floor) under LOW_M that calls for full power and nose up
const DECRAB_FT := 35.0  # approach: height (ft, agl) the crab is kicked out at, the wing lowered into the wind
const PATH_GAIN := 0.1  # approach: m/s of extra sink (or less) per m above (below) the 3° path
const PATH_VS_MAX := 3.0  # m/s: the most the path correction changes the sink (about 600 fpm)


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


## Pitch holds `v` (kt): too fast -> nose up. `window` (approach): the integral waits until the speed is within that many
## kt above the target, so slowing from far above it does not wind it up (and then overshoot well below the target), and
## the nose answers a speed below the target twice as firmly (slow is the side that hurts).
static func _pitch_for(pl: Node, st: Dictionary, s: Dictionary, v: float, dt: float, window := INF) -> void:
	var err := float(s.ias) - v
	if err < window:
		st.ip = clampf(float(st.get("ip", 0.0)) + 0.08 * err * dt, -8.0, 8.0)
	var kp := 0.6 if window < INF and err < 0.0 else 0.3
	pl.pitch_tgt = clampf(1.0 + kp * err + float(st.get("ip", 0.0)), -12.0, 12.0)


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


## Where the 3° path meets the runway (m past the threshold): the touchdown the lesson grades, early in its good band, less
## the flare's float (LandingAids.FLOAT_M; flown with this crew: about 15-20 m). Only a distance recorded at the touchdown
## (a step done on "wow == 1") counts, not a stopping point; on an ILS or without a graded touchdown, LandingAids.aim().
static func aim(lesson: Dictionary) -> float:
	var td_rec := {}  # name -> metric, recorded at the touchdown
	for stp in lesson.get("steps", []):
		for tr in stp.get("track", []):
			if str(tr.metric) == "gs_dots":
				return LandingAids.aim(lesson)
		var w := find(stp.get("done", []), "wow")
		if w.is_empty() or float(w[2]) < 0.5:
			continue
		for r in stp.get("record", []):
			if str(r.metric) in ["along", "mark"]:
				td_rec[str(r.name)] = str(r.metric)
	for g in lesson.get("grades", []):
		var m := str(td_rec.get(str(g.get("name", "")), ""))
		if m == "" or str(g.get("source", "")) != "rec" or not g.get("good") is Array:
			continue
		var lo := float(g.good[0])
		var td := lo + 0.3 * (float(g.good[1]) - lo) + (float(lesson.get("mark_m", 0.0)) if m == "mark" else 0.0)
		return maxf(td - LandingAids.FLOAT_M, 40.0)  # 40 m: the path still crosses the threshold about 7 ft up
	return LandingAids.aim(lesson)


## The approach: flaps 20 then FULL, speed with the nose (95 kt, then vref + 2, vref on short final), the 3° path to aim()
## with the power lever (a sink command: the path's sink plus a correction back onto it; over a hill short of the runway
## and a floor over rising ground), the centreline by heading, the flare (LandingAids: power IDLE over the threshold).
static func approach(p: Node, s: Dictionary, st: Dictionary, dt: float) -> void:
	var pl: Node = p.pl
	var rwy: float = float(p.ts._rw.hdg)
	var cross := float(s.cross)
	Props.set_v("controls/reverse_1", 0.0)  # never behind IDLE in the air
	var lim := 45.0 if absf(cross) > 300.0 else 25.0
	if absf(cross) < 50.0:  # lined up: a steady offset (a crosswind the track loop leaves) is trimmed out
		st.ci = clampf(float(st.get("ci", 0.0)) + 0.01 * cross * dt, -4.0, 4.0)
	pl.roll_tgt = pl.bank_for_track(rwy - clampf(cross * 0.12 + float(st.get("ci", 0.0)), -lim, lim), 20.0)
	pl.air_rudder = s.agl < DECRAB_FT and s.along > -300.0  # crab down final, kick it out just before the touchdown
	if pl.air_rudder:
		pl.hdg_tgt = rwy
		pl.roll_tgt = clampf(-8.0 * float(s.drift) - 0.4 * cross, -10.0, 10.0)
	var vref := float(AircraftDef.current().section("performance").get("vref_kias", 78.0))
	var f := int(Props.get_v("controls/flaps", 0))
	if f < 2 and s.ias < 145.0:
		Props.set_v("controls/flaps", 2)
	elif f == 2 and s.ias < 120.0 and (absf(cross) < 400.0 or float(s.gp_dev) > 1.0):
		Props.set_v("controls/flaps", 3)
	# vref plus half the gust (the gust over the steady wind, from the flight's own weather)
	var gust_add := maxf(float(Session.setup.get("gust_kt", 0.0)) - float(Session.setup.get("wind_kt", 0.0)), 0.0) * 0.5
	var v := 95.0 if f < 3 else (vref if float(s.along) > -400.0 else vref + 2.0) + gust_add
	if st.has("ias_band") and f >= 3:  # the step's own speed band (short field: Vapp below vref)
		var b: Array = st.ias_band
		v = minf(v, (float(b[0]) + float(b[1])) * 0.5)
	_pitch_for(pl, st, s, v, dt, SPEED_WINDOW_KT)
	# power off, nose down (power on, nose up) at once, before the speed shows it: from the power the path has been taking
	var thr_path := THR_PATH + float(st.get("ti", 0.0))
	pl.pitch_tgt = clampf(pl.pitch_tgt + PITCH_PER_POWER * (float(st.get("thr_cmd", thr_path)) - thr_path), -12.0, 12.0)
	if not st.has("aim"):
		st.aim = aim(p.ts._lesson)
	var along := float(s.along)
	var h_path := maxf(float(st.aim) - along, 0.0) * tan(deg_to_rad(3.0))
	h_path = maxf(h_path, LandingAids.ground_ahead_height(p, along))  # over a hill short of the runway
	var gear_m := Units.ft_to_m(LandingAids.gear_ft(p))
	var wheels_m := Units.ft_to_m(float(s.agl)) - gear_m
	var h_err: float = (s.pos.z - float(p.ts._rw.elev)) - gear_m - h_path  # the wheels against the path to the aim point
	if along > 0.0:
		h_err = wheels_m - h_path
	elif along < -30.0:  # a floor over the ground short of the runway (rising ground): a 1.5° line 4 m up
		h_err = minf(h_err, wheels_m - (4.0 + -along * tan(deg_to_rad(1.5))))
	# the sink the path needs, plus a correction back onto it; power flies that sink and its integral learns the power the
	# path takes (it stops once the sink is right, so a long spell off the path does not wind it up)
	# near the ground a high aircraft does not dive at the runway: the extra sink shrinks with the wheels' height (lands longer)
	var dive := minf(PATH_VS_MAX, 0.3 + 0.03 * maxf(wheels_m, 0.0))
	var vs_cmd := -Props.get_f("fdm/groundspeed_mps") * tan(deg_to_rad(3.0)) - clampf(PATH_GAIN * h_err, -PATH_VS_MAX, dive)
	var vs_err := vs_cmd - Props.get_f("fdm/vs_mps")  # + = sinking faster than wanted: more power
	var thr_raw := THR_PATH + float(st.get("ti", 0.0)) + 0.1 * vs_err
	if (thr_raw > 0.0 or vs_err > 0.0) and (thr_raw < 1.0 or vs_err < 0.0):  # no wind-up against idle or full power
		st.ti = clampf(float(st.get("ti", 0.0)) + 0.03 * vs_err * dt, -0.15, 0.5)
	# close to the ground the nose never dives for speed (a gust lull at the flare height would fly it into the runway): it
	# stays within LOW_NOSE_DEG of the attitude the approach has been flown at, and power makes up a speed below the target
	var low := wheels_m < LOW_M and along > -600.0
	if not low:
		st.att = lerpf(float(st.get("att", pl.pitch_tgt)), pl.pitch_tgt, clampf(dt / 5.0, 0.0, 1.0))
	elif st.has("att"):
		pl.pitch_tgt = maxf(pl.pitch_tgt, float(st.att) - LOW_NOSE_DEG)
		thr_raw += LOW_SPEED_POWER * maxf(v - float(s.ias), 0.0)
		var vso := float(AircraftDef.current().section("performance").get("vso_kias", 50.0))
		if h_err < -SINK_ESCAPE_M and along < 0.0 and float(s.ias) > vso * 1.2:  # sinking well below the path short of the
			thr_raw = 1.0  # runway (a downdraft): full power and the nose up to stop the sink, trading speed above the stall
			pl.pitch_tgt = maxf(pl.pitch_tgt, float(st.att) + 4.0)
	var thr := clampf(thr_raw, 0.0, 1.0)  # full power when the sink (a lee slope) needs it
	if f < 3 and s.ias > v + 8.0:
		thr = minf(thr, 0.05)  # slowing down for the flaps
	if h_err > 20.0 and along < -300.0:
		pl.pitch_tgt = minf(pl.pitch_tgt, 0.0)  # high: never climb to slow down, idle and the flaps do it
	Props.set_v("controls/throttle", thr)
	st.thr_cmd = thr
	if s.agl < 25.0 and along > -30.0:
		LandingAids.flare(p, s, dt)
	else:
		LandingAids.end_flare(p)
