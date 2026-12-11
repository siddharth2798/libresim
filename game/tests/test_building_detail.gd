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
