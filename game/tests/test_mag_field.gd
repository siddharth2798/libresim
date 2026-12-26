extends RefCounted
## North references (core/mag_field.gd; docs/knowledge/cpl/FINDINGS.md F-04, F-05, F-06): the field table, the grid
## convergence of the world projection, and the instruments, routes, runway headings and ATC wind that use them.
## Before: one variation (-0.3) and dip (26) everywhere, and grid north taken as true north.
## Every case here is built from coordinates (Geo), so none needs data/.

const DT := 1.0 / 120.0
const VOCI := Vector2(10.1520, 76.4019)
const VILH := Vector2(34.1359, 77.5465)
const VABB := Vector2(19.0887, 72.8679)
const VOBL := Vector2(13.1979, 77.7063)

var _made: Array = []
var _saved := {}


func _init() -> void:
	_saved = Props.dump("")


func teardown() -> void:  # run_tests.gd calls this after every test
	for n in _made:
		if is_instance_valid(n):
			n.free()
	_made.clear()
	Props._p.clear()  # the whole tree back as it was, unset keys too (the FDM node publishes dozens)
	Props.restore(_saved)


static func _enu(ll: Vector2) -> Vector2:
	return Geo.to_enu(ll.x, ll.y)


func test_mag_field_table_variation_dip_and_convergence() -> String:
	var bad := []
	var v_coci := MagField.variation_deg(VOCI.x, VOCI.y)
	if v_coci < -1.6 or v_coci > -1.0:
		bad.append("variation at VOCI %.2f, want -1.6..-1.0 (WMM 1.5 W)" % v_coci)
	var dip_leh := MagField.dip_deg(VILH.x, VILH.y)
	if dip_leh <= 50.0:
		bad.append("dip at VILH %.1f, want > 50 (WMM 53.5)" % dip_leh)
	var g_leh := MagField.convergence_deg(VILH.x, VILH.y)
	if absf(g_leh - 2.33) > 0.1:
		bad.append("convergence at VILH %.3f, want 2.33 +- 0.1 (runway 68.46 grid / 70.78 geodesic)" % g_leh)
	var v_bom := MagField.variation_deg(VABB.x, VABB.y)
	if absf(v_bom) > 0.2:
		bad.append("variation at Mumbai %.2f, want 0 +- 0.2" % v_bom)
	# the model itself (tools/mag_grid.py field()) far from the seven airports of the old table
	for w in [["Bhuj", 23.288, 69.670, 0.88, 36.53], ["Delhi", 28.566, 77.103, 1.33, 45.44], ["Guwahati", 26.106, 91.586, -0.33, 41.29], ["Thiruvananthapuram", 8.482, 76.920, -1.74, 3.91]]:
		var got := Vector2(MagField.variation_deg(w[1], w[2]), MagField.dip_deg(w[1], w[2]))
		if absf(got.x - w[3]) > 0.06 or absf(got.y - w[4]) > 0.15:
			bad.append("%s: %.2f / %.2f, the model gives %.2f / %.2f" % [w[0], got.x, got.y, w[3], w[4]])
	if absf(MagField.convergence_deg(18.75, 73.40)) > 1e-6:
		bad.append("convergence on the central meridian must be 0")
	var v_leh := MagField.variation_deg(VILH.x, VILH.y)
	if absf(MagField.grid_to_mag_deg(VILH.x, VILH.y) - (g_leh - v_leh)) > 1e-6:
		bad.append("grid_to_mag at Leh is not convergence - variation")
	# smooth and bounded between the airports: Bengaluru -> Kochi stays between their values
	var mid := MagField.variation_deg((VOBL.x + VOCI.x) * 0.5, (VOBL.y + VOCI.y) * 0.5)
	if mid > -1.0 or mid < -1.5:
		bad.append("variation half way Bengaluru - Kochi %.2f, want between -1.5 and -1.0" % mid)
	# the cached world-position lookup agrees with the lat/lon functions (cell centre within 2 km)
	var f := MagField.at(_enu(VILH))
	if absf(f.y - g_leh) > 0.02 or absf(f.x - v_leh) > 0.02 or absf(f.z - dip_leh) > 0.1:
		bad.append("MagField.at(Leh) %s against %.3f / %.3f / %.2f" % [f, v_leh, g_leh, dip_leh])
	return "\n".join(bad)


