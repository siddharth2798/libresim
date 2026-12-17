extends RefCounted
## One ground: the drawn terrain, the flight model (TerrainTileCache.height_at), trees and grass stand on the same surface.
## The terrain shader used to add up to 2 m of relief that nothing else saw (a C208 landing in a field sank into it before
## touching the flight model's ground). The relief is now in the height tiles (tools/terrain_relief.py, step 17).


func test_terrain_shader_does_not_move_vertices_off_the_heights() -> String:
	var shader := FileAccess.get_file_as_string("res://world/terrain.gdshader")
	if shader.contains("terrain_bump") or FileAccess.file_exists("res://world/terrain_bump.gdshaderinc"):
		return "the terrain shader still has a visual-only bump"
	if not shader.contains("VERTEX = vec3(UV.x * tile_size, h - UV2.x * skirt_depth, -UV.y * tile_size);"):
		return "a vertex must sit on its height sample (h, minus the skirt only on skirt rows)"
	var adds := shader.split("VERTEX +=")
	if adds.size() != 2 or not adds[1].begins_with(" curve_local(MODEL_MATRIX, curve_drop(wr))"):
		return "the only vertex offset allowed is the earth-curvature drop, which keeps the ground flat near the aircraft"
	if ProjectSettings.has_setting("shader_globals/terrain_bump_amp"):
		return "the terrain_bump_amp shader global is left over"
	return ""


func test_height_grid_follows_the_mesh_triangles() -> String:
	# one cell, corners (0,0)=0 (1,0)=10 (0,1)=20 (1,1)=50: the (1,0)-(0,1) diagonal splits it (TerrainMesh)
	var b := PackedByteArray()
	b.resize(8)
	b.encode_u16(0, 0)
	b.encode_u16(2, 10)
	b.encode_u16(4, 20)
	b.encode_u16(6, 50)
	var cases := [[0.0, 0.0, 0.0], [1.0, 0.0, 10.0], [0.0, 1.0, 20.0], [1.0, 1.0, 50.0],
		[0.5, 0.5, 15.0],  # on the diagonal: the mean of (1,0) and (0,1), not the bilinear 20
		[0.25, 0.25, 7.5], [0.75, 0.75, 32.5]]
	for c in cases:
		var got := HeightGrid.sample(b, 1, c[0], c[1])
		if absf(got - c[2]) > 1e-4:
			return "at (%s, %s): %s, want %s" % [c[0], c[1], got, c[2]]
	return ""


func test_trees_stand_on_the_flight_model_ground() -> String:
	var cache := TerrainTileCache.new()
	var ts := TreeSampler.new(cache)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var worst := 0.0
	for i in 400:  # around Pune and the Sahyadri, where the ground is not planar
		var e := rng.randf_range(20000.0, 60000.0)
		var n := rng.randf_range(-25000.0, 15000.0)
		worst = maxf(worst, absf(ts.height_at(e, n) - cache.height_at(e, n)))
	return "" if worst < 1e-3 else "a tree stands %.2f m off the ground the aircraft and terrain use" % worst


func test_height_uses_the_drawn_tile_where_level_0_is_missing() -> String:
	var cache := TerrainTileCache.new()
	var tm := cache.tmeta
	if tm.levels.size() < 2:
		return "no level 1 in the terrain meta"
	var checked := 0
	var land := 0
	for k in tm.levels[1].tiles:
		var p: PackedStringArray = (k as String).split("_")
		var s := Vector3i(1, int(p[0]), int(p[1]))
		if tm.min_max(1, s.y, s.z).y < 50.0:
			continue  # land only: over the sea the old 0 m answer was nearly right
		var b := FileAccess.get_file_as_bytes(Paths.data("terrain/h/1/%s.r16" % k))
		var size := tm.level_size(1)
		for c: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
			var tx := s.y * 2 + c.x
			var ty := s.z * 2 + c.y
			if tm.has_tile(0, tx, ty) or b.is_empty():
				continue
			var e := (tx + 0.37) * tm.tile_size_m
			var n := (ty + 0.61) * tm.tile_size_m
			var res := size / cache.tile_n
			var want := HeightGrid.sample(b, cache.tile_n, (e - s.y * size) / res, (n - s.z * size) / res) * cache.h_scale + cache.h_offset
			var got := cache.height_at(e, n)
			if absf(got - want) > 1e-3:
				return "level-0 hole %d_%d: height %.2f m, the drawn level-1 tile says %.2f m" % [tx, ty, got, want]
			checked += 1
			if want > 5.0:
				land += 1
		if checked >= 40:
			break
	# the data has level-0 holes over land (in the Sahyadri south of Pune, 600-1300 m): 0 m there dropped an aircraft
	# hundreds of metres under the drawn hills
	return "" if checked == 0 or land > 0 else "%d level-0 holes checked, none above 5 m" % checked
