extends Node
## Tree species / LOD0 meshes / impostor atlas, and the BLD2 building tiles and their night uniform.


func _species_counts(n: float, g: float, e := 0.0) -> Array:
	var counts := []
	counts.resize(TreeSpecies.COUNT)
	counts.fill(0)
	for j in 40:
		for i in 40:
			counts[TreeSpecies.of(int(e / 10.0) + i, j, n, g)] += 1
	return counts


func test_palms_follow_region_and_elevation() -> String:
	var kerala := _species_counts(-900000.0, 10.0, 290000.0)  # the coast near Kochi; due south of Mumbai is Lakshadweep
	var konkan := _species_counts(-200000.0, 15.0)
	var deccan := _species_counts(0.0, 600.0)
	if kerala[TreeSpecies.PALM] < 0.3 * 1600:
		return "Kerala lowland should be a third palms or more: %s" % [kerala]
	if konkan[TreeSpecies.PALM] < 0.2 * 1600:
		return "Konkan coast should have many palms: %s" % [konkan]
	if deccan[TreeSpecies.PALM] > 0.02 * 1600:
		return "the Deccan plateau should have almost no palms: %s" % [deccan]
	if deccan[TreeSpecies.ACACIA] < 0.1 * 1600:
		return "the dry plateau should have umbrella acacias: %s" % [deccan]
	return "" if kerala[TreeSpecies.BROADLEAF] > 0 else "broadleaf trees should remain everywhere"


func test_shape_is_deterministic_and_sized_per_species() -> String:
	for j in 20:
		for i in 20:
			var a := TreeSpecies.shape(i, j, -300000.0, 20.0)
			var b := TreeSpecies.shape(i, j, -300000.0, 20.0)
			if a != b:
				return "shape not deterministic at %d,%d" % [i, j]
			var sp := int(a[0])
			if sp < 0 or sp >= TreeSpecies.COUNT or int(a[1]) < 0 or int(a[1]) >= TreeSpecies.VARIANTS:
				return "bad species / variant %s" % [a]
			if a[2] > TreeSpecies.MAX_HEIGHT or a[2] < 4.0 or a[3] < 1.0:
				return "tree size out of range %s" % [a]
			var aspect: float = a[3] / a[2]
			var want: float = TreeSpecies.ASPECT[sp]
			if aspect < want * 0.5 or aspect > want * 1.7:
				return "species %d aspect %.2f far from the atlas sprite's %.2f" % [sp, aspect, want]
	return ""


func test_palm_collision_disc_is_narrower_than_the_crown() -> String:
	var r := TreeSpecies.hit_radius(TreeSpecies.PALM, 9.0)
	var b := TreeSpecies.hit_radius(TreeSpecies.BROADLEAF, 9.0)
	return "" if r < b and r > 0.5 else "palm disc %.1f vs broadleaf %.1f" % [r, b]


func test_near_meshes_fit_their_budgets_and_unit_size() -> String:
	for sp in TreeSpecies.COUNT:
		var t0 := TreeMeshes.triangle_count(TreeMeshes.build(sp, 0))
		var t1 := TreeMeshes.triangle_count(TreeMeshes.build(sp, 1))
		if t0 > TreeMeshes.MAX_TRIS[0] or t1 > TreeMeshes.MAX_TRIS[1] or t1 >= t0 or t1 < 60:
			return "species %d: LOD0 %d / LOD1 %d triangles (budgets %s)" % [sp, t0, t1, TreeMeshes.MAX_TRIS]
		var box := TreeMeshes.build(sp, 0).get_aabb()
		if box.position.y < -0.05 or box.end.y > 1.2 or box.size.x > 1.9 or box.size.x < 0.3:
			return "species %d bounds %s are not unit tree sized" % [sp, box]
	return ""


func test_atlas_bakes_in_headless_with_a_placeholder() -> String:
	var atlas := TreeAtlas.new()
	var got := []
	atlas.baked.connect(func(a, n): got.append([a, n]))
	add_child(atlas)
	atlas.bake(64)
	var ok := got.size() == 1 and got[0][0] != null and got[0][1] != null and atlas.ready_ok and not atlas.busy
	ok = ok and atlas.sphere.size() == TreeSpecies.COUNT and atlas.frame_px == 64
	atlas.queue_free()
	return "" if ok else "the atlas should report baked at once without a renderer, with a sphere per species"


