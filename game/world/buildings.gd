class_name Buildings
extends Node3D
## Streams 3D OSM buildings (data/processed/buildings/<tx>_<ty>.bin, tools/10_buildings.py)
## for the level-0 terrain tiles within radius of the camera. Meshes are built on
## worker threads straight from the file bytes (no per-vertex script loops).
## Hidden above HIDE_AGL to save GPU when flying high (they'd be sub-pixel anyway).
## Collision footprints are separate (BuildingCollision): they follow the aircraft, not the camera.

var radius := 9000.0  # graphics presets
const HIDE_AGL := 2500.0
const MAX_LOADS := 2  # tiles finished per frame
const FORMATS := ["BLD1", "BLD2", "BLD3", "BLD4"]
## Building classes of BLD3 / BLD4 tiles (tools/ref/building_classes.json "classes", same order).
const CLASSES := ["unclassified", "house", "informal", "apartment", "tower", "commercial", "industrial", "warehouse",
	"institution", "worship", "farm", "shed", "airport"]

var _tiles := {}  # Vector2i -> MeshInstance3D (or null while loading)
var _done: Array = []
var _mutex := Mutex.new()
var _mats := {}  # regional look index -> its shared ShaderMaterial (BuildingLooks)
var _night := -1.0
var _timer := 0.0
var _dir := ""
var collision := BuildingCollision.new()
## The Compatibility (OpenGL) renderer in Godot 4.7.2 passes one channel per 4 bytes of a custom attribute
## (RGBA8: only red, buildings drew red; RGBA half: red and green), so there the customs are uploaded as RGBA
## floats: 24 more bytes per vertex, that renderer only.
var float_customs := false
var detail: BuildingDetail  # near rooftop clutter (.det files), world/building_detail.gd; made in _ready
var _detail_range := 1500.0


## Draw distance (m) of the near rooftop clutter; 0 turns it off (graphics presets).
func set_detail_range(m: float) -> void:
	_detail_range = m
	if detail != null:
		detail.range_m = m


func _ready() -> void:
	float_customs = Graphics.renderer() == "gl_compatibility"
	_dir = Paths.data("buildings")
	BuildingLooks.all()  # read before the loading threads need it
	detail = BuildingDetail.new()
	detail.range_m = _detail_range
	detail.float_customs = float_customs
	detail._dir = _dir
	detail.name = "Detail"
	add_child(detail)
	FloatingOrigin.shifted.connect(func(_d): _reposition())


func _process(dt: float) -> void:
	_mutex.lock()
	var batch := _done.slice(0, MAX_LOADS)
	_done = _done.slice(MAX_LOADS)
	_mutex.unlock()
	for item in batch:
		_add(item[0], item[1], item[2])
	var nt := NightSky.night_level(Props.get_f("environment/sun_elev_deg", 30.0))
	if absf(nt - _night) > 0.004 or (nt != _night and (nt == 0.0 or nt == 1.0)):  # write on change only (rule 10)
		_night = nt
		for m in _mats.values():
			(m as ShaderMaterial).set_shader_parameter("night", nt)
	visible = Props.get_f("fdm/agl_m", 0.0) < HIDE_AGL or not Props.has("fdm/agl_m")
	_timer -= dt
	if _timer > 0.0:
		return
	_timer = 0.5
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var w := FloatingOrigin.to_world(cam.global_position)
	var s := TerrainTileCache.TILE_SIZE_DEFAULT
	var want := {}
	var r := int(ceil(radius / s))
	var c := Vector2i(floori(w.x / s), floori(w.y / s))
	for j in range(-r, r + 1):
		for i in range(-r, r + 1):
			var k := c + Vector2i(i, j)
			var d := Vector2(w.x, w.y).distance_to(Vector2((k.x + 0.5) * s, (k.y + 0.5) * s)) - s * 0.71
			if d < radius:
				want[k] = true
	for k in want:
		if not _tiles.has(k) and FileAccess.file_exists(_path(k)):
			_tiles[k] = null
			WorkerThreadPool.add_task(_load.bind(k))
	for k in _tiles.keys():
		if not want.has(k) and _tiles[k] != null:
			_tiles[k].queue_free()
			_tiles.erase(k)


func _path(k: Vector2i) -> String:
	return _dir.path_join("%d_%d.bin" % [k.x, k.y])


