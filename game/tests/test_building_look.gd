extends Node
## Buildings plan B4 (neighbourhood look): BLD4 tiles load, the class and look region decode from the wall-height
## field, and building.gdshader reads the same layout as tools/building/geom.py (64 cm steps, class and region
## bits, roof type 3 = tagged roof:colour, floodlit domes and spires of worship at night).


func _write_bld4(path: String) -> void:
	var b := "BLD4".to_ascii_buffer()
	var head := PackedByteArray()
	head.resize(8)
	head.encode_u32(0, 3)
	head.encode_u32(4, 3)
	b.append_array(head)
	b.append_array(PackedVector3Array([Vector3(0, 0, 0), Vector3(5, 0, 0), Vector3(0, 0, -5)]).to_byte_array())
	b.append_array(PackedByteArray([200, 180, 160, 12, 200, 180, 160, 12, 200, 180, 160, 15]))
	# wall height 1216 cm | region 2 << 4 | class 9 (worship): low byte 0xE9 = 233, high byte 4
	b.append_array(PackedByteArray([233, 4, 0, 0, 233, 4, 0, 255, 233, 4, 200, 255]))
	b.append_array(PackedInt32Array([0, 1, 2]).to_byte_array())
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer(b.compress(FileAccess.COMPRESSION_GZIP))


func test_bld4_tiles_load_and_decode_class_and_region() -> String:
	var dir := OS.get_user_data_dir().path_join("bld4_test_%d" % OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(dir)
	_write_bld4(dir.path_join("7_7.bin"))
	var bl := Buildings.new()
	bl._dir = dir
	bl._load(Vector2i(7, 7))
	var err := ""
	if bl._done.size() != 1:
		err = "the BLD4 tile did not load"
	elif not ((bl._done[0][1] as ArrayMesh).surface_get_format(0) & Mesh.ARRAY_FORMAT_CUSTOM1):
		err = "BLD4 tile lacks CUSTOM1"
	DirAccess.remove_absolute(dir.path_join("7_7.bin"))
	DirAccess.remove_absolute(dir)
	bl.free()
	if err != "":
		return err
	if Buildings.class_of(233, "BLD4") != 9 or Buildings.region_of(233, "BLD4") != 2:
		return "class_of / region_of do not decode a BLD4 wall height"
	if Buildings.region_of(233, "BLD3") != 0:
		return "region_of reads bits that BLD3 uses for the height"
	if Buildings.LOOK_REGIONS[2] != "kerala" or Buildings.CLASSES[9] != "worship":
		return "look regions or classes moved"
	return ""


func test_shader_reads_the_bld4_layout() -> String:
	var main := FileAccess.get_file_as_string("res://world/building.gdshader")
	var pal := FileAccess.get_file_as_string("res://world/building_palette.gdshaderinc")
	if main == "" or pal == "":
		return "cannot read building.gdshader or building_palette.gdshaderinc"
	for s in ["#include \"res://world/building_palette.gdshaderinc\"", "float cls = mod(raw, 16.0);",
			"float region = mod(floor(raw / 16.0), 4.0);", "(raw - mod(raw, 64.0)) * 0.01 + 0.32",
			"rtype > 2.5 ? term_lin(roof) : flat_roof_colour(cls,", "wall_colour(cls, region, rel, id)",
			"emit = sacred ? flood : emit;", "WIN_EMIT * 0.45 * night",
			# B4b / B3 left-over: pid layout (building_class.pid_of), tagged walls, crowding, stilts
			"float rel = floor(mod(pid, 16.0) / 2.0);", "float crowd = floor(pid / 16.0) / 3.0;",
			"vec3 pal = rtype > 2.5 ? term_lin(v_c0.rgb) :", "col *= 1.0 - 0.45 * ao;",
			"bool stilts = cls == CLS_APARTMENT && region < 0.5", "bool shop = !stilts &&",
			"if (!plain_top && !open_storey)"]:
		if not main.contains(s):
			return "building.gdshader lacks: %s" % s
	if main.count("rtype > 1.5 && rtype < 2.5") != 2:
		return "roof type 3 must not be drawn as a terminal (roof and wall checks)"
	if main.contains("vec3 wall_palette(") or not pal.contains("vec3 wall_palette("):
		return "the palettes belong in building_palette.gdshaderinc"
	for s in ["informal_palette", "industrial_palette", "konkan_palette", "kerala_palette", "worship_palette"]:
		if not pal.contains("vec3 %s(" % s):
			return "building_palette.gdshaderinc lacks %s" % s
	if Buildings.CLASSES.find("worship") != 9 or not pal.contains("CLS_WORSHIP = 9.0"):
		return "palette class constants differ from Buildings.CLASSES"
	return ""
