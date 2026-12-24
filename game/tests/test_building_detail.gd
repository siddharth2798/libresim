extends Node
## Near-detail building clutter (docs/BUILDINGS-PLAN.md B3; world/building_detail.gd, tools/building/clutter.py):
## BDT1 parsing (cells, vertices relative to the cell centre, CUSTOM0 RGBA8 or floats on the Compatibility renderer),
## draw ranges per preset (off on Low, growing with the preset), streaming only near the camera, constants that twin
## the pipeline, and Buildings handing its renderer choice and range to the detail streamer.


func _bdt(cells: Array) -> PackedByteArray:
	var b := PackedByteArray()
	b.append_array("BDT1".to_ascii_buffer())
	var h := PackedByteArray()
	h.resize(2)
	h.encode_u16(0, cells.size())
	b.append_array(h)
	for c in cells:
		var head := PackedByteArray([c[0], c[1], 0, 0, 0, 0, 0, 0, 0, 0])
		head.encode_u32(2, 3)
		head.encode_u32(6, 3)
		b.append_array(head)
		b.append_array(PackedVector3Array([Vector3(0, 10, 0), Vector3(1, 10, 0), Vector3(0, 11, 0)]).to_byte_array())
		b.append_array(PackedByteArray([20, 20, 22, 1, 20, 20, 22, 1, 20, 20, 22, 1]))
		b.append_array(PackedInt32Array([0, 2, 1]).to_byte_array())
	return b.compress(FileAccess.COMPRESSION_GZIP)


func test_parse_cells_and_formats() -> String:
	var cells := BuildingDetail.parse(_bdt([[0, 0], [3, 7]]))
	if cells.size() != 2 or cells[1][0] != 3 or cells[1][1] != 7:
		return "expected cells (0,0) and (3,7), got %s" % [cells]
	var m: ArrayMesh = cells[0][2]
	var c0 := (m.surface_get_format(0) >> Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) & Mesh.ARRAY_FORMAT_CUSTOM_MASK
	if c0 != Mesh.ARRAY_CUSTOM_RGBA8_UNORM:
		return "CUSTOM0 should be RGBA8 normally"
	var f := BuildingDetail.parse(_bdt([[1, 1]]), true)
	var cf := ((f[0][2] as ArrayMesh).surface_get_format(0) >> Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) & Mesh.ARRAY_FORMAT_CUSTOM_MASK
	if cf != Mesh.ARRAY_CUSTOM_RGBA_FLOAT:
		return "CUSTOM0 should be RGBA floats on the Compatibility renderer"
	if not BuildingDetail.parse(PackedByteArray()).is_empty() or not BuildingDetail.parse("nope".to_ascii_buffer()).is_empty():
		return "bad input should parse to no cells"
	return ""


func test_ranges_per_preset_and_twins() -> String:
	var r := BuildingDetail.RANGES
	if r["low"] != 0.0:
		return "the Low preset must draw no clutter"
	if not (r["medium"] > 0.0 and r["medium"] <= r["high"] and r["high"] <= r["ultra"] and r["ultra"] <= r["max"]):
		return "clutter ranges should grow with the preset: %s" % [r]
	var py := FileAccess.get_file_as_string(ProjectSettings.globalize_path("res://").path_join("../tools/building/clutter.py"))
	if not py.contains("CELL = %.1f" % BuildingDetail.CELL):
		return "CELL differs from tools/building/clutter.py"
	return ""


func test_streams_only_near_and_off_on_low() -> String:
	var dir := OS.get_user_data_dir().path_join("bdt_test_%d" % OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(dir)
	var s := TerrainTileCache.TILE_SIZE_DEFAULT
	for k in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(3, 0)]:
		var fa := FileAccess.open(dir.path_join("%d_%d.det" % [k.x, k.y]), FileAccess.WRITE)
		fa.store_buffer(_bdt([[0, 0]]))
		fa.close()
	var d := BuildingDetail.new()
	d._dir = dir
	d.range_m = 1500.0
	d.update_wanted(Vector3(s - 100.0, 100.0, 0.0))  # 100 m from tile (1, 0)
	var err := ""
	if not (d._tiles.has(Vector2i(0, 0)) and d._tiles.has(Vector2i(1, 0))) or d._tiles.has(Vector2i(3, 0)):
		err = "expected the two near tiles only, got %s" % [d._tiles.keys()]
	d._exit_tree()  # waits for the loads
	var off := BuildingDetail.new()
	off._dir = dir
	off.range_m = 0.0
	off.update_wanted(Vector3(100.0, 100.0, 0.0))
	if err == "" and not off._tiles.is_empty():
		err = "range 0 (Low) must load nothing"
	for k in ["0_0", "1_0", "3_0"]:
		DirAccess.remove_absolute(dir.path_join(k + ".det"))
	DirAccess.remove_absolute(dir)
	d.free()
	off.free()
	return err


