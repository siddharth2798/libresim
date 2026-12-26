extends RefCounted
## No tree in a runway strip, its end safety areas or through its approach and transitional surfaces (world/tree_clear.gd, used by
## TreeSampler, TreeLod and the collision discs). Before, only the paved runway and 7.5 m of shoulder were kept clear:
## at Mumbai a tree stood beside the runway edge, in a landing aircraft's wing path.


func teardown() -> void:
	TreeClear.clear()  # drop test runways (reloaded from the data on next use)


## The rule on a made-up 3 km runway from (0, 0) east to (3000, 0), 45 m wide, both ends at 10 m.
func test_strip_safety_areas_and_approach_are_clear() -> String:
	TreeClear.clear()
	TreeClear.add(Vector2(0, 0), Vector2(3000, 0), 22.5 + TreeClear.SHOULDER_M)
	TreeClear.add_runway(Vector2(0, 0), Vector2(3000, 0), 45.0, 10.0, 10.0)
	TreeClear._loaded = true  # the test runway only
	var cases := [  # [east, north, canopy top m AMSL, blocked?, what]
		[1500.0, 25.0, 20.0, true, "on the shoulder"],
		[1500.0, 100.0, 20.0, true, "in the strip, 100 m from the centre line"],
		[1500.0, -139.0, 20.0, true, "at the strip's edge"],
		[1500.0, 160.0, 12.0, false, "outside the strip, under the transitional surface (12.9 m there)"],
		[1500.0, 160.0, 20.0, true, "through the transitional surface 20 m outside the strip (1:7, 12.9 m there)"],
		[1500.0, -300.0, 30.0, false, "under the transitional surface 300 m out (32.9 m)"],
		[3560.0, 300.0, 32.0, true, "through the transitional surface beside the approach surface (30.7 m)"],
		[3050.0, 120.0, 20.0, true, "in the strip past the runway end"],
		[3250.0, 30.0, 12.0, true, "in the end safety area"],
		[-250.0, -30.0, 12.0, true, "in the other end's safety area"],
		[3560.0, 0.0, 25.0, true, "through the approach surface, 500 m out (surface 20 m)"],
		[3560.0, 0.0, 18.0, false, "under the approach surface, 500 m out"],
		[3560.0, 260.0, 25.0, false, "beside the approach surface (half-width 225 m there)"],
		[-560.0, 200.0, 25.0, true, "the other end's approach surface, 500 m out"],
		[4500.0, 0.0, 30.0, false, "1.4 km out: the surface is above 30 m"],
		[3560.0, 0.0, -INF, false, "approach surface, height unknown (ground check only)"],
	]
	var bad := []
	for c in cases:
		var got := TreeClear.tree_blocked(c[0], c[1], c[2])
		if got != c[3]:
			bad.append("%s (%.0f, %.0f): blocked %s, want %s" % [c[4], c[0], c[1], got, c[3]])
	if not TreeClear.blocked(1500.0, 25.0) or TreeClear.blocked(1500.0, 100.0):
		bad.append("blocked() is the paved ribbon only (ground cover keeps the strip's grass)")
	var short := TreeClear.surfaces(700.0, 18.0)
	if short.strip != 30.0 or short.slope != 0.04 or TreeClear.surfaces(2000.0, 45.0).strip != 140.0:
		bad.append("strip sizes by runway length: %s" % short)
	return "" if bad.is_empty() else "\n".join(bad)


