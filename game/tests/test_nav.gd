extends RefCounted
## M7 navigation tests: VOR radial/CDI sense (TO and FROM), DME, ILS localizer & glideslope,
## terrain line-of-sight blocking.

const NM := 1852.0
const FT := 0.3048

var _made: Array = []  # nodes built by _radios(), freed by teardown() (they are never in the tree)


func teardown() -> void:  # run_tests.gd calls this after every test
	for n in _made:
		if is_instance_valid(n):
			n.free()
	_made.clear()


func _radios() -> NavRadios:
	var n := NavRadios.new()
	n._ready()
	var tq := TerrainQuadtree.new()
	_made.append(n)
	_made.append(tq)
	tq.cache = TerrainTileCache.new()
	n.terrain = tq
	Props.set_v("systems/electrical/avionics_powered", true)
	Props.set_v("failures/nav1", false)
	Props.set_v("failures/nav2", false)
	return n


func _vor(n: NavRadios, ident: String) -> Dictionary:
	for v in n.db.vors:
		if v.ident == ident:
			return v
	return {}


func _fly(n: NavRadios, pos: Vector3, heading_deg: float) -> void:
	Props.set_v("fdm/position_enu", pos)
	Props.set_v("fdm/heading_rad", deg_to_rad(heading_deg))
	n._los_t = 0.0
	n._physics_process(0.1)


func test_nav_vor_radial_and_cdi_sense() -> String:
	var n := _radios()
	var v := _vor(n, "BBB")
	if v.is_empty():
		return "BBB VOR missing from navaids.json"
	Props.set_v("controls/nav1/freq_mhz", v.mhz)
	# 20 nm due grid-east of the station at 6000 ft: magnetic radial = 090 + convergence - the station's variation
	# (navaids.json -0.5): 090 - 0.17 + 0.5 = 090.33 at Mumbai (core/mag_field.gd). Grid taken as true gave 090.5.
	var p := Vector3(v.x + 20.0 * NM, v.y, 6000.0 * FT)
	var ll := Geo.to_latlon(float(v.x), float(v.y))
	var want := 90.0 + MagField.convergence_deg(ll.x, ll.y) - float(v.var_deg)
	Props.set_v("controls/nav1/obs_deg", 90.0)
	_fly(n, p, 90.0)
	var radial := Props.get_f("avionics/nav1/radial_deg")
	var tf: int = Props.get_v("avionics/nav1/to_from")
	print("    on radial %.1f, FROM flag %s, DME %.1f nm" % [radial, tf < 0, Props.get_f("avionics/nav1/dme_nm")])
	if absf(wrapf(radial - want, -180, 180)) > 0.05 or absf(radial - 90.0) > 1.0 or tf >= 0:
		return "expected radial %.2f FROM, got %.2f to_from %d" % [want, radial, tf]
	if absf(Props.get_f("avionics/nav1/dme_nm") - 20.0) > 0.5:
		return "DME wrong"
	# FROM, OBS 090: move north of the course (left of track when flying east) -> needle right
	_fly(n, p + Vector3(0, 1.0 * NM, 0), 90.0)
	var c1 := Props.get_f("avionics/nav1/cdi")
	# TO, OBS 270 (flying west to the station): same spot north of track = right of track -> needle left
	Props.set_v("controls/nav1/obs_deg", 270.0)
	_fly(n, p + Vector3(0, 1.0 * NM, 0), 270.0)
	var c2 := Props.get_f("avionics/nav1/cdi")
	print("    1 nm north of the 090 radial: FROM 090 cdi %+.2f, TO 270 cdi %+.2f" % [c1, c2])
	if not (c1 > 0.2 and c2 < -0.2):
		return "CDI sense wrong (FROM %+.2f should be right, TO %+.2f should be left)" % [c1, c2]
	return ""


func test_nav_ils_on_path() -> String:
	var n := _radios()
	var s: Dictionary = {}
	for i in n.db.ils:  # the ILS of Mumbai runway 27, whatever its ident and frequency
		if i.airport == "VABB" and RunwayWaypoints.normalize(str(i.runway)) == "27":
			s = i
	if s.is_empty():
		return "VABB 27 ILS missing (run tools/14_ils.py)"
	Props.set_v("controls/nav2/freq_mhz", s.mhz)
	var th := Vector2(s.threshold.x, s.threshold.y)
	var back := -Vector2(sin(deg_to_rad(s.course_true)), cos(deg_to_rad(s.course_true)))
	# 5 nm final on the extended centreline, on a 3 deg path through the GS antenna point
	var gs := Vector2(s.gs.x, s.gs.y)
	var p2 := th + back * 5.0 * NM
	var alt: float = s.gs.h + tan(deg_to_rad(3.0)) * p2.distance_to(gs)
	_fly(n, Vector3(p2.x, p2.y, alt), s.course_true)
	var cdi := Props.get_f("avionics/nav2/cdi")
	var g := Props.get_f("avionics/nav2/gs")
	print("    5 nm final: LOC %+.2f, GS %+.2f (valid %s)" % [cdi, g, Props.get_b("avionics/nav2/gs_valid")])
	if absf(cdi) > 0.1 or absf(g) > 0.15 or not Props.get_b("avionics/nav2/gs_valid"):
		return "on-path readings off: loc %+.2f gs %+.2f" % [cdi, g]
	_fly(n, Vector3(p2.x, p2.y, alt + 150.0), s.course_true)  # 500 ft high -> fly down
	if Props.get_f("avionics/nav2/gs") > -0.5:
		return "high on the glideslope did not show fly-down"
	return ""


