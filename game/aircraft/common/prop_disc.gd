class_name PropDisc
extends Node
## The faint disc of a turning propeller (C172, C208): a camera at 30 to 120 frames a second sees a few frozen blade
## positions per turn, so above idle the blades alone read as dark spokes stepping round (the model turns them at
## visual_rate of the real rpm, which keeps them from strobing backwards). The disc fades in with rpm, the blades stay.
## Data: model.propellers[i].disc in aircraft.json, opt-in (the A320's fans have FanBlur instead):
##   {"color": [r, g, b] blade back paint, "tip": [r, g, b] tip paint, "tip_from": radius fraction where it starts,
##    "blades": n, "hub_m": spinner radius (default: a mesh named *spinner*, else 12 % of the tip radius)}
## Built once per pivot (one quad, one material, one draw call each); the radius comes from the blade meshes under the
## pivot. The alpha is written only when it moves (PERFORMANCE-RULES 10). Transparent order: PRIORITY, with the light
## halos and before the canopy glass (aircraft_model.gd's list, rule 17). No shadows cast; every renderer and preset.

const SHADER := preload("res://aircraft/common/prop_disc.gdshader")
const PRIORITY := 2
const RPM_CLEAR := 250.0  # propeller rpm: blades alone at or below
const RPM_FULL := 1500.0
const PEAK := 0.55
const STEP := 0.01  # smallest alpha change written to the material

var _fdm_node: Node  # FdmNode (fdm.units[i].thruster.rpm)
var _discs: Array = []  # [ShaderMaterial, engine index, written alpha]


## Disc opacity at a propeller rpm: 0 at or below RPM_CLEAR, PEAK from RPM_FULL.
static func disc_alpha(rpm: float) -> float:
	return smoothstep(RPM_CLEAR, RPM_FULL, absf(rpm)) * PEAK


## (hub radius, tip radius, x of the blades' outer half) of the meshes under `pivot`, in the pivot's frame (it turns
## about its +X). Meshes named *spinner* give the hub; without one the hub is 12 % of the tip radius.
static func measure(pivot: Node3D) -> Vector3:
	var tip := 0.0
	var hub := 0.0
	var pts := PackedVector3Array()  # blade vertices in the pivot's frame
	for mi in pivot.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		var to_pivot := Transform3D.IDENTITY  # the mesh in the pivot's frame, without needing the tree
		var n3: Node = m
		while n3 != pivot and n3 is Node3D:
			to_pivot = (n3 as Node3D).transform * to_pivot
			n3 = n3.get_parent()
		var spinner := "spinner" in m.name.to_lower()
		for s in m.mesh.get_surface_count():  # once per flight, a few thousand vertices
			for v in m.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
				var c: Vector3 = to_pivot * v
				var r := Vector2(c.y, c.z).length()
				if spinner:
					hub = maxf(hub, r)
				else:
					tip = maxf(tip, r)
					pts.append(c)
	if tip <= 0.0:
		return Vector3.ZERO
	var xs := 0.0
	var n := 0
	for c in pts:
		if Vector2(c.y, c.z).length() > 0.5 * tip:
			xs += c.x
			n += 1
	return Vector3(hub if hub > 0.0 else tip * 0.12, tip, xs / maxf(n, 1))


## Build one disc for every propeller entry with "disc" data. `pivots` = [[Node3D pivot, engine index, entry], ...].
func build(fdm_node: Node, pivots: Array) -> void:
	_fdm_node = fdm_node
	for row in pivots:
		var entry: Dictionary = row[2]
		if not entry.has("disc"):
			continue
		var pv := row[0] as Node3D
		var size := measure(pv)
		if size.y <= 0.0:
			continue
		var d: Dictionary = entry.disc
		var mat := ShaderMaterial.new()
		mat.shader = SHADER
		mat.render_priority = PRIORITY
		mat.set_shader_parameter("hub", clampf(float(d.get("hub_m", size.x)) / size.y, 0.0, 0.9))
		mat.set_shader_parameter("blade_color", _color(d.get("color", [0.05, 0.05, 0.05])))
		mat.set_shader_parameter("tip_color", _color(d.get("tip", d.get("color", [0.05, 0.05, 0.05]))))
		mat.set_shader_parameter("tip_from", float(d.get("tip_from", 2.0)))
		mat.set_shader_parameter("blades", float(d.get("blades", 3)))
		var q := QuadMesh.new()
		q.orientation = PlaneMesh.FACE_X  # in the plane the blades turn in
		q.size = Vector2(2.0 * size.y, 2.0 * size.y)
		var mi := MeshInstance3D.new()
		mi.name = "prop_disc"
		mi.mesh = q
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = Vector3(size.z, 0.0, 0.0)
		pv.add_child(mi)  # before AircraftLights.tag_exterior, which puts it on the exterior's layer with the blades
		_discs.append([mat, int(row[1]), -1.0])
	set_process(not _discs.is_empty())
	_apply()


static func _color(a: Array) -> Color:
	return Color(float(a[0]), float(a[1]), float(a[2]))


func _process(_dt: float) -> void:
	_apply()


func _apply() -> void:
	if _fdm_node == null or _fdm_node.get("fdm") == null:
		return
	var units: Array = _fdm_node.fdm.units
	for row in _discs:
		var a := disc_alpha(units[row[1]].thruster.rpm) if row[1] < units.size() else 0.0
		if absf(a - float(row[2])) >= STEP or (a == 0.0 and row[2] != 0.0):
			(row[0] as ShaderMaterial).set_shader_parameter("alpha", a)
			row[2] = a
