class_name LandingAids
extends RefCounted
## Helpers for the scripted landing pilot (tests/lesson_pilots.gd, LessonPilots.landing): what the lesson asks for, read
## from its own data (no lesson ids), and the flare. `p` is the probe (ts, pl, st, as in lesson_pilots.gd).

const FLOAT_M := 15.0  # m the flare carries the wheels past where the 3° path meets the runway (flown: 4 to 17 m)
const TD_PITCH := 5.0  # deg nose up at touchdown: main wheels first (a light single's tail clears ~12°)
const HOLD_FT := 6.0  # the hold-off raises the nose to TD_PITCH from this wheel height down
const LATE_PITCH := 2.0  # deg: past the touchdown point the hold-off stops here (main wheels still first)
const LATE_SINK := 150.0  # fpm: past the touchdown point the flare sinks at least this fast (good touchdown band: up to 250)
const TIME_FT := 8.0  # ft: below this wheel height the flare times its sink to reach the ground at the touchdown point


## What the lesson asks for (cached in p.st): flaps = the largest "flaps >=" in any step (2 if none); v_app = the middle
## of a graded approach speed (a grade on a track of ias), else of a step's "ias between", else 65 kt; v_short (short
## final) = v_app capped at 62 kt; vfe = the aircraft's flap limit (limits.vfe_kias, 85 kt if none); aim (see aim()).
static func targets(p: Node) -> Dictionary:
	if p.st.has("targets"):
		return p.st.targets
	var lesson: Dictionary = p.ts._lesson
	var t := {"flaps": 2, "v_app": 65.0, "v_short": 62.0, "vfe": 85.0}
	var ias_tracks := []
	var between := []
	for stp in lesson.get("steps", []):
		for c in stp.get("done", []):
			if str(c[0]) == "flaps" and str(c[1]) == ">=":
				t.flaps = maxi(int(t.flaps), int(c[2]))
			if str(c[0]) == "ias" and str(c[1]) == "between":
				between = c[2]
		for tr in stp.get("track", []):
			if str(tr.metric) == "ias":
				ias_tracks.append(str(tr.name))
	var band := []
	for g in lesson.get("grades", []):
		if str(g.source) == "trk" and str(g.name) in ias_tracks:
			band = g.good
	if band.is_empty():
		band = between
	if band.size() == 2:
		t.v_app = (float(band[0]) + float(band[1])) * 0.5
	t.v_short = minf(float(t.v_app), 62.0)
	t.aim = aim(lesson)
	t.stop = grades_stop(lesson)
	t.late = late_point(lesson)
	var vfe = AircraftDef.current().section("limits").get("vfe_kias", 85.0)  # a number or a table [[flap deg, kt], ...]
	if vfe is Array:
		t.vfe = (vfe as Array).reduce(func(m, e): return minf(m, float(e[1])), 999.0)
	else:
		t.vfe = float(vfe)
	p.st.targets = t
	return t


## Where the 3° path meets the runway (m past the threshold). On an ILS (a track of gs_dots) the glideslope's own aim
## point; else the touchdown the lesson grades (a recorded "along", or "mark" + mark_m), early in its good band, less the
## flare's float; without either, the marker path's aim point (TrainingMarkers.TCH). Only a distance recorded at the
## touchdown (a step done on "wow == 1") counts: a stopping point (short_konkan, strip_aamby grade stop_along first) is
## where the roll ends, not where to put the wheels.
static func aim(lesson: Dictionary) -> float:
	var td := td_point(lesson, 0.3)
	if is_nan(td):
		return TrainingMarkers.TCH / tan(deg_to_rad(3.0))
	return maxf(td - FLOAT_M, 40.0)  # 40 m: the path still crosses the threshold about 7 ft up


## Past this point (m past the threshold, the middle of the graded touchdown band) a flare still floating is put down
## (flare_sink(), late_hold()); far away on an ILS or without a graded touchdown.
static func late_point(lesson: Dictionary) -> float:
	var td := td_point(lesson, 0.5)
	return 1e9 if is_nan(td) else td


