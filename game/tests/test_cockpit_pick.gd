extends Node
## CockpitPick.next_value: bool toggle, detent step, continuous drag. No viewport.


func test_pick_bool_toggles() -> String:
	var sw := [[0.0, -30.0], [1.0, 30.0]]
	var on = CockpitPick.next_value("controls/lights/beacon", sw, false, 0.0)
	var off = CockpitPick.next_value("controls/parking_brake", sw, true, 40.0)
	var first = CockpitPick.next_value("controls/lights/beacon", sw, 0.0, 0.0)
	if on != true or off != false or first != true:
		return "on %s off %s first %s" % [on, off, first]
	return ""


func test_pick_detent_steps_and_wraps() -> String:
	var mode := [[0.0, 0.0], [1.0, 53.0], [2.0, -53.0]]
	var a = CockpitPick.next_value("controls/engine_mode", mode, 0, -80.0)
	var b = CockpitPick.next_value("controls/engine_mode", mode, a, 0.0)
	var c = CockpitPick.next_value("controls/engine_mode", mode, b, 0.0)
	if a != 1 or b != 2 or c != 0:
		return "mode %s %s %s" % [a, b, c]
	var gear := [[0.0, 0.0], [1.0, 50.0]]
	var up = CockpitPick.next_value("controls/gear", gear, 1, 30.0)
	var down = CockpitPick.next_value("controls/gear", gear, up, 0.0)
	if up != 0 or down != 1:
		return "gear %s %s" % [up, down]
	var tla := [[-1.0, -23.0], [0.0, 0.0], [0.556, 25.0], [1.0, 45.0]]
	var n = CockpitPick.next_value("controls/throttle_1 - controls/reverse_1", tla, 0.0, 0.0)
	if absf(float(n) - 0.556) > 1.0e-4:
		return "tla %s" % n
	return ""


## The A320 speedbrake lever: pulled aft (toward the pilot, pointer down) it extends; forward of RET it reaches ARM.
func test_speedbrake_lever_direction_and_arm() -> String:
	var spec: Dictionary = AircraftDef.load_def("a320").section("cockpit").get("levers", {}).get("speedbrake", {})
	if spec.is_empty():
		return "no speedbrake lever in aircraft.json"
	var item := {"drive": spec.drive, "map": spec.map, "drag_sign": spec.get("drag_sign", 1.0), "kind": spec.get("kind", "")}
	Props.set_v("controls/speedbrake", 0.0)
	Props.set_v("controls/spoilers_armed", false)
	CockpitPick._slide_item(item, 40.0)  # pointer down
	var out := Props.get_f("controls/speedbrake")
	Props.set_v("controls/speedbrake", 0.0)
	CockpitPick._slide_item(item, -40.0)  # pointer up from RET
	var armed := Props.get_b("controls/spoilers_armed")
	var held := Props.get_f("controls/speedbrake")
	var lever := CockpitLevers.read_drive(CockpitLevers.parse_drive(str(spec.drive)))
	var deg: float = ModelDrives.table(spec.map, lever)
	CockpitPick._slide_item(item, 40.0)  # back down from ARM
	var disarmed := not Props.get_b("controls/spoilers_armed")
	Props.set_v("controls/speedbrake", 0.0)
	Props.set_v("controls/spoilers_armed", false)
	if out < 0.2:
		return "pointer down must pull the lever aft (extend): %.2f" % out
	if not armed or held > 0.001 or deg > -1.0:
		return "pointer up from RET must reach ARM: armed %s lever %.2f deg %.1f" % [armed, held, deg]
	return "" if disarmed else "pointer down from ARM must leave ARM"


func test_speedbrake_keys_reach_arm() -> String:
	Props.set_v("controls/speedbrake", 0.0)
	Props.set_v("controls/spoilers_armed", false)
	ControlSteps.press("speedbrake_in")
	var armed := Props.get_b("controls/spoilers_armed")
	ControlSteps.press("speedbrake_out")
	var back := not Props.get_b("controls/spoilers_armed") and Props.get_f("controls/speedbrake") < 0.001
	Props.set_v("controls/spoilers_armed", false)
	Props.set_v("controls/speedbrake", 0.0)
	return "" if armed and back else "keys: armed %s back at RET %s" % [armed, back]


func test_pick_continuous_drag() -> String:
	var stick := [[-1.0, -20.0], [1.0, 20.0]]
	var half := -CockpitPick.DRAG_PX * 0.5
	var up := float(CockpitPick.next_value("controls/roll", stick, 0.0, half))
	var down := float(CockpitPick.next_value("controls/roll", stick, 0.0, -half))
	var held := float(CockpitPick.next_value("controls/speedbrake", [[0.0, 0.0], [1.0, 45.0]], 0.25, 0.0))
	var capped := float(CockpitPick.next_value("controls/roll", stick, 0.5, half))
	if absf(up - 1.0) > 1.0e-4 or absf(down + 1.0) > 1.0e-4 or absf(held - 0.25) > 1.0e-4 or absf(capped - 1.0) > 1.0e-4:
		return "up %s down %s held %s capped %s" % [up, down, held, capped]
	return ""
