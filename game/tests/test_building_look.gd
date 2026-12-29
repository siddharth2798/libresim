extends Node
## Buildings plan B4 (neighbourhood look) and the regional looks: BLD4 tiles load, the class decodes from the wall-height
## field, the regional look from the tile's trailer (or the old colour set), each look is its own shared material, and
## building.gdshader reads the same layout as tools/building/geom.py (64 cm steps, class and region
## bits, roof type 3 = tagged roof:colour, floodlit domes and spires of worship at night).


func _write_bld4(path: String, trailer := PackedByteArray()) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer(_bld4(trailer).compress(FileAccess.COMPRESSION_GZIP))


func _bld4(trailer := PackedByteArray()) -> PackedByteArray:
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
	b.append_array(trailer)
	return b


## A very dense tile comes in cells (BLD5, tools/building/tile_file.py): each is a mesh with a draw distance that follows the
## preset's, all of them move with the floating origin and go with the tile; an ordinary tile stays one mesh without a limit.
func test_a_dense_tile_is_drawn_cell_by_cell() -> String:
	var dir := OS.get_user_data_dir().path_join("bld5_test_%d" % OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(dir)
	var trailer := "LOOK".to_ascii_buffer()
	trailer.append(BuildingLooks.index_of("ladakh"))
	var cell := _bld4(trailer)
	var b := "BLD5".to_ascii_buffer()
	b.append_array(PackedInt32Array([3]).to_byte_array())
	for _i in 3:
		b.append_array(PackedInt32Array([cell.size()]).to_byte_array())
		b.append_array(cell)
	var f := FileAccess.open(dir.path_join("7_7.bin"), FileAccess.WRITE)
	f.store_buffer(b.compress(FileAccess.COMPRESSION_GZIP))
	f.close()
	_write_bld4(dir.path_join("8_7.bin"), trailer)
	var bl := Buildings.new()
	bl._dir = dir
	bl.radius = 4000.0
	for k in [Vector2i(7, 7), Vector2i(8, 7)]:
		bl._tiles[k] = null
		bl._load(k)
	for d in bl._done:
		bl._add(d[0], [d[1]] + d[3], d[2])
	var err := ""
	var dense: Array = bl._tiles[Vector2i(7, 7)] if bl._tiles[Vector2i(7, 7)] != null else []
	var plain: Array = bl._tiles[Vector2i(8, 7)] if bl._tiles[Vector2i(8, 7)] != null else []
	if dense.size() != 3 or plain.size() != 1:
		err = "expected 3 cells and 1 mesh, got %d and %d" % [dense.size(), plain.size()]
	elif plain[0].visibility_range_end != 0.0:
		err = "an ordinary tile got a draw distance of its own"
	else:
		bl.radius = 6000.0
		for mi: MeshInstance3D in dense:
			if mi.visibility_range_end < 6000.0 + 1357.0 or mi.visibility_range_end > 7500.0:
				err = "a cell's draw distance is %.0f m at a radius of 6,000 m" % mi.visibility_range_end
			elif mi.position != dense[0].position or mi.material_override != plain[0].material_override:
				err = "the cells of a tile share its place and its look"
	for name in ["7_7.bin", "8_7.bin"]:
		DirAccess.remove_absolute(dir.path_join(name))
	DirAccess.remove_absolute(dir)
	bl.free()
	return err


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
	if Buildings.CLASSES[9] != "worship":
		return "classes moved"
	return ""


func test_tile_look_from_trailer_or_old_colour_set() -> String:
	var dir := OS.get_user_data_dir().path_join("look_test_%d" % OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(dir)
	var leh := BuildingLooks.index_of("ladakh")
	var trailer := "LOOK".to_ascii_buffer()
	trailer.append(leh)
	_write_bld4(dir.path_join("7_7.bin"), trailer)
	_write_bld4(dir.path_join("8_7.bin"))  # a tile built before the looks, colour set 2
	var bl := Buildings.new()
	bl._dir = dir
	bl._load(Vector2i(7, 7))
	bl._load(Vector2i(8, 7))
	var looks: Array = bl._done.map(func(d): return d[2])
	for f in ["7_7.bin", "8_7.bin"]:
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)
	bl.free()
	if looks != [leh, BuildingLooks.index_of("kerala")]:
		return "expected the Ladakh trailer and the old Kerala colours, got %s" % [looks]
	return ""


func test_each_look_is_one_shared_material_with_its_own_colours() -> String:
	var bl := Buildings.new()
	var seen := {}
	var err := ""
	for i in BuildingLooks.all().size():
		var m := bl.material(i)
		var pal: PackedVector4Array = m.get_shader_parameter("look_pal")
		if m != bl.material(i):
			err = "a look's material is made twice"
		elif pal.size() != BuildingLooks.ROWS.size() * BuildingLooks.PER_ROW:
			err = "look_pal has %d colours" % pal.size()
		for row in BuildingLooks.ROWS.size():
			var last := 0.0
			for c in BuildingLooks.PER_ROW:
				var share := pal[row * BuildingLooks.PER_ROW + c].w
				if share < last or (c == BuildingLooks.PER_ROW - 1 and share != 1.0):
					err = "look %d row %d: shares must rise to 1" % [i, row]
				last = share
		seen[str(pal)] = true
	if err == "" and seen.size() != BuildingLooks.all().size():
		err = "two regions share all their colours"
	if err == "" and (bl.material(BuildingLooks.index_of("ladakh")).get_shader_parameter("look_cap") as Vector4).w != 1.0:
		err = "Ladakh lost its dark parapet line"
	bl.free()
	return err


func test_shader_reads_the_bld4_layout() -> String:
	var main := FileAccess.get_file_as_string("res://world/building.gdshader")
	var pal := FileAccess.get_file_as_string("res://world/building_palette.gdshaderinc")
	if main == "" or pal == "":
		return "cannot read building.gdshader or building_palette.gdshaderinc"
	for s in ["#include \"res://world/building_palette.gdshaderinc\"", "float cls = mod(raw, 16.0);",
			"float H = wall_height(raw);", "float id = building_id(pid, H);",
			"rtype > 2.5 ? term_lin(roof) : flat_roof_colour(cls,", "wall_colour(cls, rel, id)",
			"emit = sacred ? flood : emit;", "WIN_EMIT * 0.45 * night",
			# B4b / B3 left-over: pid layout (building_class.pid_of), tagged walls, crowding, stilts
			"float rel = floor(mod(pid, 16.0) / 2.0);", "float crowd = floor(pid / 16.0) / 3.0;",
			"vec3 pal = rtype > 2.5 ? term_lin(v_c0.rgb) :", "col *= 1.0 - 0.45 * ao;",
			"bool stilts = cls == CLS_APARTMENT && look_stilts > 0.5", "bool shop = !stilts &&",
			"if (!plain_top && !open_storey)"]:
		if not main.contains(s):
			return "building.gdshader lacks: %s" % s
	if main.count("rtype > 1.5 && rtype < 2.5") != 2:
		return "roof type 3 must not be drawn as a terminal (roof and wall checks)"
	if main.contains("vec3 look_colour(") or not pal.contains("vec3 look_colour("):
		return "the palettes belong in building_palette.gdshaderinc"
	if not pal.contains("(raw - mod(raw, 64.0)) * 0.01 + 0.32"):
		return "the wall height is no longer read in 64 cm steps"
	for s in ["industrial_palette", "worship_palette"]:
		if not pal.contains("vec3 %s(" % s):
			return "building_palette.gdshaderinc lacks %s" % s
	if Buildings.CLASSES.find("worship") != 9 or not pal.contains("CLS_WORSHIP = 9.0"):
		return "palette class constants differ from Buildings.CLASSES"
	return ""
