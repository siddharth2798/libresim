extends Node
## C172 exterior model parts (tools/blender/convert_c172p.py HINGES, aircraft.json "model" and "lights"): the elevator
## trim tab rides the right elevator and follows the trim; the nose axle and torque links move with the nose tyre;
## each aileron goes 20 up / 15 down; the white tail light turns with the rudder; the wheels spin at the C172's tyre
## radius and the nose wheel steers with the FDM's wheel angle (castor swing included).

var _nodes: Array[Node] = []


func teardown() -> void:
	for n in _nodes:
		if is_instance_valid(n):
			n.free()
	_nodes.clear()


## The C172 exterior over an FDM airborne, or resting on flat ground with brakes on.
func _model(rested: bool) -> AircraftModel:
	var f := FDM.new(AircraftDef.load_def("c172"))
	f.ground_height = func(_n: float, _e: float) -> float: return 0.0
	if rested:
		f.set_on_ground(0.0, 0.0, 0.0)
		f.gear.brake_left = 1.0
		f.gear.brake_right = 1.0
		for i in 600:
			f.step(1.0 / 120.0)
	else:
		f.set_airborne(0.0, 0.0, 600.0, 0.0, 50.0)
	var node := FdmNode.new()
	node.fdm = f
	_nodes.append(node)
	var m := AircraftModel.new()
	add_child(m)
	_nodes.append(m)
	m.build(node)
	node._snap()
	return m


## Centre of a node's mesh bounds in the AircraftModel's frame.
func _centre(m: AircraftModel, name: String) -> Vector3:
	var mi := m._glb.find_child(name, true, false) as MeshInstance3D
	return m.global_transform.affine_inverse() * mi.global_transform * mi.get_aabb().get_center()


## Rotation (rad) of pivot k about its own X from its rest pose.
func _turn(m: AircraftModel, k: String) -> float:
	var pv: Node3D = m._pivots[k][0]
	var b := (m._pivots[k][1] as Basis).inverse() * pv.transform.basis
	return atan2(b.y.z, b.y.y)  # the rest Y axis turned about X: (0, cos, sin); full range, unlike get_euler()


func test_trim_tab_rides_the_elevator_and_follows_trim() -> String:
	var m := _model(false)
	var tab := m._glb.find_child("pivot_trim", true, false) as Node3D
	if tab == null or not m._pivots.has("trim"):
		return "no driven pivot_trim: the elevator trim tab is a fixed mesh"
	if not m._glb.find_child("pivot_elevator_R", true, false).is_ancestor_of(tab):
		return "pivot_trim is not under pivot_elevator_R: the tab leaves the elevator when it moves"
	if not tab.is_ancestor_of(m._glb.find_child("elevatortrim", true, false)):
		return "elevatortrim is not under pivot_trim"
	var f := m.fdm_node.fdm
	f.fcs.elevator = 0.0
	f.fcs.pitch_trim = 0.0
	m._animate_glb(f, 0.0)
	var rest := _centre(m, "elevatortrim")
	f.fcs.pitch_trim = 1.0  # full nose-up trim: tab down
	m._animate_glb(f, 0.0)
	var up_trim := _centre(m, "elevatortrim")
	var a_up := rad_to_deg(_turn(m, "trim"))
	f.fcs.pitch_trim = -1.0
	m._animate_glb(f, 0.0)
	var a_dn := rad_to_deg(_turn(m, "trim"))
	f.fcs.pitch_trim = 0.0
	f.fcs.elevator = deg_to_rad(-20.0)  # elevator up: the tab goes up with it
	m._animate_glb(f, 0.0)
	var el_up := _centre(m, "elevatortrim")
	print("    trim tab: nose-up trim %.1f deg (tab centre %+.3f m), nose-down %.1f deg; elevator up lifts it %+.3f m" % [
		a_up, up_trim.y - rest.y, a_dn, el_up.y - rest.y])
	if absf(a_up + 19.0) > 0.5 or absf(a_dn - 22.0) > 0.5:
		return "tab travel %.1f / %.1f deg, want -19 (down) / +22 (up), type certificate 3A12" % [a_up, a_dn]
	if up_trim.y > rest.y - 0.01:
		return "nose-up trim did not move the tab down (%+.3f m)" % (up_trim.y - rest.y)
	if el_up.y < rest.y + 0.05:
		return "the tab did not follow the elevator up (%+.3f m)" % (el_up.y - rest.y)
	return ""


