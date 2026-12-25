class_name TrafficModel
extends Node3D
## What a traffic aircraft looks like: the Caravan's exterior (46 surfaces; the C172's has 108), drawn by size (VisRanges:
## its small parts go first, the whole aircraft at about 4 km on High), a turning propeller near the camera, and light
## halos: beacon with the engine running, strobes in the air, position lights at night. No cockpit, no lamps, no shadows
## from its lights. Origin = under the wheels; -Z nose. The mesh, its LODs and textures are shared by all of them.

const IDS := ["c208", "c172"]  # the first one installed
const PROP_M := 600.0          # the propeller turns when the camera is nearer
const PROP_RATE := 26.0        # rad/s, as the exterior's visual rate at cruise rpm

var _body: Node3D
var _prop: Node3D
var _nav: Array[ShaderMaterial] = []
var _beacon: ShaderMaterial
var _strobe: ShaderMaterial
var _level := {}               # material -> last level written


static func aircraft() -> String:
	for id in IDS:
		if AircraftDef.installed(id):
			return id
	return ""


static func path() -> String:
	var id := aircraft()
	return AircraftDef.load_def(id).path("exterior") if id != "" else ""


func build(scene: PackedScene) -> void:
	var def := AircraftDef.load_def(aircraft())
	var cfg := def.config()
	var c: Array = cfg.get("mass", {}).get("empty_cg_m", cfg.get("empty_cg_m", cfg.metrics.vrp_m))
	var cg := Vector3(c[0], c[1], c[2])
	var o: Array = def.section("model").get("origin_m", cfg.metrics.vrp_m)
	var inst: Node3D = scene.instantiate()
	inst.transform = Transform3D(Basis(Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(-1, 0, 0)), _at(o, cg))
	_body = Node3D.new()
	add_child(_body)
	_body.add_child(inst)
	_body.position.y = -_lowest(_body)
	AircraftModel.fix_glass(inst)
	AircraftModel.matte_tyres(inst)
	VisRanges.tag_tree(inst)
	_prop = inst.find_child("pivot_prop", true, false) as Node3D
	var li := def.section("lights")
	for d in li.get("nav", []):
		var col := Color(1.0, 0.1, 0.05) if d.side == "left" else (Color(0.1, 1.0, 0.3) if d.side == "right" else Color(1.0, 0.95, 0.85))
		_nav.append(_halo([_at(d.pos, cg)], col, 0.9))
	_beacon = _halo(li.get("beacon", []).map(func(d): return _at(d.pos, cg)), Color(1.0, 0.12, 0.05), 1.2)
	_strobe = _halo(li.get("strobe", []).map(func(d): return _at(d.pos, cg)), Color(0.9, 0.95, 1.0), 1.4)


## Pose between two ticks (`k` 0..1) of the agent; `e`, `n`, `u` = world position of its wheels, `hdg` its grid heading (rad).
func place(e: float, n: float, u: float, hdg: float, pitch: float, bank: float) -> void:
	position = FloatingOrigin.to_render_d(e, n, u)
	rotation.y = -hdg
	_body.rotation = Vector3(pitch, 0.0, bank)


func animate(dt: float, t: float, cam: Vector3, a: TrafficAgent, night: float) -> void:
	var running := a.phase != "parked"
	if _prop != null and running and position.distance_squared_to(cam) < PROP_M * PROP_M:
		_prop.rotate_object_local(Vector3.RIGHT, -PROP_RATE * dt)
	_shine(_beacon, LightLogic.beacon_level(t) if running else 0.0)
	_shine(_strobe, 1.0 if a.airborne() and LightLogic.strobe_on(t) else 0.0)
	if night <= 0.0 or not running:
		for m in _nav:
			_shine(m, 0.0)
		return
	var to := to_local(cam) if is_inside_tree() else Vector3.BACK
	var az := rad_to_deg(atan2(to.x, -to.z))
	for i in _nav.size():
		_shine(_nav[i], snappedf(LightLogic.nav_sector(i, az) * night, 0.05))


## Structural metres (x aft, y right, z up) -> the body's frame, CG at the origin.
static func _at(p: Array, cg: Vector3) -> Vector3:
	return Vector3(float(p[1]) - cg.y, float(p[2]) - cg.z, float(p[0]) - cg.x)


func _halo(at: Array, col: Color, size: float) -> ShaderMaterial:
	var hm := LightParts.halo_mat()
	var ls := LightSet.new()
	for p in at:
		ls.add(p.x, -p.z, p.y, col, Vector2.ZERO, 4.0, 0.0, false, 0.0, size)
	if not at.is_empty():
		_body.add_child(ls.make_instance(hm, "halo"))
	return hm


func _shine(m: ShaderMaterial, level: float) -> void:
	if float(_level.get(m, 0.0)) != level:  # only on a change (PERFORMANCE-RULES 10)
		_level[m] = level
		m.set_shader_parameter("level", level)


## The lowest point of the meshes in `root`'s frame: the tyres.
static func _lowest(root: Node3D) -> float:
	var low := 1e9
	for m in root.find_children("*", "MeshInstance3D", true, false):
		var t := Transform3D.IDENTITY
		var n: Node = m
		while n != root and n is Node3D:
			t = (n as Node3D).transform * t
			n = n.get_parent()
		low = minf(low, (t * (m as MeshInstance3D).get_aabb()).position.y)
	return low if low < 1e8 else 0.0
