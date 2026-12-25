class_name BuildingDetail
extends Node3D
## Near-detail building clutter (docs/BUILDINGS-PLAN.md B3; data/processed/buildings/<tx>_<ty>.det from
## tools/building/clutter.py): rooftop water tanks, AC units, solar heaters, masts, chimneys. Streamed only for the
## level-0 tiles within `range_m` of the camera (0 = off: the Low preset), one MeshInstance3D per 960 m cell with its
## origin at the cell centre and a visibility range of `range_m`, so a frame draws only the cells around the camera.
## Meshes are built on worker threads straight from the file bytes. Child of Buildings (hidden with it).
## The same files carry the regional house shapes, verandahs and upper rooms (BuildingShapes).

const CELL := 960.0  # twin of tools/building/clutter.py CELL
const MAX_LOADS := 1  # tiles finished per frame
## Draw distance (m) of the clutter per graphics preset (docs/BUILDINGS-PLAN.md section 6).
const RANGES := {"low": 0.0, "medium": 1000.0, "high": 1500.0, "ultra": 2500.0, "max": 2500.0}

var range_m := 1500.0:
	set(v):
		range_m = v
		for k in _tiles:
			if _tiles[k] != null:
				for mi in (_tiles[k] as Node3D).get_children():
					(mi as GeometryInstance3D).visibility_range_end = v
var float_customs := false  # Compatibility renderer: customs as RGBA floats (see Buildings)
var _dir := ""
var _tiles := {}  # Vector2i -> Node3D holding the cell meshes (or null while loading)
var _flying := {}  # Vector2i -> WorkerThreadPool task id while loading
var _done: Array = []
var _mutex := Mutex.new()
var _mat := ShaderMaterial.new()
var _shape_mats := {}  # regional look index -> ShaderMaterial of the house shapes
var _night := -1.0
var _timer := 0.0


func _ready() -> void:
	_mat.shader = preload("res://world/building_detail.gdshader")
	if _dir == "":
		_dir = Paths.data("buildings")
	FloatingOrigin.shifted.connect(func(_d): _reposition())


func _process(dt: float) -> void:
	_mutex.lock()
	var batch := _done.slice(0, MAX_LOADS)
	_done = _done.slice(MAX_LOADS)
	_mutex.unlock()
	for item in batch:
		if _flying.has(item[0]):
			WorkerThreadPool.wait_for_task_completion(_flying[item[0]])  # finished: just releases it
			_flying.erase(item[0])
		_add(item[0], item[1], item[2])
	var nt := NightSky.night_level(Props.get_f("environment/sun_elev_deg", 30.0))
	if absf(nt - _night) > 0.004:  # write on change only (docs/PERFORMANCE-RULES.md rule 10)
		_night = nt
		_mat.set_shader_parameter("night", nt)
		for m in _shape_mats.values():
			(m as ShaderMaterial).set_shader_parameter("night", nt)
	_timer -= dt
	if _timer > 0.0:
		return
	_timer = 0.5
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	update_wanted(FloatingOrigin.to_world(cam.global_position))


## Start loading tiles near world (east, north) and free the far ones (with 30 % hysteresis).
func update_wanted(w: Vector3) -> void:
	var s := TerrainTileCache.TILE_SIZE_DEFAULT
	var c := Vector2i(floori(w.x / s), floori(w.y / s))
	for j in range(-1, 2):
		for i in range(-1, 2):
			var k := c + Vector2i(i, j)
			var d := _tile_dist(w, k)
			if range_m > 0.0 and d < range_m and not _tiles.has(k) and FileAccess.file_exists(_path(k)):
				_tiles[k] = null
				_flying[k] = WorkerThreadPool.add_task(_load.bind(k))
	for k in _tiles.keys():
		if _tiles[k] != null and (range_m <= 0.0 or _tile_dist(w, k) > range_m * 1.3):
			_tiles[k].queue_free()
			_tiles.erase(k)


static func _tile_dist(w: Vector3, k: Vector2i) -> float:
	var s := TerrainTileCache.TILE_SIZE_DEFAULT
	var p := Vector2(clampf(w.x, k.x * s, (k.x + 1) * s), clampf(w.y, k.y * s, (k.y + 1) * s))
	return Vector2(w.x, w.y).distance_to(p)


