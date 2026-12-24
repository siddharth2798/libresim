class_name BuildingShapes
extends RefCounted
## Near-only house shapes of the regional looks (tools/building/shapes.py, the SHP1 block of a .det tile): verandahs in
## Goa, the Konkan and Kerala, set-back upper rooms in Ladakh. Two unit meshes drawn as one MultiMesh per 960 m cell and
## shape, so a whole street costs one draw call and no per-house script work. BuildingDetail streams and places them.

const VERANDAH := 0  # twins of tools/building/shapes.py
const UPPER_ROOM := 1
const ROW := 16  # floats per instance: 3 x 4 transform, 4 custom
## Part of a unit mesh (UV.x), read by building_shapes.gdshader.
const ROOF := 0.0
const WALL := 1.0
const DARK := 2.0  # openings
const CAP := 3.0  # the parapet line

static var _meshes: Array[ArrayMesh] = []


## [look index, [[cell i, cell j, shape, count, PackedFloat32Array], ...]] of the SHP1 block at offset o, or [0, []].
static func parse(b: PackedByteArray, o: int) -> Array:
	if b.size() < o + 8 or b.slice(o, o + 4).get_string_from_ascii() != "SHP1":
		return [0, []]
	var look := b[o + 4]
	var groups := b.decode_u16(o + 6)
	o += 8
	var out := []
	for _g in groups:
		var n := b.decode_u32(o + 4)
		out.append([b[o], b[o + 1], b[o + 2], n, b.slice(o + 8, o + 8 + n * ROW * 4).to_float32_array()])
		o += 8 + n * ROW * 4
	return [look, out]


static func instance(group: Array) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh(group[2])
	mm.instance_count = group[3]
	mm.buffer = group[4]
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	return mi


## The unit mesh of a shape: x along the wall, y up, z outward (verandah) or centred (upper room).
static func mesh(shape: int) -> ArrayMesh:
	if _meshes.is_empty():
		_meshes = [_verandah(), _upper_room()]
	return _meshes[clampi(shape, 0, 1)]


static func _verandah() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# lean-to roof from the wall down to the eave, seen from both sides, and its front edge
	_quad(st, ROOF, Vector3(-0.52, 1.0, 0.0), Vector3(0.52, 1.0, 0.0), Vector3(0.52, 0.80, 1.05), Vector3(-0.52, 0.80, 1.05))
	_quad(st, ROOF, Vector3(-0.52, 0.80, 1.05), Vector3(0.52, 0.80, 1.05), Vector3(0.52, 0.76, 1.05), Vector3(-0.52, 0.76, 1.05))
	_box(st, WALL, Vector3(-0.5, -0.4, 0.0), Vector3(0.5, 0.06, 1.0))  # plinth, down into sloping ground
	for i in 4:
		var x := lerpf(-0.49, 0.47, i / 3.0)
		_box(st, WALL, Vector3(x, 0.06, 0.88), Vector3(x + 0.02, 0.80, 0.95))
	return st.commit()


static func _upper_room() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_box(st, WALL, Vector3(-0.5, 0.0, -0.5), Vector3(0.5, 0.88, 0.5))
	_box(st, CAP, Vector3(-0.52, 0.88, -0.52), Vector3(0.52, 1.0, 0.52))
	_quad(st, ROOF, Vector3(-0.47, 1.005, -0.47), Vector3(0.47, 1.005, -0.47), Vector3(0.47, 1.005, 0.47), Vector3(-0.47, 1.005, 0.47))
	for side in [-1.0, 1.0]:  # a door and a window on the two long faces
		var z: float = 0.505 * side
		_quad(st, DARK, Vector3(-0.32, 0.7, z), Vector3(-0.08, 0.7, z), Vector3(-0.08, 0.0, z), Vector3(-0.32, 0.0, z))
		_quad(st, DARK, Vector3(0.12, 0.7, z), Vector3(0.34, 0.7, z), Vector3(0.34, 0.32, z), Vector3(0.12, 0.32, z))
	return st.commit()


static func _quad(st: SurfaceTool, part: float, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	for v in [a, b, c, a, c, d]:
		st.set_uv(Vector2(part, 0.0))
		st.add_vertex(v)


## An open-bottomed box between two corners.
static func _box(st: SurfaceTool, part: float, lo: Vector3, hi: Vector3) -> void:
	var p := [Vector2(lo.x, lo.z), Vector2(hi.x, lo.z), Vector2(hi.x, hi.z), Vector2(lo.x, hi.z)]
	for i in 4:
		var a: Vector2 = p[i]
		var b: Vector2 = p[(i + 1) % 4]
		_quad(st, part, Vector3(a.x, hi.y, a.y), Vector3(b.x, hi.y, b.y), Vector3(b.x, lo.y, b.y), Vector3(a.x, lo.y, a.y))
	_quad(st, part, Vector3(lo.x, hi.y, lo.z), Vector3(hi.x, hi.y, lo.z), Vector3(hi.x, hi.y, hi.z), Vector3(lo.x, hi.y, hi.z))
