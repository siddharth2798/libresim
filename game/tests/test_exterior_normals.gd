extends Node
## Exterior models: every face of a useful size is lit on the side it faces. The C172 rudder had normals smoothed across
## its sharp edges, so on 0.48 m2 of it they pointed to the other side of the aircraft and the lighting drew a jagged
## black mark on the left of the tail (tools/blender/crease_normals_glb.py recomputed them). What a camera sees cannot
## be tested on the dummy renderer, so this compares the imported vertex normals with the faces.

const AWAY := -0.05  # dot(face normal, corner normal) below this faces away; imported normals are compressed, so not 0
const MAX_AREA_M2 := 0.005  # per mesh: slivers at joints stay (the largest: 38 cm2 of the C172's wing centre, at the flap's inner end)


## Area (m2) of the mesh's triangles that have a corner normal facing away from them.
static func facing_away_m2(mesh: Mesh) -> float:
	var sum := 0.0
	for s in mesh.get_surface_count():
		var arr := mesh.surface_get_arrays(s)
		var pos: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var nrm: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		for i in range(0, idx.size(), 3):
			var a := pos[idx[i]]
			var n := (pos[idx[i + 2]] - a).cross(pos[idx[i + 1]] - a)  # Godot's front faces are clockwise
			var twice := n.length()
			if twice < 1e-9:
				continue
			n /= twice
			if minf(n.dot(nrm[idx[i]]), minf(n.dot(nrm[idx[i + 1]]), n.dot(nrm[idx[i + 2]]))) < AWAY:
				sum += twice * 0.5
	return sum


func _check(id: String) -> String:
	var root := (load(AircraftDef.load_def(id).path("exterior")) as PackedScene).instantiate()
	var bad := PackedStringArray()
	var seen := 0
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		seen += 1
		var area := facing_away_m2((mi as MeshInstance3D).mesh)
		if area > MAX_AREA_M2:
			bad.append("%s %.4f m2" % [mi.name, area])
	root.free()
	if seen == 0:
		return "%s: no meshes in the exterior model" % id
	return "" if bad.is_empty() else "%s: faces lit from the wrong side (black marks): %s" % [id, ", ".join(bad)]


func test_c172_normals_face_their_faces() -> String:
	return _check("c172")


func test_a320_normals_face_their_faces() -> String:
	return _check("a320")


func test_c208_normals_face_their_faces() -> String:
	return _check("c208")