func test_nose_axle_and_links_move_with_the_tyre() -> String:
	var m := _model(false)  # in the air the nose strut hangs out: the largest move
	var names := ["NoseWheel", "Axle", "BottomLink", "TopLink", "fairing1"]
	var before := {}
	for n in names:
		before[n] = _centre(m, n)
	m._process(0.0)
	var wheel: Vector3 = _centre(m, "NoseWheel") - before.NoseWheel
	print("    nose tyre moved %s m" % wheel)
	if wheel.length() < 0.01:
		return "the nose tyre did not move (%.3f m): the test cannot see the axle" % wheel.length()
	for n in names:
		var d: Vector3 = _centre(m, n) - before[n]
		if d.distance_to(wheel) > 0.002:
			return "%s moved %s, the nose tyre %s: it separates from the wheel" % [n, d, wheel]
	return ""


func test_each_aileron_goes_20_up_15_down() -> String:
	var def := AircraftDef.load_def("c172")
	var f := FDM.new(def)
	var sf: Dictionary = def.section("model").surfaces
	var out := {}
	for roll in [1.0, -1.0]:
		f.fcs.aileron = deg_to_rad(15.0) if roll > 0.0 else deg_to_rad(-20.0)  # FlightControls at full right / left
		for k in ["aileron_L", "aileron_R"]:
			out["%s %+d" % [k, int(roll)]] = rad_to_deg(ModelDrives.angle(k, sf[k], f, {}) * float(sf[k].get("sign", 1.0)))
	print("    aileron TE down deg (full right +1, full left -1): %s" % out)
	var want := {"aileron_L +1": 15.0, "aileron_R +1": -20.0, "aileron_L -1": -20.0, "aileron_R -1": 15.0}
	for k in want:
		if absf(out[k] - want[k]) > 0.1:
			return "%s: %.1f deg TE down, want %.1f" % [k, out[k], want[k]]
	return ""


func test_tail_light_turns_with_the_rudder() -> String:
	var m := _model(false)
	var lights: AircraftLights = null
	for c in m.get_children():
		if c is AircraftLights:
			lights = c
	var fl := lights.get_node_or_null("follow_rudder") as Node3D if lights else null
	if fl == null:
		return "no light follows pivot_rudder: the white tail light stays put when the rudder moves"
	var f := m.fdm_node.fdm
	f.fcs.rudder = 0.3
	m._animate_glb(f, 0.0)
	lights._process(0.0)
	var a := fl.transform.basis.get_rotation_quaternion().get_angle()
	print("    tail light holder turned %.1f deg for 17.2 deg of rudder" % rad_to_deg(a))
	return "" if absf(a - 0.3) < 0.01 else "tail light turned %.3f rad, the rudder 0.3" % a


func test_wheels_spin_at_the_c172_radius_and_the_nose_steers() -> String:
	var m := _model(true)
	for k in ["wheel_nose", "wheel_main_L", "wheel_main_R", "steer_nose"]:
		if not m._pivots.has(k):
			return "no driven pivot_%s in the C172 exterior" % k
	var f := m.fdm_node.fdm
	f.v_b = Vector3(5.0, 0.0, 0.0)
	m._animate_glb(f, 0.1)
	var tyres := {"wheel_nose": 0.179, "wheel_main_L": 0.213, "wheel_main_R": 0.213}  # 5.00-5 nose, 6.00-6 mains
	for k: String in tyres:
		var a := _turn(m, k)
		var want: float = 5.0 * 0.1 / tyres[k]
		if absf(a - want) > 0.02:
			return "%s turned %.3f rad in 0.1 s at 5 m/s, want %.3f (%.3f m tyre)" % [k, a, want, tyres[k]]
	f.v_b = Vector3.ZERO
	(f.gear.info["NOSE"] as Dictionary)["steer"] = deg_to_rad(10.0)  # the FDM's wheel angle (castor swing), + right
	m._animate_glb(f, 0.0)
	var axle := (m.global_transform.basis.inverse() * (m._pivots["wheel_nose"][0] as Node3D).global_transform.basis.x)
	print("    nose steer %.1f deg, wheel axle (model frame) %s" % [rad_to_deg(_turn(m, "steer_nose")), axle])
	if absf(absf(_turn(m, "steer_nose")) - deg_to_rad(10.0)) > 0.002:
		return "nose steering pivot turned %.1f deg, want 10" % rad_to_deg(_turn(m, "steer_nose"))
	if axle.z > -0.12:  # the axle points left (-X); turning right swings its left end forward (-Z)
		return "nose wheel turned the wrong way for a right turn (axle %s)" % axle
	return ""