func _path(k: Vector2i) -> String:
	return _dir.path_join("%d_%d.det" % [k.x, k.y])


func _load(k: Vector2i) -> void:
	var d := read(FileAccess.get_file_as_bytes(_path(k)), float_customs)
	_mutex.lock()
	_done.append([k, d["cells"], d["shapes"]])
	_mutex.unlock()


## [[cell i, cell j, ArrayMesh]] from the bytes of a gzipped BDT1 file ([] if it is not one).
static func parse(raw: PackedByteArray, floats := false) -> Array:
	return read(raw, floats)["cells"]


## {cells: as parse(), shapes: [look index, groups] (BuildingShapes.parse)} of a .det file.
static func read(raw: PackedByteArray, floats := false) -> Dictionary:
	var b := raw.decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP) if raw.size() > 0 else PackedByteArray()
	if b.size() < 6 or b.slice(0, 4).get_string_from_ascii() != "BDT1":
		return {"cells": [], "shapes": [0, []]}
	var out := []
	var o := 6
	for _c in b.decode_u16(4):
		var ci := b[o]
		var cj := b[o + 1]
		var nv := b.decode_u32(o + 2)
		var ni := b.decode_u32(o + 6)
		o += 10
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = b.slice(o, o + nv * 12).to_vector3_array()
		o += nv * 12
		var c0 := b.slice(o, o + nv * 4)
		o += nv * 4
		arrays[Mesh.ARRAY_INDEX] = b.slice(o, o + ni * 4).to_int32_array()
		o += ni * 4
		var fmt := Mesh.ARRAY_CUSTOM_RGBA8_UNORM
		arrays[Mesh.ARRAY_CUSTOM0] = c0
		if floats:
			arrays[Mesh.ARRAY_CUSTOM0] = Buildings.to_floats(c0, nv)
			fmt = Mesh.ARRAY_CUSTOM_RGBA_FLOAT
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, fmt << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		out.append([ci, cj, mesh])
	return {"cells": out, "shapes": BuildingShapes.parse(b, o)}


func _shape_material(look: int) -> ShaderMaterial:
	if not _shape_mats.has(look):
		var m := ShaderMaterial.new()
		m.shader = preload("res://world/building_shapes.gdshader")
		BuildingLooks.apply(m, look)
		m.set_shader_parameter("night", maxf(_night, 0.0))
		_shape_mats[look] = m
	return _shape_mats[look]


func _add(k: Vector2i, cells: Array, shapes := [0, []]) -> void:
	if not _tiles.has(k):
		return
	var holder := Node3D.new()
	holder.set_meta("tile", k)
	for c in cells:
		var mi := MeshInstance3D.new()
		mi.mesh = c[2]
		_hang(holder, mi, c, _mat)
	for g in shapes[1]:
		_hang(holder, BuildingShapes.instance(g), g, _shape_material(shapes[0]))
	add_child(holder)
	_tiles[k] = holder
	_place(holder, k)


## Put a cell's mesh or instances (cell i, j first in c) into its tile's holder.
func _hang(holder: Node3D, mi: GeometryInstance3D, c: Array, mat: Material) -> void:
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # small parts: no shadow pass cost
	mi.visibility_range_end = range_m
	mi.position = Vector3((c[0] + 0.5) * CELL, 0.0, -(c[1] + 0.5) * CELL)
	holder.add_child(mi)


func _place(n: Node3D, k: Vector2i) -> void:
	var s := TerrainTileCache.TILE_SIZE_DEFAULT
	n.position = FloatingOrigin.to_render(Vector3(k.x * s, k.y * s, 0.0))


func _reposition() -> void:
	for k in _tiles:
		if _tiles[k] != null:
			_place(_tiles[k], k)


## Every WorkerThreadPool task is waited for; never free the node under a running task.
func _exit_tree() -> void:
	for id in _flying.values():
		WorkerThreadPool.wait_for_task_completion(id)
	_flying.clear()
