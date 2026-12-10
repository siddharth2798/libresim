extends RefCounted
## GFC 700 navigation modes of the Cessna 208B, closed loop with the real FDM, NavRadios and Gps on the NavDatabase
## (tests/c208_ap_rig.gd): NAV intercepts and tracks a VOR radial and a GPS leg (armed white in HDG, captured, tracked), APR
## captures the localizer and the glide slope of a real ILS in the sim (VABB 27) and flies them to 200 ft, with the pilot
## setting the power for 100 KIAS.

const FT := 0.3048
const NM := 1852.0

var _rigs: Array = []
var _db: NavDatabase


func teardown() -> void:
	for r in _rigs:
		r.free_all()
	_rigs.clear()


func _nav_db() -> NavDatabase:
	if _db == null:
		_db = NavDatabase.new()
	return _db


func _rig(p: Vector2, alt_m: float, hdg: float, kias: float, o := {}) -> C208ApRig:
	var r := C208ApRig.new(_nav_db(), p.x, p.y, alt_m, hdg, kias, o)
	_rigs.append(r)
	return r


## Words the lateral column showed, in order (armed ones as "armed:<word>").
func _watch(seen: Array) -> void:
	for w in ["armed:" + str(Props.get_v("ap/fma/lateral_armed", "")), str(Props.get_v("ap/fma/lateral", ""))]:
		if w != "armed:" and w != "" and not w in seen:
			seen.append(w)


func test_nav_intercepts_and_tracks_a_vor_radial() -> String:
	var vor := {}
	for v in _nav_db().vors:
		if absf(float(v.mhz) - 116.6) < 0.01 or vor.is_empty():
			vor = v
	if vor.is_empty():
		return "no VOR in the NavDatabase"
	var c := deg_to_rad(90.0 + float(vor.var_deg))  # the 090 radial, true
	var along := Vector2(sin(c), cos(c))
	var left := Vector2(-cos(c), sin(c))
	var start := Vector2(vor.x, vor.y) + along * 8.0 * NM + left * 2.0 * NM
	var r := _rig(start, float(vor.h) + 6000.0 * FT, rad_to_deg(c) + 30.0, 140.0, {"cdi_src": 1})
	Props.set_v("controls/nav1/freq_mhz", float(vor.mhz))
	Props.set_v("controls/nav1/obs_deg", 90.0)
	Props.set_v("controls/g1000/hdg_bug_deg", fposmod(rad_to_deg(c) + 30.0 - Gfc700Inputs.VAR_DEG, 360.0))
	r.step()
	r.press("ap")
	r.press("alt")
	r.press("hdg")
	r.press("nav")
	var seen := []
	var worst := 0.0
	for k in r.ticks(300.0):
		r.step()
		_watch(seen)
		if r.t > 200.0:
			worst = maxf(worst, absf((Vector2(r.f.pos_e, r.f.pos_n) - Vector2(vor.x, vor.y)).dot(Vector2(cos(c), -sin(c)))))
	print("    VOR %s R-090: lateral %s, worst cross-track %.0f m over the last 100 s, %s" % [vor.ident, seen, worst, r.fma()])
	if seen.find("armed:VOR") < 0 or seen.find("VOR") < seen.find("armed:VOR"):
		return "lateral column %s, want VOR armed then VOR" % [seen]
	return "" if worst < 0.15 * NM else "%.0f m off the radial while tracking" % worst


func test_nav_intercepts_and_tracks_a_gps_leg() -> String:
	var target: Variant = _nav_db().position_of("VAPO")
	if target == null:
		return "VAPO not in the NavDatabase"
	var start: Vector2 = target + Vector2(-30.0 * NM, -20.0 * NM)
	var d: Vector2 = (target - start).normalized()
	var crs := rad_to_deg(atan2(d.x, d.y))
	var r := _rig(start, 7000.0 * FT, crs + 35.0, 150.0)
	Props.set_v("controls/gps/target", "VAPO")
	r.step()
	r.gps.plan.from_pos = start + Vector2(d.y, -d.x) * 2.0 * NM  # the leg lies 2 nm right of the aircraft, parallel
	Props.set_v("controls/g1000/hdg_bug_deg", fposmod(crs + 35.0 - Gfc700Inputs.VAR_DEG, 360.0))
	r.press("ap")
	r.press("alt")
	r.press("hdg")
	r.press("nav")
	var seen := []
	var worst := 0.0
	for k in r.ticks(300.0):
		r.step()
		_watch(seen)
		if r.t > 200.0:
			worst = maxf(worst, absf(Props.get_f("avionics/gps/xtk_nm")))
	print("    GPS leg to VAPO: lateral %s, worst cross-track %.3f nm over the last 100 s" % [seen, worst])
	if seen.find("armed:GPS") < 0 or seen.find("GPS") < seen.find("armed:GPS"):
		return "lateral column %s, want GPS armed then GPS" % [seen]
	return "" if worst < 0.1 else "%.2f nm off the leg while tracking" % worst