func _load(k: Vector2i) -> void:
	var raw := FileAccess.get_file_as_bytes(_path(k))
	var b := raw.decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP)
	var magic := b.slice(0, 4).get_string_from_ascii() if b.size() >= 12 else ""
	if not magic in FORMATS:
		return
	var nv := b.decode_u32(4)
	var ni := b.decode_u32(8)
	var o := 12
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = b.slice(o, o + nv * 12).to_vector3_array()
	o += nv * 12
	arrays[Mesh.ARRAY_CUSTOM0] = b.slice(o, o + nv * 4)
	o += nv * 4
	# BLD2 (tools/building/geom.py) adds CUSTOM1 = wall height, parapet band, rooftop kind; BLD1 tiles get zeros.
	# BLD3 is BLD2 with the building class in the low 4 bits of the wall height (class_of()); BLD4 adds a colour set
	# in bits 4-5 (region_of()), the layout is otherwise the same. Newer tiles end with the regional look.
	if magic != "BLD1":
		arrays[Mesh.ARRAY_CUSTOM1] = b.slice(o, o + nv * 4)
		o += nv * 4
	else:
		var z := PackedByteArray()
		z.resize(nv * 4)
		arrays[Mesh.ARRAY_CUSTOM1] = z
	arrays[Mesh.ARRAY_INDEX] = b.slice(o, o + ni * 4).to_int32_array()
	var look := look_of(b, o + ni * 4, region_of(arrays[Mesh.ARRAY_CUSTOM1][0] if nv > 0 else 0, magic))
	var mesh := ArrayMesh.new()
	var rgba := Mesh.ARRAY_CUSTOM_RGBA8_UNORM
	if float_customs:
		arrays[Mesh.ARRAY_CUSTOM0] = to_floats(arrays[Mesh.ARRAY_CUSTOM0], nv)
		arrays[Mesh.ARRAY_CUSTOM1] = to_floats(arrays[Mesh.ARRAY_CUSTOM1], nv)
		rgba = Mesh.ARRAY_CUSTOM_RGBA_FLOAT
	var fmt := (rgba << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (rgba << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, fmt)
	_mutex.lock()
	_done.append([k, mesh, look])
	_mutex.unlock()


## RGBA8 custom bytes (nv x 4) as RGBA floats with the same 0..1 values (nv x 4 floats), converted natively.
static func to_floats(rgba8: PackedByteArray, nv: int) -> PackedFloat32Array:
	if nv == 0:
		return PackedFloat32Array()
	var img := Image.create_from_data(nv, 1, false, Image.FORMAT_RGBA8, rgba8)
	img.convert(Image.FORMAT_RGBAF)
	return img.get_data().to_float32_array()


## Building class index of a BLD3 / BLD4 vertex from its CUSTOM1 bytes (low 4 bits of the wall height; 0 on
## BLD1 / BLD2).
static func class_of(custom1_r: int, magic: String) -> int:
	return custom1_r & 15 if magic in ["BLD3", "BLD4"] else 0


## Regional look index of a tile: its LOOK trailer at offset o, or for older tiles the colour set of its vertices.
static func look_of(b: PackedByteArray, o: int, region: int) -> int:
	if b.size() >= o + 5 and b.slice(o, o + 4).get_string_from_ascii() == "LOOK":
		return mini(b[o + 4], BuildingLooks.all().size() - 1)
	return BuildingLooks.of_legacy(region)


## The shared material of a look, made when its first tile arrives.
func material(look: int) -> ShaderMaterial:
	if not _mats.has(look):
		var m := ShaderMaterial.new()
		m.shader = preload("res://world/building.gdshader")
		BuildingLooks.apply(m, look)
		m.set_shader_parameter("night", maxf(_night, 0.0))
		_mats[look] = m
	return _mats[look]


## Colour set of a BLD4 vertex: bits 4-5 of the wall height (0 city, 1 konkan, 2 kerala); 0 before BLD4.
static func region_of(custom1_r: int, magic: String) -> int:
	return (custom1_r >> 4) & 3 if magic == "BLD4" else 0


## Roof height (m AMSL) of the building containing world (east, north), else -INF.
func building_top_at(east: float, north: float) -> float:
	return collision.top_at(east, north)


## Collision footprints near a point (BuildingCollision.near), for FDM.obstacles.
func near(e: float, n: float, r: float, out: Array) -> void:
	collision.near(e, n, r, out)


## Call every physics tick with the aircraft ENU position and velocity.
func focus_aircraft(e: float, n: float, ve: float, vn: float) -> void:
	collision.focus(e, n, ve, vn)


## Aircraft (re)placed: make sure its tile's footprints are there before the first step.
func place_aircraft(e: float, n: float) -> void:
	collision.load_now(e, n)


func _exit_tree() -> void:
	collision.wait_all()


func _add(k: Vector2i, mesh: ArrayMesh, look := 0) -> void:
	if not _tiles.has(k):
		return
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material(look)
	mi.cast_shadow = SceneryQuality.mode_for(self)  # graphics presets (world/scenery_quality.gd)
	mi.set_meta("tile", k)
	add_child(mi)
	_tiles[k] = mi
	_place(mi, k)


func _place(mi: MeshInstance3D, k: Vector2i) -> void:
	var s := TerrainTileCache.TILE_SIZE_DEFAULT
	var p := FloatingOrigin.to_render(Vector3(k.x * s, k.y * s, 0.0))
	mi.position = p


func _reposition() -> void:
	for k in _tiles:
		if _tiles[k] != null:
			_place(_tiles[k], k)