## The ADIRS (A320 PFD / ND heading and track) at Leh: magnetic = grid + convergence - variation. Old: grid + 0.3.
func test_mag_field_adirs_heading_at_leh() -> String:
	var p := _enu(VILH)
	Props.set_v("fdm/position_enu", Vector3(p.x, p.y, 3500.0))
	Props.set_v("fdm/heading_rad", deg_to_rad(68.46))  # runway 07 at Leh, as runways.json stores it (grid)
	Props.set_v("fdm/track_rad", deg_to_rad(68.46))
	Props.set_v("failures/adr", false)
	Props.set_v("failures/adirs", false)
	var a := Adirs.new()
	_made.append(a)
	a.publish()
	var want := 68.46 + MagField.convergence_deg(VILH.x, VILH.y) - MagField.variation_deg(VILH.x, VILH.y)  # 68.34
	var got := Props.get_f("instruments/adirs/heading_deg")
	if absf(got - want) > 0.03 or absf(got - 68.34) > 0.1:
		return "ADIRS heading at Leh %.2f, want %.2f (grid 68.46 + 2.33 - 2.45); the old constant gave 68.76" % [got, want]
	if absf(Props.get_f("instruments/adirs/track_deg") - want) > 0.03:
		return "ADIRS track at Leh %.2f, want %.2f" % [Props.get_f("instruments/adirs/track_deg"), want]
	return ""


## A GPS / route leg's magnetic course at Leh and at Kochi (RouteEdit.course_mag, the same as avionics/gps.gd's legs).
func test_mag_field_gps_course_at_leh_and_kochi() -> String:
	var bad := []
	for c in [[VILH, 90.0, -0.12], [VOCI, 90.0, 2.03]]:  # off = convergence - variation: Leh 2.33 - 2.45, Kochi 0.53 + 1.5
		var a := _enu(c[0])
		var b: Vector2 = a + Vector2(sin(deg_to_rad(c[1])), cos(deg_to_rad(c[1]))) * 20000.0
		var got := RouteEdit.course_mag(a, b)
		var want: float = fposmod(c[1] + c[2], 360.0)
		if absf(wrapf(got - want, -180.0, 180.0)) > 0.06:
			bad.append("course grid %.0f at %s: magnetic %.2f, want %.2f (old 090.3)" % [c[1], c[0], got, want])
	return "\n".join(bad)


## An ILS's OBS (the published magnetic course) from its grid course_true. Kochi 09: grid 088 -> about 090 magnetic.
func test_mag_field_ils_course_magnetic() -> String:
	var loc := _enu(VOCI)
	var s := {"course_true": 88.0, "loc": {"x": loc.x, "y": loc.y}}
	var got := NavDatabase.ils_course_mag(s)
	var want := 88.0 + MagField.grid_to_mag_deg(VOCI.x, VOCI.y)
	if absf(got - want) > 0.03 or absf(got - 90.03) > 0.1:
		return "ILS course at VOCI %.2f, want %.2f (the old constant gave 088.3)" % [got, want]
	return ""


## Weather winds are true; in the world they blow in grid axes. At Leh a true north wind comes from grid 357.7.
func test_mag_field_true_wind_in_grid_axes() -> String:
	var p := _enu(VILH)
	Props.set_v("fdm/position_enu", Vector3(p.x, p.y, 3500.0))
	var w := Weather._from_dir_to_ned(0.0, 10.0)  # from true north at 10 m/s
	var from_grid := fposmod(rad_to_deg(atan2(-w.y, -w.x)), 360.0)
	var want := fposmod(-MagField.convergence_deg(VILH.x, VILH.y), 360.0)
	if absf(wrapf(from_grid - want, -180.0, 180.0)) > 0.03:
		return "true 000 wind at Leh blows from grid %.2f, want %.2f (old 000.00)" % [from_grid, want]
	return ""


## The taxi guidance (GroundOps: the grid wind vector against the grid heading) and ATC's runway in use (the true wind
## against the true heading) agree. At Leh, 2.3 deg apart, a wind from true 159.5 is 1.3 deg off the crosswind of 07 (true
## 070.8): a headwind on 07 for both. A true wind against the grid heading (068.5) makes it a tailwind and picks 25.
func test_mag_field_taxi_and_atc_runway_choice_agree() -> String:
	var p := _enu(VILH)
	Props.set_v("fdm/position_enu", Vector3(p.x, p.y, 3500.0))
	var e07 := {"ident": "07", "heading_true": 68.46, "x": p.x, "y": p.y}
	var e25 := {"ident": "25", "heading_true": 248.46, "x": p.x, "y": p.y}
	var w := Weather._from_dir_to_ned(159.5, 10.0)  # as environment/wind_ned
	for e in [e07, e25]:
		var taxi := GroundChoice.headwind(e, w)
		var atc := GroundChoice.headwind_true(e, 159.5, 10.0)
		if absf(taxi - atc) > 0.01:
			return "runway %s: taxi headwind %.3f, ATC %.3f m/s (must be the same wind on the same heading)" % [e.ident, taxi, atc]
	if GroundChoice.headwind(e07, w) <= 0.0 or GroundChoice.headwind(e25, w) >= 0.0:
		return "true 159.5 at Leh: headwind 07 %.3f, 25 %.3f; want 07 into wind" % [GroundChoice.headwind(e07, w), GroundChoice.headwind(e25, w)]
	return ""


