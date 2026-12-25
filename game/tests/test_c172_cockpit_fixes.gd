extends RefCounted
## C172S cockpit and instrument corrections: the glideslope on NAV1, the slip ball's direction, a VSI that ignores the
## Kollsman knob, the LEFT / BOTH / RIGHT fuel selector (no OFF; old saves migrate), the ADF card as a control, the
## unit helpers and the oil pressure gauge's two red lines. The alternate air door: tests/test_icing_protection.gd.
## Each test gives the shared Props tree back as it was.

const DT := 1.0 / 30.0
const AdfGauge := preload("res://ui/gauges/adf_gauge.gd")
const SwitchRow := preload("res://ui/gauges/switch_row.gd")
const EngineStrip := preload("res://ui/gauges/engine_strip.gd")
const TachGauge := preload("res://ui/gauges/tach_gauge.gd")


static func _guard(f: Callable) -> String:
	var snap: Dictionary = Props._p.duplicate(true)
	var err: String = f.call()
	Props._p = snap
	return err


## The C172S has the glideslope on NAV1 (the GI-106A beside the attitude indicator); NAV2 is a plain VOR/LOC head.
## Challenge ILS setups tune NAV1 (core/setup_radios.gd). Before, the GS needle was drawn on the NAV2 head.
func test_c172_glideslope_is_on_nav1() -> String:
	var panel = JSON.parse_string(FileAccess.get_file_as_string("res://aircraft/c172/panel.json"))
	var g: Dictionary = panel.gauges
	var gs1 := bool(g.vor1.meta.get("gs", false))
	var gs2 := bool(g.vor2.meta.get("gs", false))
	if int(g.vor1.meta.nav) != 1 or not gs1 or gs2:
		return "vor1 (nav %s) glideslope %s, vor2 glideslope %s: want it on NAV1 only" % [g.vor1.meta.nav, gs1, gs2]
	return ""


## The ball is thrown away from the sideways specific force: a push to the right (a skid) puts it left of centre,
## as instruments/adirs.gd slip_of does. Before, it moved toward the force.
func test_c172_slip_ball_moves_away_from_side_force() -> String:
	return _guard(func():
		Props.set_v("systems/electrical/tc_powered", true)
		Props.set_v("failures/tc", false)
		var f := FDM.new()
		f.set_airborne(0.0, 0.0, 500.0, 0.0, 50.0)
		var gy := GyroInstruments.new()
		gy.fdm = f
		f.accel_b = Vector3(0.0, 2.5, -9.81)  # specific force to the right
		for i in 90:
			gy.update(DT)
		var right_force := Props.get_f("instruments/tc_ball")
		var adirs := Adirs.slip_of(f.accel_b)
		gy.free()
		if right_force > -0.5:
			return "side force to the right: ball %.2f, want well left of centre (< -0.5)" % right_force
		if signf(adirs) != signf(right_force):
			return "the steam ball (%.2f) and the ADIRS slip (%.2f) disagree" % [right_force, adirs]
		return "")


## The VSI reads the rate of static pressure: turning the Kollsman knob in steady flight must not move it. Before,
## it differentiated the Kollsman-corrected altitude (0.1 inHg in one tick: about 2,000 fpm on the needle).
func test_c172_vsi_ignores_kollsman_change() -> String:
	return _guard(func():
		Props.set_v("systems/pitot_static/static_pa", 90000.0)
		Props.set_v("systems/pitot_static/pitot_pa", 92000.0)
		Props.set_v("instruments/altimeter/kollsman_inhg", 29.92)
		var ad := AirDataInstruments.new()
		ad._ready()
		for i in 300:
			ad.update(DT)
		var alt0 := Props.get_f("instruments/altimeter_ft")
		Props.set_v("instruments/altimeter/kollsman_inhg", 30.02)
		var worst := 0.0
		for i in 90:
			ad.update(DT)
			worst = maxf(worst, absf(Props.get_f("instruments/vsi_fpm")))
		var moved := Props.get_f("instruments/altimeter_ft") - alt0
		ad.free()
		if worst > 20.0:
			return "Kollsman +0.1 inHg in level flight: VSI swung to %.0f fpm" % worst
		if moved < 80.0:
			return "the altimeter should still follow the knob (+%.0f ft for +0.1 inHg)" % moved
		return "")


## The C172S fuel selector is LEFT / BOTH / RIGHT (the red shutoff knob is separate): the dial, the key cycle and the
## tooltip have no OFF. Before: OFF / LEFT / RIGHT / BOTH, with OFF on the selector.
func test_c172_fuel_selector_left_both_right() -> String:
	return _guard(func():
		var labels: Array = []
		for it in SwitchRow.ITEMS:
			if it[0] == "FUEL":
				labels = it[3]
		if labels != ["LEFT", "BOTH", "RIGHT"]:
			return "dial positions %s" % [labels]
		Props.set_v("controls/fuel/selector", 1)
		var seen := []
		for i in 4:
			ControlSteps.press("fuel_selector")
			seen.append(int(Props.get_v("controls/fuel/selector")))
		if seen != [3, 2, 1, 3]:
			return "key cycle from LEFT: %s, want BOTH RIGHT LEFT BOTH (3 2 1 3)" % [seen]
		var tips := [1, 2, 3].map(func(v): return CockpitTipText.state("controls/fuel/selector", v))
		if tips != ["LEFT", "RIGHT", "BOTH"]:
			return "tooltip states %s" % [tips]
		return "")