func test_tree_shaders_expose_the_lod_handover() -> String:
	for p in ["res://world/tree.gdshader", "res://world/tree_mesh.gdshader"]:
		var names := []
		for u in (load(p) as Shader).get_shader_uniform_list():
			names.append(u.name)
		if not names.has("lod_r") or not names.has("lod_band"):
			return "%s lacks lod_r / lod_band: %s" % [p, names]
	return ""


func test_tree_sway_is_zero_at_the_trunk_base() -> String:
	if TreeLook.sway_amplitude(0.0) != 0.0:
		return "the trunk base should not sway"
	if TreeLook.sway_m(0.0, 1.7, 0.4) != 0.0:
		return "sway offset at the base is %.4f" % TreeLook.sway_m(0.0, 1.7, 0.4)
	var crown: float = TreeLook.sway_amplitude(1.0)
	if crown < 0.02 or crown > 0.08:
		return "crown sway %.3f m is not a few centimetres" % crown
	if absf(TreeLook.sway_amplitude(0.5) - crown * 0.5) > 1e-6:
		return "sway should grow from the base to the crown"
	if TreeLook.SWAY_PERIOD_S < 2.0 or TreeLook.SWAY_PERIOD_S > 8.0:
		return "the sway period should be a few seconds"
	var peak: float = TreeLook.sway_m(1.0, TreeLook.SWAY_PERIOD_S * 0.25, 0.0)
	if absf(peak - crown) > 1e-5:
		return "a quarter period should reach the crown amplitude, got %.4f" % peak
	return ""


func test_tree_colour_hash_is_stable() -> String:
	if TreeLook.colour_hash(17) != TreeLook.colour_hash(17):
		return "colour hash changed between calls"
	if TreeLook.colour_hash(17) == TreeLook.colour_hash(18):
		return "adjacent instances share a colour hash"
	var a: float = TreeLook.colour_unit(4, 11, 0)
	var again: float = TreeLook.colour_unit(4, 11, 0)
	if a != again:
		return "colour unit flickered"
	if a < 0.0 or a >= 1.0:
		return "colour unit %.4f is outside 0..1" % a
	var same_hue: bool = TreeLook.colour_unit(4, 11, 0) == TreeLook.colour_unit(5, 11, 0)
	var same_value: bool = TreeLook.colour_unit(4, 11, 1) == TreeLook.colour_unit(5, 11, 1)
	if same_hue and same_value:
		return "neighbouring trees got the same tint"
	return ""


func test_atlas_layout_and_pixels() -> String:
	if TreeAtlas.atlas_size(128) != Vector2i(TreeSpecies.COUNT * TreeOcta.N * 128, TreeOcta.N * 128):
		return "atlas size %s" % [TreeAtlas.atlas_size(128)]
	if TreeAtlas.pixel_count(64) * 4 != TreeAtlas.pixel_count(128):
		return "halving the frame should quarter the pixels"
	return ""


func _write_tile(path: String, bld2: bool, magic := "") -> void:
	var b := PackedByteArray()
	if magic == "":
		magic = "BLD2" if bld2 else "BLD1"
	b.append_array(magic.to_ascii_buffer())
	var head := PackedByteArray()
	head.resize(8)
	head.encode_u32(0, 3)
	head.encode_u32(4, 3)
	b.append_array(head)
	b.append_array(PackedVector3Array([Vector3(0, 0, 0), Vector3(5, 0, 0), Vector3(0, 0, -5)]).to_byte_array())
	b.append_array(PackedByteArray([200, 180, 160, 12, 200, 180, 160, 12, 200, 180, 160, 12]))
	if bld2:
		b.append_array(PackedByteArray([44, 1, 0, 0, 44, 1, 0, 255, 44, 1, 200, 255]))
	b.append_array(PackedInt32Array([0, 1, 2]).to_byte_array())
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer(b.compress(FileAccess.COMPRESSION_GZIP))


