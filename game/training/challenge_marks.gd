class_name ChallengeMarks
extends Node3D
## Ground marks that are part of a challenge (challenges.json "marks"), shown at every assist level:
##   "spot"       a white bar across the runway at mark_m (m past the threshold), with a dark band SPOT_BAND either side
##   "stop_line"  a red bar across the runway at stop_m
## Flat boxes just above the runway (LIFT), unshaded, one shared material per colour, opaque so they write depth, with an
## explicit render_priority above the runway paint (PERFORMANCE-RULES 17). Positions are kept in world (ENU) coordinates
## and re-placed on a floating-origin shift (two or three nodes).

const LIFT := 0.3  # the runway strip is draped at ground height and its shader wins the depth test (airport_builder.gd)
const BAR_DEPTH := 2.0
const SPOT_BAND := 10.0
const PRIORITY := 2

var items: Array = []  # [MeshInstance3D, Vector3 enu, kind]
var _mats := {}


## `lesson`: the challenge; `rw`: {thr: Vector2, hdg: deg true, elev: m, length: m} (TrainingSnapshot.rw).
func setup(lesson: Dictionary, rw: Dictionary, height_fn := Callable()) -> void:
	for k in ["white", "dark", "red"]:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = {"white": Color(0.95, 0.95, 0.92), "dark": Color(0.12, 0.13, 0.15), "red": Color(0.9, 0.12, 0.1)}[k]
		m.disable_receive_shadows = true
		m.render_priority = PRIORITY
		_mats[k] = m
	var width := 30.0
	for m in lesson.get("marks", []):
		match str(m):
			"spot":
				var at := float(lesson.get("mark_m", 0.0))
				_bar(rw, at - BAR_DEPTH * 0.5 - SPOT_BAND * 0.5, SPOT_BAND, width, "dark", height_fn)
				_bar(rw, at + BAR_DEPTH * 0.5 + SPOT_BAND * 0.5, SPOT_BAND, width, "dark", height_fn)
				_bar(rw, at, BAR_DEPTH, width, "white", height_fn)
			"stop_line":
				_bar(rw, float(lesson.get("stop_m", 0.0)), BAR_DEPTH, width, "red", height_fn)
	FloatingOrigin.shifted.connect(_on_shift)


## ENU point `along` m past the threshold on the centreline.
static func point(rw: Dictionary, along: float) -> Vector2:
	var h := deg_to_rad(float(rw.hdg))
	return (rw.thr as Vector2) + Vector2(sin(h), cos(h)) * along


func _bar(rw: Dictionary, along: float, depth: float, width: float, mat: String, height_fn: Callable) -> void:
	var box := BoxMesh.new()
	box.size = Vector3(width, 0.04, depth)
	var mi := MeshInstance3D.new()
	mi.mesh = box
	mi.material_override = _mats[mat]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.rotation.y = -deg_to_rad(float(rw.hdg))
	var p := point(rw, along)
	var z: float = height_fn.call(p.x, p.y) if height_fn.is_valid() else float(rw.elev)
	var enu := Vector3(p.x, p.y, z + LIFT)
	add_child(mi)
	items.append([mi, enu, mat])
	mi.global_position = FloatingOrigin.to_render_d(enu.x, enu.y, enu.z)


func _on_shift(_d) -> void:
	for it in items:
		(it[0] as MeshInstance3D).global_position = FloatingOrigin.to_render_d(it[1].x, it[1].y, it[1].z)
