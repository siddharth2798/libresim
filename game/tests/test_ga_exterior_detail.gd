extends Node
## The high-detail light aircraft (tools/blender/c172_hires/, tools/blender/c208_exterior.py): sized to the published
## figures (docs/knowledge/aircraft/<id>_exterior.md), the wheel data follows the tyres of the model, and the detail
## stays within its budget and has simpler levels for the distance.

## Budget: more triangles cost memory on every preset. The coarse models had 86,000 (12,800 of them seat rails) and 56,000.
const WANT := {
	"c172": {"tris": [100000, 150000], "parts": {"Propeller": 1.93}, "tyre": {"LeftWheel": 0.213, "RightWheel": 0.213},
		"radius_key": "wheel_main_l_rad", "track": ["LeftWheel", "RightWheel", 2.553],
		"has": ["TailLight", "BeaconLens", "LandingLamps", "LeftTipLights", "RightTipLights", "wing_left_wicks", "wing_right_wicks"]},
	"c208": {"tris": [110000, 160000], "parts": {"propeller": 2.59}, "tyre": {"main_wheel_L": 0.326, "main_wheel_R": 0.326},
		"radius_key": "wheel_main_l_rad", "track": ["main_wheel_L", "main_wheel_R", 3.56],
		"has": ["cowl_nose", "cowl_chin", "exhaust_stack", "nose_drag_link", "cargo_pod", "aerials", "wing_lamp_lenses"]},
}


static func _at(n: Node, root: Node) -> Transform3D:
	var t := Transform3D.IDENTITY
	while n != null and n != root:
		if n is Node3D:
			t = (n as Node3D).transform * t
		n = n.get_parent()
	return t


## Vertices of the named mesh in the data frame (x aft, y right, z up; the glb is x aft, y up, z left).
static func _points(root: Node, mesh_name: String) -> PackedVector3Array:
	var out := PackedVector3Array()
	var mi := root.find_child(mesh_name, true, false) as MeshInstance3D
	if mi == null:
		return out
	var t := _at(mi, root)
	for s in mi.mesh.get_surface_count():
		for v: Vector3 in mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
			var p := t * v
			out.append(Vector3(p.x, -p.z, p.y))
	return out


static func _middle(pts: PackedVector3Array) -> Vector3:
	var box := AABB(pts[0], Vector3.ZERO)
	for p in pts:
		box = box.expand(p)
	return box.get_center()


## Largest distance from the axis (parallel to `axis`) through the middle; axis -1: from the point itself.
static func _radius(pts: PackedVector3Array, axis: int, c: Vector3) -> float:
	var r := 0.0
	for p in pts:
		var d := p - c
		if axis >= 0:
			d[axis] = 0.0
		r = maxf(r, d.length())
	return r


func test_propeller_tyres_and_track_have_the_published_size() -> String:
	for id: String in WANT:
		var w: Dictionary = WANT[id]
		var def := AircraftDef.load_def(id)
		var root := (load(def.path("exterior")) as PackedScene).instantiate()
		var err := _sizes(id, w, def, root)
		root.free()
		if err != "":
			return err
	return ""


func _sizes(id: String, w: Dictionary, def: AircraftDef, root: Node) -> String:
	for n: String in w.has:
		if root.find_child(n, true, false) == null:
			return "%s: no %s" % [id, n]
	for n: String in w.parts:
		var pts := _points(root, n)
		if pts.is_empty():
			return "%s: no mesh %s" % [id, n]
		var hub: Array = def.section("damage").get("prop_hubs_m", [])[0]
		var vrp: Array = def.section("model").get("origin_m", def.config().get("metrics", {}).get("vrp_m", [0, 0, 0]))
		var g := AircraftModel.glb_basis(def.section("model")).inverse() * Vector3(hub[1] - vrp[1], hub[2] - vrp[2], hub[0] - vrp[0])
		var c := Vector3(g.x, -g.z, g.y)  # the hub in the drawing's frame
		var d := 2.0 * _radius(pts, -1, c)  # from the hub: the C172's axis is not the drawing's x axis
		if absf(d - float(w.parts[n])) > 0.03:
			return "%s: propeller %.3f m across its hub, not %.3f" % [id, d, w.parts[n]]
	var centre := {}
	for n: String in w.tyre:
		var pts := _points(root, n)
		centre[n] = _middle(pts)
		var r := _radius(pts, 1, centre[n])
		if absf(r - float(w.tyre[n])) > 0.008:
			return "%s: %s is %.3f m in radius, not %.3f" % [id, n, r, w.tyre[n]]
		var turns: float = def.section("model").wheel_radius_m[w.radius_key]
		if absf(r - turns) > 0.012:
			return "%s: %s is %.3f m in radius but turns as %.3f" % [id, n, r, turns]
	var track := absf((centre[w.track[1]] as Vector3).y - (centre[w.track[0]] as Vector3).y)
	return "" if absf(track - float(w.track[2])) < 0.03 else "%s: wheels %.3f m apart, not %.3f" % [id, track, w.track[2]]


func test_detail_is_within_its_budget_and_has_simpler_levels() -> String:
	for id: String in WANT:
		var path := AircraftDef.load_def(id).path("exterior")
		var root := (load(path) as PackedScene).instantiate()
		var tris := 0
		for n in root.find_children("*", "MeshInstance3D", true, false):
			var mesh := (n as MeshInstance3D).mesh
			for s in mesh.get_surface_count():
				tris += (mesh.surface_get_arrays(s)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		root.free()
		var lim: Array = WANT[id].tris
		print("    %s: %d triangles" % [id, tris])
		if tris < lim[0] or tris > lim[1]:
			return "%s: %d triangles, expected %d to %d" % [id, tris, lim[0], lim[1]]
		var import := ConfigFile.new()
		if import.load(path + ".import") == OK and not import.get_value("params", "meshes/generate_lods", false):
			return "%s is imported without simpler levels for the distance" % path
	return ""


## The pictures beside a model are the ones inside it. Godot leaves a picture with its own import settings alone when the
## model is built again, so the Caravan's new skin wore the old shadow maps (tools/blender/c208_lib.py write_images).
func test_pictures_beside_the_model_are_the_ones_in_it() -> String:
	for id: String in WANT:
		var path := AircraftDef.load_def(id).path("exterior")
		var b := FileAccess.get_file_as_bytes(path)
		var n := b.decode_u32(12)
		var doc: Dictionary = JSON.parse_string(b.slice(20, 20 + n).get_string_from_utf8())
		for im: Dictionary in doc.images:
			var v: Dictionary = doc.bufferViews[int(im.bufferView)]
			var at := 28 + n + int(v.get("byteOffset", 0))
			var beside := "%s_%s.png" % [path.get_basename(), im.name]
			if FileAccess.get_file_as_bytes(beside) != b.slice(at, at + int(v.byteLength)):
				return "%s is not the picture in %s" % [beside.get_file(), path]
	return ""