## The point `frac` of the way into the good band of the touchdown the lesson grades (m past the threshold), NAN on an
## ILS (a track of gs_dots) or when no distance recorded at the touchdown is graded.
static func td_point(lesson: Dictionary, frac: float) -> float:
	var td_rec := {}  # name -> metric, recorded at the touchdown
	for stp in lesson.get("steps", []):
		for tr in stp.get("track", []):
			if str(tr.metric) == "gs_dots":
				return NAN
		if not _at_touchdown(stp):
			continue
		for r in stp.get("record", []):
			if str(r.metric) in ["along", "mark"]:
				td_rec[str(r.name)] = str(r.metric)
	for g in lesson.get("grades", []):
		var m := str(td_rec.get(str(g.get("name", "")), "")) if str(g.get("source", "")) == "rec" else ""
		if m == "" or not g.get("good") is Array:
			continue
		var lo := float(g.good[0])
		return lo + frac * (float(g.good[1]) - lo) + (float(lesson.get("mark_m", 0.0)) if m == "mark" else 0.0)
	return NAN


## The lesson grades where the aircraft stops (a distance recorded after the touchdown step): a short-field roll-out,
## as the POH flies it: flaps up on the ground (weight onto the wheels) and maximum braking at once.
static func grades_stop(lesson: Dictionary) -> bool:
	var after_td := false
	for stp in lesson.get("steps", []):
		if after_td:
			for r in stp.get("record", []):
				if str(r.metric) == "along":
					return true
		after_td = after_td or _at_touchdown(stp)
	return false


static func _at_touchdown(stp: Dictionary) -> bool:
	var wheels := false
	for c in stp.get("done", []):
		if str(c[0]) == "gs":  # the roll-out step (stopped, wheels down) is not the touchdown
			return false
		wheels = wheels or (str(c[0]) == "wow" and float(c[2]) >= 0.5)
	return wheels


## Height (m above the threshold) the path needs here to clear the ground ahead, between the aircraft and the threshold:
## each point's ground plus a margin that grows with distance (3 m at the threshold, 10 m from 350 m out), carried back
## to the aircraft on a 3° line. A pilot sees a hill short of the runway and flies over it; once past it, the path drops
## back to the aim point. Ground heights only (no trees or roofs: the pilot's floor in lesson_pilots.gd covers them).
static func ground_ahead_height(p: Node, along: float) -> float:
	var rw: Dictionary = p.ts._rw
	var ground: Callable = p.ts.fdm_node.fdm.ground_height
	if along >= 0.0 or rw.is_empty() or not ground.is_valid():
		return 0.0
	var hd := deg_to_rad(float(rw.hdg))
	var u := Vector2(sin(hd), cos(hd))  # east, north along the runway
	var tan3 := tan(deg_to_rad(3.0))
	var out := 0.0
	for i in 12:
		var d := -along * float(i) / 12.0  # m before the threshold
		var pt: Vector2 = (rw.thr as Vector2) - u * d
		var need := float(ground.call(pt.y, pt.x)) - float(rw.elev) + minf(3.0 + 0.02 * d, 10.0)
		out = maxf(out, need + (-along - d) * tan3)
	return out


## agl is the CG's height: the wheels are lower by the CG's height above them (ft, as fbw_sense.gd finds it; cached).
static func gear_ft(p: Node) -> float:
	if not p.st.has("gear_ft"):
		var f: FDM = p.ts.fdm_node.fdm
		var g := 0.0
		for c in f.gear.contacts:
			if c.wheel:
				g = maxf(g, f.mb.body_of(c.pos).z)
		p.st.gear_ft = Units.m_to_ft(g)
	return float(p.st.gear_ft)


