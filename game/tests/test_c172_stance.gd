extends Node
## The C172S as drawn against the one that flies (docs/knowledge/aircraft/FINDINGS_c172_2.md C172-26, C172-38): the model
## stands level on the flight model's axes, spans 36 ft 1 in, and at rest at 2,550 lb the propeller has the ground clearance
## of the information manual's Fig 1-1. Before: drawn 5.2 deg nose-up, 11.31 m wide, tip clearance 0.14 or 0.40 m.
## Structural metres (x aft, y right, z up).

const CLEAR_M := 0.286  # 11 1/4 in, nose strut and tyres as they should be
const AXIS_M := 1.251  # 49 1/4 in from the ground to the propeller axis


## Vertices of the named mesh ("" = all) of the exterior, placed as AircraftModel places it.
static func _skin(mesh_name := "") -> PackedVector3Array:
	var def := AircraftDef.load_def("c172")
	var sec := def.section("model")
	var o: Array = sec.origin_m
	var place := Transform3D(AircraftModel.glb_basis(sec), Vector3(o[1], o[2], o[0]))
	var root := (load(def.path("exterior")) as PackedScene).instantiate()
	var out := PackedVector3Array()
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if mesh_name != "" and String(mi.name) != mesh_name:
			continue
		var t := Transform3D.IDENTITY
		var n: Node = mi
		while n != root:
			t = (n as Node3D).transform * t
			n = n.get_parent()
		for s in mi.mesh.get_surface_count():
			for v: Vector3 in mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
				var p := place * (t * v)
				out.append(Vector3(p.z, p.x, p.y))
	root.free()
	return out


static func _box(pts: PackedVector3Array) -> AABB:
	var b := AABB(pts[0], Vector3.ZERO)
	for p in pts:
		b = b.expand(p)
	return b


func _off(what: String, got: float, want: float, tol: float) -> String:
	return "" if absf(got - want) <= tol else "%s is %.3f, not %.3f +- %.3f" % [what, got, want, tol]


func test_the_model_stands_level_on_the_flight_model() -> String:
	var cfg := AircraftDef.load_def("c172").config()
	var line: Array = cfg.engine.pos_m
	var sp := _box(_skin("Spinner"))
	var c := sp.get_center()
	var err := _off("the spinner axis (thrust line)", c.z, line[2], 0.015)
	if err == "":  # a spinner that points up or down is taller than it is wide
		err = _off("the spinner's height over its width", sp.size.z / sp.size.y, 1.0, 0.03)
	for w in [["NoseWheel", 0], ["RightWheel", 2]]:
		if err == "":
			err = _off("%s axle x" % w[0], _box(_skin(w[0])).get_center().x, cfg.gear[w[1]].pos_m[0], 0.04)
	if err != "":
		return err
	# lowest corner of the leading edge to the trailing edge: 10.3 deg before the turn (the drawing's wing keeps about 3 deg too much)
	var le := Vector3(INF, 0, 0)
	var te := Vector3(-INF, 0, 0)
	for p in _skin("wing_center") + _skin("wing_leading_edge_center") + _skin("flaps"):
		if absf(p.y - 1.5) < 1.0:
			le = p if p.x < le.x else le
			te = p if p.x > te.x else te
	var chord := rad_to_deg(atan2(le.z - te.z, te.x - le.x))
	print("    wing chord %.1f deg nose-up, spinner axis z %.3f" % [chord, c.z])
	return "the wing chord stands at %.1f deg" % chord if chord < 0.0 or chord > 6.0 else ""


func test_the_span_and_height_are_the_published_ones() -> String:
	var b := _box(_skin())
	print("    span %.3f m, fin top z %.3f" % [b.size.y, b.end.z])
	return _off("the span", b.size.y, 10.998, 0.02)


func test_the_propeller_clears_the_ground_by_the_book() -> String:
	var f := FdmHarness.new(2550.0).f
	f.ground_height = func(_n: float, _e: float) -> float: return 0.0
	f.set_on_ground(0.0, 0.0, 0.0)
	f.gear.brake_left = 1.0
	f.gear.brake_right = 1.0
	for i in 1200:
		f.step(1.0 / 120.0)
	var hub: Array = f.def.section("damage").prop_hubs_m[0]
	var at := Basis(f.q) * f.mb.body_of(Vector3(hub[0], hub[1], hub[2]))
	var axis := -(f.pos_d + at.z)
	var pitch := f.euler().y
	var clear := axis - f.units[0].thruster.diameter * 0.5 * cos(pitch)
	print("    at rest %.2f deg nose-up, axis %.3f m, tip %.3f m, compression %s" % [rad_to_deg(pitch), axis, clear, f.gear.compression])
	var err := _off("the tip clearance", clear, CLEAR_M, 0.03)
	if err == "":
		err = _off("the propeller axis height", axis, AXIS_M, 0.03)
	return err if err != "" else _off("the nose-up attitude at rest, deg", rad_to_deg(pitch), 3.4, 0.7)
