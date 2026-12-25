class_name ControlFx
extends Node3D
## What the controls lesson draws on the aircraft (training/control_lesson.gd), a child of the AircraftModel so it tilts with it:
## the part that moves in one colour, dashes of air that bend over it, arrows for the push that results, and (top level, not
## tilted) the fixed reference line. Geometry is the control's "look" block (aircraft/<id>/controls_lesson.json, glb frame).
## Cheap on purpose: one MultiMesh of at most STREAKS boxes, three arrows, one dashed line, opaque unshaded materials and no
## shader, so it looks the same on every renderer; Low draws half the dashes. The colour is a material_override on the glb's
## pivot meshes and goes when another control is chosen or the node leaves.

const STREAKS := 144
const PART := Color("ffb020")  # the moving part, and drag
const PUSH := Color("1f6fd0")  # what the air does to the aircraft
const ARROW_R := 0.055
const HEAD_LEN := 0.38
const DASH := [0.22, 0.38]  # m: dash length, pitch
const CRUISE_FLOW := 5.0  # m/s, slow enough to follow

var look := {}
var signed := 0.0  # the control's value now, -1..1 (0..1 for power, flaps, brake)
var power := 0.5
var _model: AircraftModel
var _air: MultiMeshInstance3D
var _arrows: Array[Node3D] = []
var _line: MultiMeshInstance3D
var _line_kind := ""
var _part: Array[MeshInstance3D] = []
var _hot: StandardMaterial3D
var _t := 0.0
var _count := STREAKS


func setup(model: AircraftModel, low := false) -> void:
	_model = model
	_count = STREAKS / 2 if low else STREAKS
	_hot = flat(PART)
	_hot.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	_hot.emission_enabled = true
	_hot.emission = PART
	_hot.emission_energy_multiplier = 0.35
	_hot.cull_mode = BaseMaterial3D.CULL_DISABLED
	_air = _boxes(_count, flat(Color(0.97, 0.99, 1.0)))
	add_child(_air)
	for i in 3:
		var a := _arrow()
		add_child(a)
		_arrows.append(a)
	_line = _boxes(32, flat(Color(0.06, 0.14, 0.22)))
	_line.top_level = true
	add_child(_line)


func _exit_tree() -> void:
	_uncolour()


static func flat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	return m


func _boxes(n: int, mat: Material) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var box := BoxMesh.new()
	box.material = mat
	mm.mesh = box
	mm.instance_count = n
	mm.custom_aabb = AABB(Vector3(-12, -12, -12), Vector3(24, 24, 24))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## An arrow along its own +Y: a shaft of length 1 (scaled) and a head.
func _arrow() -> Node3D:
	var a := Node3D.new()
	var shaft := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = ARROW_R
	cyl.bottom_radius = ARROW_R
	cyl.height = 1.0
	cyl.radial_segments = 12
	cyl.rings = 1
	shaft.mesh = cyl
	var head := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = ARROW_R * 3.2
	cone.height = HEAD_LEN
	cone.radial_segments = 16
	cone.rings = 1
	head.mesh = cone
	for m in [shaft, head]:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		a.add_child(m)
	a.visible = false
	return a


## Show a control: its part coloured, its air and arrows. {} shows nothing.
func show_control(control: Dictionary) -> void:
	_uncolour()
	look = control.get("look", {})
	signed = 0.0
	for n in look.get("pivots", []):
		for m in _model.pivot_meshes(n):
			if m.name.begins_with("prop_disc"):
				continue  # the see-through sweep has its own material; painted, it is a solid square
			m.material_override = _hot
			_part.append(m)
	_air.visible = look.has("flow")
	for i in _arrows.size():
		var spec: Array = look.get("arrows", [])
		_arrows[i].visible = false
		if i < spec.size():
			var mat := flat(PART if spec[i].get("drag", false) else PUSH)
			for c in _arrows[i].get_children():
				(c as MeshInstance3D).material_override = mat
	_set_line(str(look.get("level", "")))


func _uncolour() -> void:
	for m in _part:
		if is_instance_valid(m):
			m.material_override = null
	_part.clear()


## glb frame [right, aft, up] -> this node's frame (the aircraft's).
func at(p: Array) -> Vector3:
	return _model.fg_to_local(Vector3(float(p[1]), float(p[0]), float(p[2])))


static func direction(d: Array) -> Vector3:
	return Vector3(float(d[0]), float(d[2]), float(d[1])).normalized()


func update(dt: float) -> void:
	if look.is_empty():
		return
	if look.has("flow"):
		_flow(dt, look.flow)
	var spec: Array = look.get("arrows", [])
	for i in mini(spec.size(), _arrows.size()):
		_point(_arrows[i], spec[i])