func test_buildings_load_bld2_and_the_old_bld1_layout() -> String:
	var dir := OS.get_user_data_dir().path_join("bld_test")
	DirAccess.make_dir_recursive_absolute(dir)
	_write_tile(dir.path_join("7_7.bin"), true)
	_write_tile(dir.path_join("8_7.bin"), false)
	var bl := Buildings.new()
	bl._dir = dir
	bl._load(Vector2i(7, 7))
	bl._load(Vector2i(8, 7))
	var err := ""
	if bl._done.size() != 2:
		err = "expected 2 meshes, got %d" % bl._done.size()
	else:
		for item in bl._done:
			var fmt: int = (item[1] as ArrayMesh).surface_get_format(0)
			if not (fmt & Mesh.ARRAY_FORMAT_CUSTOM0) or not (fmt & Mesh.ARRAY_FORMAT_CUSTOM1):
				err = "tile %s lacks CUSTOM0 / CUSTOM1" % [item[0]]
	DirAccess.remove_absolute(dir.path_join("7_7.bin"))
	DirAccess.remove_absolute(dir.path_join("8_7.bin"))
	DirAccess.remove_absolute(dir)
	bl.free()
	return err


## Buildings plan B1: BLD3 tiles (class in the low 4 bits of the wall height) load like BLD2, unknown magics are
## refused, and the class list twins tools/ref/building_classes.json.
func test_buildings_load_bld3_with_classes() -> String:
	var dir := OS.get_user_data_dir().path_join("bld3_test_%d" % OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(dir)
	_write_tile(dir.path_join("7_7.bin"), true, "BLD3")
	_write_tile(dir.path_join("8_7.bin"), true, "BLD9")
	var bl := Buildings.new()
	bl._dir = dir
	bl._load(Vector2i(7, 7))
	bl._load(Vector2i(8, 7))
	var err := ""
	if bl._done.size() != 1 or bl._done[0][0] != Vector2i(7, 7):
		err = "expected only the BLD3 tile to load, got %d meshes" % bl._done.size()
	elif not ((bl._done[0][1] as ArrayMesh).surface_get_format(0) & Mesh.ARRAY_FORMAT_CUSTOM1):
		err = "BLD3 tile lacks CUSTOM1"
	for f in ["7_7.bin", "8_7.bin"]:
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)
	bl.free()
	if err != "":
		return err
	if Buildings.class_of(48 + 3, "BLD3") != 3 or Buildings.class_of(48 + 3, "BLD2") != 0:
		return "class_of decodes the low 4 bits of BLD3 only"
	var json_path := ProjectSettings.globalize_path("res://").path_join("../tools/ref/building_classes.json")
	var table = JSON.parse_string(FileAccess.get_file_as_string(json_path))
	if typeof(table) != TYPE_DICTIONARY:
		return "cannot read %s" % json_path
	if table["classes"] != Buildings.CLASSES:
		return "Buildings.CLASSES differs from building_classes.json"
	return "" if Buildings.CLASSES.size() <= 16 else "more classes than 4 bits"