## Trees the AIP itself lists (airport_trees.json) may stand through the general surfaces, no taller than published and
## never in the published strip. Agatti's palms begin 200 m past the runway's end; the general rule cut them all.
func test_surveyed_trees_may_stand() -> String:
	TreeClear.clear()
	var pub := {"strip": [35.0, 150.0], "trees": [[1450.0, 20.0, 15.0], [600.0, 60.0, 9.0]]}
	TreeClear.add_runway(Vector2(0, 0), Vector2(1204, 0), 30.0, 1.0, 1.0, pub)
	TreeClear._loaded = true  # the test runway only
	var cases := [  # [east, north, canopy top m AMSL, blocked?, what]
		[1450.0, 20.0, 14.0, false, "at a surveyed tree"],
		[1450.0, 20.0, 16.0, true, "taller than the surveyed tree"],
		[1600.0, -40.0, 15.0, false, "behind the surveyed tree"],
		[1380.0, 90.0, 15.0, true, "nearer the runway than the surveyed tree, and not beside it"],
		[-250.0, 20.0, 15.0, true, "off the other end, where none was surveyed"],
		[620.0, 60.0, 8.0, false, "beside the runway at a surveyed tree"],
		[620.0, 30.0, 8.0, true, "in the published strip, near a surveyed tree"],
		[1340.0, 0.0, 5.0, true, "in the published strip past the end"],
	]
	var bad := []
	for c in cases:
		if TreeClear.tree_blocked(c[0], c[1], c[2]) != c[3]:
			bad.append("%s (%.0f, %.0f, %.0f m): want blocked %s" % [c[4], c[0], c[1], c[2], c[3]])
	return "" if bad.is_empty() else "\n".join(bad)


## With the generated data: no tree the land-class mask puts near Mumbai's (VABB) runways survives inside their strips,
## end safety areas or approach surfaces (the places the trees really come from).
func test_no_tree_beside_the_mumbai_runways() -> String:
	var rw = Paths.load_json("runways.json")
	if rw == null:
		return ""  # no generated data
	TreeClear.clear()
	TreeClear.ensure_loaded()
	var cache := TerrainTileCache.new()
	var smp := TreeSampler.new(cache)
	var tm := cache.tmeta
	var seen := 0
	var bad := []
	for r in (rw if rw is Array else rw.get("runways", [])):
		if r.airport != "VABB":
			continue
		var a := Vector2(r.ends[0].x, r.ends[0].y)
		var b := Vector2(r.ends[1].x, r.ends[1].y)
		var dir := (b - a).normalized()
		var side := Vector2(dir.y, -dir.x)
		var sz := TreeClear.surfaces(a.distance_to(b), float(r.width))
		for t in range(-400, int(a.distance_to(b)) + 401, 12):
			for o in range(-150, 151, 12):
				var p := a + dir * t + side * o
				var ci := floori(p.x / Trees.PX)
				var cj := floori(p.y / Trees.PX)
				var src := tm.tex_source(0, floori(p.x / tm.tile_size_m), floori(p.y / tm.tile_size_m), TerrainMeta.HAS_LC)
				if src == TerrainMeta.NONE:
					continue
				var lc := smp._mask_bytes(smp._lc, "lc", src)
				if lc.is_empty():
					continue
				var ss := tm.level_size(src.x)
				var c := Vector2((ci + 0.5) * Trees.PX, (cj + 0.5) * Trees.PX)
				var px := clampi(int((c.x - src.y * ss) / ss * TerrainTileCache.IMG_N), 0, TerrainTileCache.IMG_N - 1)
				var py := clampi(int((1.0 - (c.y - src.z * ss) / ss) * TerrainTileCache.IMG_N), 0, TerrainTileCache.IMG_N - 1)
				var tr := TreeSampler.cell_tree(ci, cj, lc[py * TerrainTileCache.IMG_N + px], Trees.PX, 1.4)
				if tr.is_empty():
					continue
				var q := Vector2(tr[0], tr[1]) - a
				var along := q.dot(dir)
				var across := absf(q.dot(side))
				var in_strip := along > -float(sz.ext) and along < a.distance_to(b) + float(sz.ext) and across < float(sz.strip)
				if not in_strip:
					continue
				seen += 1
				if not TreeClear.tree_blocked(tr[0], tr[1], smp.height_at(tr[0], tr[1]) + 6.0):
					bad.append("VABB %s/%s: a tree in the strip %.0f m from the centre line at (%.0f, %.0f)" % [r.ends[0].ident, r.ends[1].ident, across, tr[0], tr[1]])
	if not bad.is_empty():
		return "%d of %d trees the mask puts in the strips stand:\n%s" % [bad.size(), seen, "\n".join(bad.slice(0, 8))]
	return ""