func test_buildings_hand_range_to_detail() -> String:
	var b := Buildings.new()
	b.set_detail_range(0.0)
	add_child(b)
	var err := ""
	if b.detail == null or b.detail.range_m != 0.0 or b.detail.get_parent() != b:
		err = "Buildings should make its Detail child with the preset's range"
	b.set_detail_range(2500.0)
	if err == "" and b.detail.range_m != 2500.0:
		err = "set_detail_range did not reach the detail streamer"
	b.queue_free()
	return err


## The regional house shapes (world/building_shapes.gd, tools/building/shapes.py) follow the clutter in the same file.
func _shp(look: int, shape: int, n: int) -> PackedByteArray:
	var b := "SHP1".to_ascii_buffer()
	b.append_array(PackedByteArray([look, 0, 1, 0, 2, 5, shape, 0, n, 0, 0, 0]))
	var rows := PackedFloat32Array()
	for i in n:
		rows.append_array([9.0, 0, 0, 10.0 * i, 0, 2.5, 0, 100.0, 0, 0, 2.4, -4.0, 84.0, 225.0, 2.0, 100.0])
	b.append_array(rows.to_byte_array())
	return b


func test_house_shapes_follow_the_clutter() -> String:
	var raw := _bdt([[0, 0]]).decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP)
	raw.append_array(_shp(4, BuildingShapes.VERANDAH, 3))
	var d := BuildingDetail.read(raw.compress(FileAccess.COMPRESSION_GZIP))
	if d["cells"].size() != 1 or d["shapes"][0] != 4 or d["shapes"][1].size() != 1:
		return "expected one clutter cell and one group of look 4, got %s" % [d["shapes"]]
	if BuildingDetail.read(_bdt([[0, 0]]))["shapes"][1].size() != 0:
		return "a tile without shapes should have none"
	var det := BuildingDetail.new()
	add_child(det)
	det._tiles[Vector2i(0, 0)] = null
	det._add(Vector2i(0, 0), d["cells"], d["shapes"])
	var found: MultiMeshInstance3D = null
	for n in det._tiles[Vector2i(0, 0)].get_children():
		if n is MultiMeshInstance3D:
			found = n
	var err := ""
	if found == null or found.multimesh.instance_count != 3 or not found.multimesh.use_custom_data:
		err = "three verandahs should be one MultiMesh with custom data"
	elif found.visibility_range_end != det.range_m or found.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
		err = "shapes must keep to the near-detail range and cast no shadow"
	elif found.position != Vector3(2.5 * BuildingDetail.CELL, 0.0, -5.5 * BuildingDetail.CELL):
		err = "shapes are not at their cell: %s" % found.position
	elif (found.material_override as ShaderMaterial).get_shader_parameter("look_pal") != BuildingLooks.palette(BuildingLooks.all()[4]):
		err = "shapes do not take their tile's look"
	det.free()
	return err


## A shape repeats its house's seed, so both shaders must take it from the shared include.
func test_shapes_take_their_colours_from_the_house_shader() -> String:
	var a := FileAccess.get_file_as_string("res://world/building.gdshader")
	var b := FileAccess.get_file_as_string("res://world/building_shapes.gdshader")
	for inc in ["building_common", "building_palette", "building_roof"]:
		for s in [a, b]:
			if not s.contains("#include \"res://world/%s.gdshaderinc\"" % inc):
				return "a building shader lacks %s" % inc
	if not b.contains("building_id(floor(s / 4.0), wall_height(raw))"):
		return "shapes must use the house's own seed"
	if (a + b).contains("dFdxFine"):
		return "dFdxFine is missing on the Compatibility renderer"
	for shape in [BuildingShapes.VERANDAH, BuildingShapes.UPPER_ROOM]:
		var box := BuildingShapes.mesh(shape).get_aabb()
		if BuildingShapes.mesh(shape).surface_get_array_len(0) > 260 or box.size.x > 1.1 or box.end.y > 1.01:
			return "unit shape %d is too heavy or not a unit shape: %s" % [shape, box]
	return ""