## Compatibility renderer: Godot 4.7.2 passes one channel per 4 bytes of a custom attribute there (RGBA8 buildings
## drew red), so Buildings uploads the customs as RGBA floats with the same 0..1 values on that renderer only.
func test_compat_customs_are_floats_with_the_same_values() -> String:
	var f := Buildings.to_floats(PackedByteArray([200, 180, 160, 12, 0, 255, 1, 128]), 2)
	var want := [200, 180, 160, 12, 0, 255, 1, 128]
	if f.size() != 8:
		return "expected 8 floats, got %d" % f.size()
	for i in 8:
		if absf(f[i] - want[i] / 255.0) > 1e-6:
			return "channel %d: %.6f, want %.6f" % [i, f[i], want[i] / 255.0]
	var dir := OS.get_user_data_dir().path_join("bldf_test_%d" % OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(dir)
	_write_tile(dir.path_join("7_7.bin"), true, "BLD3")
	var bl := Buildings.new()
	bl._dir = dir
	bl.float_customs = true
	bl._load(Vector2i(7, 7))
	var err := ""
	if bl._done.size() != 1:
		err = "float tile did not load"
	else:
		var fmt: int = (bl._done[0][1] as ArrayMesh).surface_get_format(0)
		var c0 := (fmt >> Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) & Mesh.ARRAY_FORMAT_CUSTOM_MASK
		var c1 := (fmt >> Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT) & Mesh.ARRAY_FORMAT_CUSTOM_MASK
		if c0 != Mesh.ARRAY_CUSTOM_RGBA_FLOAT or c1 != Mesh.ARRAY_CUSTOM_RGBA_FLOAT:
			err = "customs are not RGBA floats (%d, %d)" % [c0, c1]
	DirAccess.remove_absolute(dir.path_join("7_7.bin"))
	DirAccess.remove_absolute(dir)
	bl.free()
	return err


## Buildings plan B2: the shader decodes the pitched-roof material with the same step as tools/building/roofs.py,
## handles all four kinds, and keeps no renderer-specific derivative (dFdxFine) that the Compatibility path lacks.
func test_roof_material_step_twins_the_pipeline() -> String:
	var inc := FileAccess.get_file_as_string("res://world/building_roof.gdshaderinc")
	var py := FileAccess.get_file_as_string(ProjectSettings.globalize_path("res://").path_join("../tools/building/roofs.py"))
	if inc == "" or py == "":
		return "cannot read building_roof.gdshaderinc or tools/building/roofs.py"
	if not inc.contains("ROOF_KIND_STEP = 40.0") or not py.contains("KIND_STEP = 40"):
		return "roof material step differs between shader and pipeline"
	for k in ["KIND_TILE, KIND_METAL, KIND_CEMENT, KIND_DOME = 0, 1, 2, 3"]:
		if not py.contains(k):
			return "roof kinds changed in building/roofs.py: update building_roof.gdshaderinc"
	for s in ["ROW_TILE", "ROW_SHEET", "industrial_sheet", "dome_palette", "roof_ribs"]:
		if not inc.contains(s):
			return "pitched_roof lacks %s" % s
	var main := FileAccess.get_file_as_string("res://world/building.gdshader")
	if not main.contains("pitched_roof(band, cls, id, roof, v_world, n_world)") or (main + inc).contains("dFdxFine"):
		return "building.gdshader does not use pitched_roof, or uses dFdxFine"
	if not main.contains("NORMAL = dot(NORMAL, VIEW) < 0.0 ? -NORMAL : NORMAL;"):
		return "the derivative normal is not faced to the viewer (walls go black on the Compatibility renderer)"
	return ""


## Buildings plan B3b: tagged structures carry band 246 (tools/building/structure_mesh.py); the shader draws their own
## colour with no windows, on roofs and walls.
func test_structure_band_twins_the_pipeline() -> String:
	var main := FileAccess.get_file_as_string("res://world/building.gdshader")
	var py := FileAccess.get_file_as_string(ProjectSettings.globalize_path("res://").path_join("../tools/building/structure_mesh.py"))
	if not py.contains("BAND_STRUCT = 246") or not main.contains("const float BAND_STRUCT = 246.0;"):
		return "structure band differs between building.gdshader and tools/building/structure_mesh.py"
	if main.count("abs(band - BAND_STRUCT) < 0.5") < 3:
		return "building.gdshader does not handle structure roofs, walls and contact shadow"
	return ""


func test_building_windows_light_up_only_at_night() -> String:
	var bl := Buildings.new()
	add_child(bl)
	Props.set_v("environment/sun_elev_deg", 40.0)
	bl._process(0.0)
	var mat := bl.material(0)
	var day: float = mat.get_shader_parameter("night")
	Props.set_v("environment/sun_elev_deg", -12.0)
	bl._process(0.0)
	var night: float = mat.get_shader_parameter("night")
	Props.set_v("environment/sun_elev_deg", 30.0)
	bl.queue_free()
	return "" if day == 0.0 and night == 1.0 else "night uniform: day %.2f night %.2f" % [day, night]