## A save from before: selector OFF (0) loads as BOTH with the shutoff closed (still no fuel to the engine); LEFT /
## RIGHT / BOTH keep their values.
func test_c172_fuel_selector_old_save_migrates() -> String:
	var old := {"controls/fuel/selector": Situation._dec({"$var": "0"}), "controls/fuel/shutoff": false}
	FuelSystem.migrate_props(old)
	if int(old["controls/fuel/selector"]) != 3 or not bool(old["controls/fuel/shutoff"]):
		return "an old save with the selector OFF: %s, want BOTH and the shutoff closed" % [old]
	for v in [1, 2, 3]:
		var keep := {"controls/fuel/selector": v, "controls/fuel/shutoff": false}
		FuelSystem.migrate_props(keep)
		if int(keep["controls/fuel/selector"]) != v or bool(keep["controls/fuel/shutoff"]):
			return "selector %d changed by the migration: %s" % [v, keep]
	var none := {}
	FuelSystem.migrate_props(none)
	return "" if none.is_empty() else "a save without the selector gained keys: %s" % [none]


## The ADF card heading is the control controls/adf/card_rad (radians, SI): every copy of the gauge (3D panel, 2D
## overlay) shows the same card, and a saved flight keeps it. Before, each gauge kept its own card in a local variable.
func test_c172_adf_card_is_a_control() -> String:
	return _guard(func():
		Props.set_v(AdfGauge.CARD_PROP, 0.0)
		var a: Control = AdfGauge.new()
		var b: Control = AdfGauge.new()
		a.call("_knob", 1.0)
		a.call("_knob", 1.0)
		b.call("_knob", -1.0)
		var card := Props.get_f(AdfGauge.CARD_PROP)
		AdfGauge.turn_card(-10.0)
		var wrapped := Props.get_f(AdfGauge.CARD_PROP)
		a.free()
		b.free()
		if not AdfGauge.CARD_PROP.ends_with("_rad"):
			return "%s: the card is stored in radians (SI)" % AdfGauge.CARD_PROP
		if absf(card - deg_to_rad(5.0)) > 1e-5:
			return "two gauges turned +5 +5 -5 deg: card %.4f rad, want 5 deg (one shared card)" % card
		if absf(wrapped - deg_to_rad(355.0)) > 1e-5:
			return "card should wrap to 355 deg, got %.2f deg" % rad_to_deg(wrapped)
		if not Situation.PROP_PREFIXES.any(func(p): return AdfGauge.CARD_PROP.begins_with(p)):
			return "%s is not saved with a flight" % AdfGauge.CARD_PROP
		return "")


func test_c172_units_fahrenheit_and_psi() -> String:
	if absf(Units.k_to_f(373.15) - 212.0) > 1e-3 or absf(Units.k_to_f(233.15) + 40.0) > 1e-3:
		return "k_to_f: 373.15 K -> %.3f F, 233.15 K -> %.3f F" % [Units.k_to_f(373.15), Units.k_to_f(233.15)]
	if absf(Units.pa_to_psi(6894.757) - 1.0) > 1e-5 or absf(Units.pa_to_psi(101325.0) - 14.696) > 1e-3:
		return "pa_to_psi: %.5f, %.4f" % [Units.pa_to_psi(6894.757), Units.pa_to_psi(101325.0)]
	return ""


## Oil pressure: POH red lines at 20 and 115 psi, so the gauge takes a list of reds; one value still works (oil
## temperature, other aircraft).
func test_c172_oil_pressure_gauge_has_two_red_lines() -> String:
	var g: Dictionary = AircraftDef.load_def("c172").section("limits").gauges
	var oil: Array = EngineStrip.red_marks(g.oil_press_psi)
	var temp: Array = EngineStrip.red_marks(g.oil_temp_f)
	var none: Array = EngineStrip.red_marks(g.egt_f)
	if oil != [20.0, 115.0]:
		return "oil pressure red lines %s, want [20, 115]" % [oil]
	if temp != [245.0] or not none.is_empty():
		return "single red %s (want [245]), no red %s" % [temp, none]
	return ""


## POH Sec 2 markings (FINDINGS.md C172-18, -19). Tachometer green 2,100-2,500 RPM to 5,000 ft, to 2,600 above it and
## to 2,700 above 10,000 ft, drawn as narrower steps; was one green 2,100-2,700. Fuel flow green 0-12 GPH; was 0-20.
func test_c172_tach_and_fuel_flow_markings_are_the_book() -> String:
	var lim := AircraftDef.load_def("c172").section("limits")
	var arcs: Array = TachGauge.green_arcs(lim.tach)
	var want := [[2100.0, 2500.0], [2500.0, 2600.0], [2600.0, 2700.0]]
	if arcs.size() != 3:
		return "tachometer green arcs %s, want %s" % [arcs, want]
	for i in 3:
		if arcs[i][0] != want[i][0] or arcs[i][1] != want[i][1]:
			return "tachometer green arc %d is %s, want %s" % [i, arcs[i], want[i]]
		if i > 0 and arcs[i][2] >= arcs[i - 1][2]:
			return "the altitude steps must be drawn narrower than the arc before: %s" % [arcs]
	if float(lim.tach.red) != 2700.0:
		return "red line %s, want 2700" % lim.tach.red
	var ff: Dictionary = lim.gauges.fuel_flow_gph
	if float(ff.green[0]) != 0.0 or float(ff.green[1]) != 12.0 or float(ff.max) != 20.0:
		return "fuel flow green %s scale to %s, want 0-12 on 0-20" % [ff.green, ff.max]
	return ""