func _point(a: Node3D, s: Dictionary) -> void:
	var v := absf(signed) if s.get("one_way", false) else signed
	var length := absf(v) * float(s.len)
	a.visible = length > 0.1
	if not a.visible:
		return
	var dir := direction(s.dir) * signf(v)
	var side := Vector3.RIGHT if absf(dir.x) < 0.9 else Vector3.BACK
	var z := side.cross(dir).normalized()
	a.transform = Transform3D(Basis(dir.cross(z), dir, z), at(s.at))
	var shaft := a.get_child(0) as Node3D
	shaft.scale.y = length
	shaft.position.y = length * 0.5
	(a.get_child(1) as Node3D).position.y = length + HEAD_LEN * 0.5


## Where the tip of arrow `i` is (this node's frame), or null when it is not shown: the force label sits there.
func arrow_tip(i: int) -> Variant:
	if i >= _arrows.size() or not _arrows[i].visible:
		return null
	return _arrows[i].transform * Vector3(0.0, (_arrows[i].get_child(1) as Node3D).position.y + HEAD_LEN, 0.0)


## Dashes of air run aft past the part and bend behind its hinge by deg x the control's value.
func _flow(dt: float, f: Dictionary) -> void:
	var speed := CRUISE_FLOW
	var dash := 0.3
	if f.has("speed"):  # the propeller's own stream follows the power
		speed = lerpf(float(f.speed[0]), float(f.speed[1]), power)
		dash = lerpf(0.16, 0.66, power)
	_t += dt * speed
	var rows: Array = f.at
	var x0 := float(f.x[0])
	var span := float(f.x[1]) - x0
	var per := _count / rows.size()
	var n := 0
	for j in rows.size():
		var right := float(rows[j][0])
		var ang := deg_to_rad(float(f.deg) * signed) * (-1.0 if f.get("split", false) and right < 0.0 else 1.0)
		for i in per:
			var u := fposmod(float(i) / per * span + _t + j * 0.37, span)
			var p := stream_point(Vector3(right, float(rows[j][1]), x0 + u), float(f.hinge), str(f.axis), ang)
			var fade := clampf(minf(u / 0.8, (span - u) / 1.2), 0.05, 1.0)
			var b := Basis.IDENTITY
			if x0 + u > float(f.hinge):
				b = Basis(Vector3.RIGHT, -ang) if str(f.axis) == "up" else Basis(Vector3.UP, ang)
			b = b.scaled_local(Vector3(0.018 * fade, 0.018 * fade, dash))
			_air.multimesh.set_instance_transform(n, Transform3D(b, at([p.x, p.z, p.y])))
			n += 1
	if _air.multimesh.visible_instance_count != n:
		_air.multimesh.visible_instance_count = n


## A point of the stream (x right, y up, z aft, m) bent by `ang` behind the hinge: up, or to the right for axis "side".
static func stream_point(p: Vector3, hinge: float, axis: String, ang: float) -> Vector3:
	var off := tan(ang) * maxf(p.z - hinge, 0.0) * 1.15
	return p + (Vector3(0.0, off, 0.0) if axis == "up" else Vector3(off, 0.0, 0.0))


## The reference line: along the aircraft ("long") or across it ("wide"), level and on the first heading.
func _set_line(kind: String) -> void:
	_line.visible = kind != ""
	if kind == "" or kind == _line_kind:
		return
	_line_kind = kind
	var n := _line.multimesh.instance_count
	var along := Vector3.BACK if kind == "long" else Vector3.RIGHT
	var start := -4.3 if kind == "long" else -6.0
	for i in n:
		var b := Basis.IDENTITY.scaled_local(Vector3(0.02, 0.02, 0.02) + along * float(DASH[0]))
		_line.multimesh.set_instance_transform(i, Transform3D(b, along * (start + i * float(DASH[1]))))


## The reference line stays with the aircraft's place and heading, not its tilt.
func place_line(origin: Vector3, heading: Basis) -> void:
	var up := 0.5 if _line_kind == "wide" else 0.0
	var t := Transform3D(heading, origin + Vector3.UP * up)
	if not _line.global_transform.is_equal_approx(t):
		_line.global_transform = t


## The end of the reference line (world), for its label; null when it is not shown.
func line_end() -> Variant:
	if not _line.visible:
		return null
	return _line.global_transform * (Vector3(0.0, 0.0, -4.7) if _line_kind == "long" else Vector3(6.4, 0.0, 0.0))