func test_nav_terrain_blocks_vor() -> String:
	var n := _radios()
	var v := _vor(n, "PUN")
	Props.set_v("controls/nav1/freq_mhz", v.mhz)
	# low in the Konkan, west of the Western Ghats escarpment, ~65 km from Pune
	_fly(n, Vector3(-15000.0, -15000.0, 120.0), 90.0)
	var low: bool = Props.get_b("avionics/nav1/valid")
	_fly(n, Vector3(-15000.0, -15000.0, 3000.0), 90.0)
	var high: bool = Props.get_b("avionics/nav1/valid")
	print("    PUN VOR from the Konkan: at 400 ft %s, at 9800 ft %s" % ["received" if low else "blocked", "received" if high else "blocked"])
	if low or not high:
		return "line-of-sight: expected blocked low and received high"
	return ""


## The glide slope transmitter radiates toward the approach: ahead of the antenna along the inbound course only. Old behaviour:
## valid on both sides, a mirror path past the runway that the autopilot captured.
func test_nav_glide_slope_side_of_the_antenna() -> String:
	var g := {"x": 1000.0, "y": 2000.0}
	var bad := []
	for case in [[Vector3(1000.0, 1000.0, 50.0), 0.0, true], [Vector3(1000.0, 3000.0, 50.0), 0.0, false],
			[Vector3(0.0, 2000.0, 50.0), 90.0, true], [Vector3(2500.0, 2050.0, 50.0), 90.0, false]]:
		if NavRadios.gs_ahead(case[0], g, case[1]) != case[2]:
			bad.append("%s course %.0f: ahead %s, want %s" % [case[0], case[1], not case[2], case[2]])
	return "" if bad.is_empty() else "\n".join(bad)


## Kochi 09 (the flight that captured the mirror path 0.8 nm past the threshold): valid 2 nm out, none 1 nm past the threshold.
func test_nav_no_glide_slope_past_the_antenna() -> String:
	var n := _radios()
	var s: Dictionary = {}
	for i in n.db.ils:
		if i.airport == "VOCI" and RunwayWaypoints.normalize(str(i.runway)) == "09":
			s = i
	if s.is_empty():
		return "VOCI 09 ILS missing (run tools/14_ils.py)"
	Props.set_v("controls/nav2/freq_mhz", s.mhz)
	var th := Vector2(s.threshold.x, s.threshold.y)
	var fwd := Vector2(sin(deg_to_rad(s.course_true)), cos(deg_to_rad(s.course_true)))
	var p := th - fwd * 2.0 * NM
	_fly(n, Vector3(p.x, p.y, s.gs.h + tan(deg_to_rad(3.0)) * p.distance_to(Vector2(s.gs.x, s.gs.y))), s.course_true)
	var before := Props.get_b("avionics/nav2/gs_valid")
	p = th + fwd * 1.0 * NM
	_fly(n, Vector3(p.x, p.y, s.gs.h + 80.0), s.course_true)
	var after := Props.get_b("avionics/nav2/gs_valid")
	var loc := Props.get_b("avionics/nav2/valid")
	if not before or after or not loc:
		return "glide slope valid 2 nm out %s (want true), 1 nm past the threshold %s (want false); localizer there %s (want true)" % [
			before, after, loc]
	return ""


## F-14: localizer coverage is 25 NM within 10 deg of the course and 17 NM out to 35 deg (it was 18 NM anywhere within 35).
func test_nav_localizer_coverage_sectors() -> String:
	var nm := 1852.0
	var cases := [[22.0 * nm, 5.0, true], [24.5 * nm, -9.9, true], [22.0 * nm, 20.0, false], [16.5 * nm, 30.0, true],
		[17.5 * nm, -12.0, false], [5.0 * nm, 36.0, false], [26.0 * nm, 0.0, false]]
	for c in cases:
		if NavRadios.loc_covered(c[0], c[1]) != c[2]:
			return "%.1f NM, %.1f deg off: covered should be %s" % [c[0] / nm, c[1], c[2]]
	return ""
