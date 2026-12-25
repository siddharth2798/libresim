extends Node
## The high-detail A320 exterior (tools/blender/a320_hires/): sized to the Airbus / EASA figures, the data that must sit
## on the engines follows them, the cabin windows are real openings, and the detail stays within its budget.

const GLB := "res://aircraft/a320/models/exterior.glb"
const ENGINE_AXES_M := 11.51  # EASA type certificate data sheet A.064
const TAILPLANE_M := 12.45  # Airbus A320 Aircraft Characteristics, general dimensions
const WINDOWS := 39  # per side
const MIN_TRIS := 300000  # the coarse model had 75,674
const MAX_TRIS := 680000  # a budget: more costs memory on every preset


## Frame of the data files (x aft, y right, z up) from the glb's (x aft, y up, z left).
static func _data(v: Vector3) -> Vector3:
	return Vector3(v.x, -v.z, v.y)


static func _at(n: Node, root: Node) -> Transform3D:
	var t := Transform3D.IDENTITY
	while n != null and n != root:
		if n is Node3D:
			t = (n as Node3D).transform * t
		n = n.get_parent()
	return t


## Vertices of the named mesh in the data frame; with `tris`, three per triangle.
static func _points(root: Node, mesh_name: String, tris := false) -> PackedVector3Array:
	var out := PackedVector3Array()
	var mi := root.find_child(mesh_name, true, false) as MeshInstance3D
	if mi == null:
		return out
	var t := _at(mi, root)
	for s in mi.mesh.get_surface_count():
		var arr := mi.mesh.surface_get_arrays(s)
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		if tris:
			for i in (arr[Mesh.ARRAY_INDEX] as PackedInt32Array):
				out.append(_data(t * vs[i]))
		else:
			for v in vs:
				out.append(_data(t * v))
	return out


func test_engines_and_their_data_sit_at_the_published_spacing() -> String:
	var root := (load(GLB) as PackedScene).instantiate()
	var fan := {}
	for side in ["L", "R"]:
		var n := root.find_child("pivot_fan_" + side, true, false)
		if n != null:
			fan[side] = _data(_at(n, root).origin)
	root.free()
	if fan.size() != 2:
		return "fan pivots missing"
	var axes: float = fan.R.y - fan.L.y
	if absf(axes - ENGINE_AXES_M) > 0.02:
		return "engine axes %.3f m apart, not %.2f" % [axes, ENGINE_AXES_M]
	var pivots: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(GLB.replace(".glb", "_pivots.json")))
	var places := {"left fan pivot": pivots.fan_L.p1[1], "right fan pivot": pivots.fan_R.p1[1]}
	_collect(AircraftDef.load_def("a320").data, "", places)
	if places.size() != 6:
		return "expected two service and two shimmer positions, got %s" % str(places.keys())
	for k: String in places:
		var want: float = fan.L.y if float(places[k]) < 0.0 else fan.R.y
		if absf(float(places[k]) - want) > 0.03:
			return "%s at y %.3f, the engine is at %.3f" % [k, places[k], want]
	return ""


## The y of every engine entry with "intake_m" (ground services) and every "jet" shimmer.
func _collect(v: Variant, path: String, out: Dictionary) -> void:
	if v is Dictionary:
		if v.has("intake_m") and v.has("at"):
			out[path] = v.at[1]
		elif v.get("kind") is String and v.kind == "jet" and v.has("pos"):
			out[path] = v.pos[1]
		for k in v:
			_collect(v[k], "%s/%s" % [path, k], out)
	elif v is Array:
		for i in v.size():
			_collect(v[i], "%s/%d" % [path, i], out)


func test_tailplane_has_the_published_span() -> String:
	var root := (load(GLB) as PackedScene).instantiate()
	var pts := _points(root, "Hstabs")
	root.free()
	var lo := INF
	var hi := -INF
	for p in pts:
		lo = minf(lo, p.y)
		hi = maxf(hi, p.y)
	return "" if absf(hi - lo - TAILPLANE_M) < 0.05 else "tailplane span %.3f m, not %.2f" % [hi - lo, TAILPLANE_M]


## Behind each pane there is an opening in the skin: were the skin whole, a coarser detail level of it could cover the
## pane, and it did (dark smears on the lit windows at night).
func test_cabin_windows_are_openings_in_the_skin() -> String:
	var root := (load(GLB) as PackedScene).instantiate()
	var glass := _points(root, "detail_cabin_glass")
	var wells := _points(root, "detail_window_wells")
	var body := _points(root, "body", true)
	root.free()
	if glass.is_empty() or wells.is_empty():
		return "no cabin glass or no dark recess behind it"
	for side: float in [-1.0, 1.0]:
		var xs := PackedFloat32Array()
		var z := 0.0
		for p in glass:
			if p.y * side > 0.0:
				xs.append(p.x)
				z += p.z
		z /= maxi(xs.size(), 1)
		xs.sort()
		var centres := PackedFloat32Array()
		var from := 0
		for i in range(1, xs.size() + 1):
			if i == xs.size() or xs[i] - xs[i - 1] > 0.1:
				centres.append((xs[from] + xs[i - 1]) * 0.5)
				from = i
		if centres.size() != WINDOWS:
			return "%d windows on side %d, not %d" % [centres.size(), int(side), WINDOWS]
		for i in range(0, body.size(), 3):
			var a := body[i]
			if a.y * side < 1.5 or absf(a.z - z) > 0.6:
				continue
			for x in centres:
				if absf(a.x - x) > 0.6:
					continue
				if Geometry3D.ray_intersects_triangle(Vector3(x, side * 4.0, z), Vector3(0.0, -side, 0.0), a, body[i + 1], body[i + 2]) != null:
					return "skin across the window at x %.2f, side %d" % [x, int(side)]
	return ""


func test_detail_is_within_its_budget_and_has_simpler_levels() -> String:
	var root := (load(GLB) as PackedScene).instantiate()
	var tris := 0
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mesh := (n as MeshInstance3D).mesh
		for s in mesh.get_surface_count():
			tris += (mesh.surface_get_arrays(s)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	root.free()
	if tris < MIN_TRIS or tris > MAX_TRIS:
		return "%d triangles, expected %d to %d" % [tris, MIN_TRIS, MAX_TRIS]
	var import := ConfigFile.new()
	if import.load(GLB + ".import") == OK and not import.get_value("params", "meshes/generate_lods", false):
		return "exterior.glb is imported without simpler levels for the distance"
	return ""