## Flare: the sink allowed shrinks with the wheels' height (60 fpm + 25 fpm per ft), so the round-out starts low (about
## 10 ft at a 3° sink) and never levels off high to float. Sink is toward the ground under the wheels (a sloping runway).
## From the attitude at the flare's start the nose rises while the sink is too high and keeps rising as the speed bleeds
## (integral), and drops up to 3° while it sinks too slowly; from HOLD_FT it comes up at least to the touchdown attitude
## (hold-off); power stays on the path until the threshold or 10 ft, then idle. The touchdown is timed to the point the
## lesson wants the wheels on (flare_sink(), late_hold()). end_flare() clears the state once the aircraft is above the flare again.
static func flare(p: Node, s: Dictionary, dt: float) -> void:
	var st: Dictionary = p.st
	if not st.has("fp"):
		st.fp = p.pl.pitch_tgt
		st.fi = 0.0
	var h := maxf(float(s.agl) - gear_ft(p), 0.0)
	var rate := (float(s.agl) - float(st.get("agl_prev", s.agl))) / maxf(dt, 1e-3) * 60.0
	st.agl_prev = s.agl
	st.agl_rate = lerpf(float(st.get("agl_rate", s.vs)), rate, clampf(dt / 0.3, 0.0, 1.0))  # smoothed over ~0.3 s
	var to_go := touch_point(p, "aim") + FLOAT_M - float(s.along)
	var late := float(s.along) >= touch_point(p, "late")
	var vso := float(AircraftDef.current().section("performance").get("vso_kias", 40.0))
	var gs := Props.get_f("fdm/groundspeed_mps")
	var sink_err := -flare_sink(h, to_go, late, gs, float(s.ias), vso) - float(st.agl_rate)  # fpm: + = sinking faster than wanted
	st.fi = clampf(float(st.fi) + 0.008 * maxf(sink_err, -100.0) * dt, 0.0, 8.0)
	# too little sink (high over a runway that falls away): the nose comes down a little to keep descending
	var pitch := clampf(float(st.fp) + 0.02 * sink_err + float(st.fi), float(st.fp) - 3.0, 10.0)
	var hold_to := LATE_PITCH if late_hold(late, float(s.ias), vso) else TD_PITCH
	var hold := lerpf(float(st.fp), hold_to, clampf(1.0 - h / HOLD_FT, 0.0, 1.0))
	p.pl.pitch_tgt = maxf(pitch, hold)
	if h < 10.0 or float(s.along) > 0.0:  # power to idle over the threshold, as taught: the speed bleeds in the flare
		Props.set_v("controls/throttle", 0.0)


## Sink (fpm, + down) the flare asks for at wheel height h_ft, to_go m short of where the wheels should touch (negative:
## past it), `late` once past the middle of the graded touchdown band (late_point()). Normally 60 fpm + 25 per ft. In
## the last TIME_FT, short of the point, no faster than reaches the ground at the point (at least 30 fpm): a float to the
## point instead of touching early. Late, at least LATE_SINK: put it down. Near the stall (below 1.15 Vso) neither: a
## slow aircraft settles on its own and must not be held off or pushed on.
static func flare_sink(h_ft: float, to_go: float, late: bool, gs_mps: float, ias: float, vso: float) -> float:
	var want := 60.0 + 25.0 * h_ft
	if h_ft >= TIME_FT or ias < vso * 1.15:
		return want
	if late:
		return maxf(want, LATE_SINK)
	if to_go > 0.0:
		return clampf(h_ft * 60.0 * maxf(gs_mps, 1.0) / to_go, 30.0, want)
	return want


## Late and still fast (1.15 Vso and up): the hold-off goes only to LATE_PITCH (main wheels first), not TD_PITCH. With
## full flaps TD_PITCH still flies at 55 kt, so holding it floated a Cessna 120 m past its touchdown point.
static func late_hold(late: bool, ias: float, vso: float) -> bool:
	return late and ias >= vso * 1.15


## A distance the crew keeps for the flare (m past the threshold): "aim" (the path's aim point) or "late"
## (late_point()). The Caravan crew keeps them in st, the Cessna crew in st.targets; far away when there are none.
static func touch_point(p: Node, key: String) -> float:
	if p.st.has(key):
		return float(p.st[key])
	if p.st.has("targets"):
		return float(p.st.targets.get(key, 1e9))
	return 1e9


static func end_flare(p: Node) -> void:
	for k in ["fp", "agl_prev", "agl_rate"]:
		p.st.erase(k)