func test_apr_captures_loc_and_gs_and_tracks_to_200_ft() -> String:
	var st := {}
	for s in _nav_db().ils:
		if str(s.airport) == "VABB" and str(s.runway) == "27":
			st = s
	if st.is_empty():
		return "no VABB 27 ILS"
	var c := deg_to_rad(float(st.course_true))
	var axis := Vector2(sin(c), cos(c))
	var left := Vector2(-cos(c), sin(c))
	var thr := Vector2(st.threshold.x, st.threshold.y)
	var start := thr - axis * 11.0 * NM + left * 1.5 * 1000.0
	var ground := float(st.threshold.h)
	var r := _rig(start, ground + 2000.0 * FT, rad_to_deg(c) + 30.0, 110.0, {"cdi_src": 1, "flaps": 2, "ground_m": ground})
	Props.set_v("controls/nav1/freq_mhz", float(st.mhz))
	Props.set_v("controls/nav1/obs_deg", fposmod(roundf(float(st.course_true) - Gfc700Inputs.VAR_DEG), 360.0))
	Props.set_v("controls/g1000/hdg_bug_deg", fposmod(rad_to_deg(c) + 30.0 - Gfc700Inputs.VAR_DEG, 360.0))
	Props.set_v("controls/g1000/alt_sel_ft", 2000.0)
	r.step()
	r.press("ap")
	r.press("alt")
	r.press("hdg")
	r.press("apr")
	if Props.get_v("ap/fma/lateral_armed") != "LOC" or not str(Props.get_v("ap/fma/vertical_armed")).contains("GS"):
		return "APR did not arm LOC and GS: %s" % r.fma()
	var seen := []
	var vert := []
	var at := {}
	for k in r.ticks(420.0):
		r.step()
		_watch(seen)
		var v := str(Props.get_v("ap/fma/vertical", ""))
		if vert.is_empty() or vert[-1] != v:
			vert.append(v)
		var th := Props.get_f("controls/throttle")  # the pilot: power for 100 KIAS
		Props.set_v("controls/throttle", clampf(th + (100.0 - r.kias()) * 0.02 * C208ApRig.DT, 0.0, 1.0))
		if (r.f.altitude() - ground) / FT < 200.0:
			var p := Vector2(r.f.pos_e, r.f.pos_n)
			var gd := p.distance_to(Vector2(st.gs.x, st.gs.y))
			at = {"xtk": (p - Vector2(st.loc.x, st.loc.y)).dot(Vector2(cos(c), -sin(c))),
				"gs": r.f.altitude() - (float(st.gs.h) + tan(deg_to_rad(float(st.gs_deg))) * gd), "kias": r.kias()}
			break
		if r.crashed:
			break
	print("    ILS VABB 27: lateral %s, vertical %s; at 200 ft: %s, %s" % [seen, vert, at, r.fma()])
	if at.is_empty():
		return "never got down to 200 ft: %s" % r.fma()
	if seen.find("armed:LOC") < 0 or seen.find("LOC") < 0 or vert.find("GS") < 0:
		return "modes: lateral %s, vertical %s; want LOC armed then LOC, and GS" % [seen, vert]
	if absf(at.xtk) > 25.0 or absf(at.gs) > 8.0:
		return "at 200 ft: %.1f m off the localizer (25), %.1f m off the glide path (8)" % [at.xtk, at.gs]
	return "" if Props.get_b("ap/ap1") else "AP dropped out on the approach"