## Runway headings the menu and the setup checks show and test the wind against: true and magnetic from the grid azimuth.
func test_mag_field_runway_headings_true_and_magnetic() -> String:
	var p := _enu(VILH)
	var e := {"ident": "07", "heading_true": 68.46, "x": p.x, "y": p.y}
	var t := AirportData.end_true(e)
	var m := AirportData.end_mag(e)
	if absf(t - 70.79) > 0.1 or absf(m - 68.34) > 0.1:
		return "Leh 07: true %.2f (want 70.8, geodesic 70.78), magnetic %.2f (want 68.3)" % [t, m]
	return ""


## F-06: ATS gives the wind in degrees magnetic. VOCI true 004 is 005.5 magnetic: "010" (was "360"); Leh true 256 is
## 253.6 magnetic: "250" (was "260").
func test_mag_field_atc_wind_is_magnetic() -> String:
	var phr := AtcPhraseology.new()
	var c := AtcController.new("VT-FSM", phr, 1)
	var bad := []
	for k in [["VOCI", VOCI, 4.0, "010 degrees 8 knots"], ["VILH", VILH, 256.0, "250 degrees 8 knots"]]:
		var w := AtcWorld.blank()
		w.apt = k[0]
		w.apt_pos = _enu(k[1])
		w.pos = w.apt_pos
		w.wind_dir = k[2]
		w.wind_kt = 8.0
		var sl := AtcSlots.build(c, w)
		var said := AtcSpeech.wind(float(sl.wind[0]), float(sl.wind[1]), float(sl.wind[2]), false)
		if said != k[3]:
			bad.append("%s true %03d: ATC says '%s', want '%s'" % [k[0], int(k[2]), said, k[3]])
		var atis := phr.fill(phr.template("controller", "atis", "*"), sl)
		if not atis.contains(k[3].substr(0, 11)):
			bad.append("%s ATIS: %s" % [k[0], atis])
	return "\n".join(bad)


## The magnetic compass at Leh reads grid + convergence - variation in steady flight, and its northerly turning error grows
## with the dip (Leh 53.5 deg against Kochi 8: tan 1.35 against 0.14).
func test_mag_field_compass_reading_and_dip() -> String:
	var lag := {}
	for site in [["VILH", VILH], ["VOCI", VOCI]]:
		var p := _enu(site[1])
		var h := FdmHarness.new(2300.0)
		var fn := FdmNode.new()
		fn.fdm = h.f
		var comp := MagneticCompass.new()
		comp.fdm = h.f
		_made.append(fn)
		_made.append(comp)
		h.f.set_airborne(p.y, p.x, 1000.0, 0.0, 50.0)  # heading grid north
		h.f.prop.rpm = 2400.0
		h.f.engine.throttle = 0.7
		h.target_alt = 1000.0
		for i in int(10.0 / DT):
			h._autopilot()
			h.f.step(DT)
			fn._publish()
			comp._physics_process(DT)
		comp.settle()
		for i in int(3.0 / DT):
			h._autopilot()
			h.f.step(DT)
			fn._publish()
			comp._physics_process(DT)
		var grid := rad_to_deg(h.f.euler().z)
		var want := grid + MagField.grid_to_mag_deg(site[1].x, site[1].y)
		var shown := Props.get_f("instruments/compass_deg")
		if site[0] == "VILH" and absf(wrapf(shown - want, -180.0, 180.0)) > 0.5:
			return "compass at Leh %.2f in straight flight, want %.2f (grid %.2f + 2.33 - 2.45)" % [shown, want, grid]
		var hdg0 := grid
		var card0 := shown
		h.mode = "alt"
		for i in int(3.0 / DT):
			h._autopilot()
			h.f.fcs.roll = clampf(2.0 * (deg_to_rad(20.0) - h.f.euler().x) - 0.5 * h.f.w_b.x, -1, 1)
			h.f.step(DT)
			fn._publish()
			comp._physics_process(DT)
		var true_turn := wrapf(rad_to_deg(h.f.euler().z) - hdg0, -180.0, 180.0)
		var card_turn := wrapf(Props.get_f("instruments/compass_deg") - card0, -180.0, 180.0)
		lag[site[0]] = true_turn - card_turn
	print("    northerly turning lag after 3 s at 20 deg bank: Leh %.1f deg, Kochi %.1f deg" % [lag.VILH, lag.VOCI])
	if lag.VILH < 3.0 * maxf(lag.VOCI, 0.1):
		return "turning error at Leh %.1f deg is not several times Kochi's %.1f (dip 53.5 against 8)" % [lag.VILH, lag.VOCI]
	return ""
