extends Node
## The C172S as drawn against the one that flies (docs/knowledge/aircraft/FINDINGS_c172_2.md C172-26, C172-38): the model
## stands level on the flight model's axes, spans 36 ft 1 in, and at rest at 2,550 lb the propeller has the ground clearance
## of the information manual's Fig 1-1. Before: drawn 5.2 deg nose-up, 11.31 m wide, tip clearance 0.14 or 0.40 m.
## The wing has the 172's incidence and washout (tools/blender/c172_hires/incidence.py); before: 3.7 to 4.4 deg all the way out.
## Structural metres (x aft, y right, z up).

const CLEAR_M := 0.286  # 11 1/4 in, nose strut and tyres as they should be
const AXIS_M := 1.251  # 49 1/4 in from the ground to the propeller axis
const CHORD_DEG := [[0.8, 1.5], [1.6, 1.5], [2.4, 1.5], [3.95, 0.0], [5.2, -1.95]]  # half span m, chord nose-up deg
const WING := ["wing_center", "wing_leading_edge_center", "flaps", "wing_left", "wing_leading_edge_left", "leftaileron", "wing_right",
	"wing_leading_edge_right", "rightaileron"]


## Triangle corners of the named mesh ("" = all) of the exterior, placed as AircraftModel places it.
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
		for v in mi.mesh.get_faces():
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
	return ""


## Nose-up angle, deg, of the chord line where the plane y cuts the triangles: trailing edge to the point farthest from it.
func _chord_deg(tris: PackedVector3Array, y: float) -> float:
	var cut := PackedVector3Array()
	var te := Vector3(-INF, 0, 0)
	for i in range(0, tris.size(), 3):
		for k in 3:
			var a := tris[i + k]
			var b := tris[i + (k + 1) % 3]
			if (a.y - y) * (b.y - y) < 0.0:
				cut.append(a.lerp(b, (y - a.y) / (b.y - a.y)))
				te = cut[-1] if cut[-1].x > te.x else te
	var le := te
	for p in cut:
		le = p if p.distance_squared_to(te) > le.distance_squared_to(te) else le
	return rad_to_deg(atan2(le.z - te.z, te.x - le.x))


func test_the_wing_has_its_incidence_and_washout() -> String:
	var tris := PackedVector3Array()
	for m in WING:
		tris.append_array(_skin(m))
	for row in CHORD_DEG:
		for side in [-1.0, 1.0]:
			var got := _chord_deg(tris, side * row[0])
			print("    chord at y %5.2f: %.2f deg nose-up" % [side * row[0], got])
			var err := _off("the chord at y %.2f, deg nose-up," % (side * row[0]), got, row[1], 0.35)
			if err != "":
				return err
	return ""


## What hangs on the wing goes with it: the lights stay in their lenses, the struts reach the skin, the crash outline follows it.
func test_the_wings_fittings_follow_it() -> String:
	var def := AircraftDef.load_def("c172")
	var lights := def.section("lights")
	for w in [["LeftTipLights", lights.nav[0].pos], ["RightTipLights", lights.nav[1].pos], ["LeftTipLights", lights.strobe[0].pos],
			["RightTipLights", lights.strobe[1].pos], ["LandingLamps", lights.lamps[0].pos], ["LandingLamps", lights.lamps[1].pos]]:
		var p := Vector3(w[1][0], w[1][1], w[1][2])
		if not _box(_skin(w[0])).grow(0.004).has_point(p):
			return "the light at %s is outside %s %s" % [p, w[0], _box(_skin(w[0]))]
	var wing := PackedVector3Array()
	for m in WING:
		wing.append_array(_skin(m))
	var struts := Vector3(0, 0, -INF)
	for p in _skin("fuselage"):
		struts = p if absf(p.y) > 1.5 and p.z > struts.z else struts
	var over := _height(wing, struts)
	if struts.z < over.x or struts.z > over.y:
		return "the strut ends at %s, the wing there is %s" % [struts, over]
	for line in JSON.parse_string(FileAccess.get_file_as_string(def.path("hull"))).polylines:
		if not line.part in ["wing", "wingtip"]:
			continue
		for q in line.pts:
			var z := _height(wing, Vector3(lerpf(q[0], 1.5, 0.04), q[1] * 0.985, 0))  # just inside the edge
			if q[2] < z.x - 0.03 or q[2] > z.y + 0.03:
				return "crash outline %s: %s, the wing there is %s" % [line.part, q, z]
	return ""


## Lowest and highest z of the triangles over (p.x, p.y).
func _height(tris: PackedVector3Array, p: Vector3) -> Vector2:
	var out := Vector2(INF, -INF)
	for i in range(0, tris.size(), 3):
		var hit: Variant = Geometry3D.ray_intersects_triangle(Vector3(p.x, p.y, -9.0), Vector3.BACK, tris[i], tris[i + 1], tris[i + 2])
		if hit != null:
			out = Vector2(minf(out.x, hit.z), maxf(out.y, hit.z))
	return out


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
