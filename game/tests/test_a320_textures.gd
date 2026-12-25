extends Node
## The larger paint sheets and maps of the airliner ("Aircraft textures": common/paint_hd.gd, common/finish_maps.gd).


## ImageTexture keeps a 512 MB transfer buffer for a compressed 8K sheet; without a rendering device it is the fallback.
func test_big_paint_goes_through_the_small_upload_buffer() -> String:
	var img := Image.create_empty(16, 16, true, Image.FORMAT_BPTC_RGBA)
	var t := PaintTexture.make(img)
	if t == null or t.get_size() != Vector2(16, 16):
		return "no texture made"
	if RenderingServer.get_rendering_device() != null and not t is PaintTexture:
		return "made as %s" % t.get_class()
	return "" if (load("res://aircraft/common/paint_hd.gd") as GDScript).source_code.contains("return PaintTexture.make(await on_worker(") else "PaintHd.finish makes its texture another way"


## Auto follows the preset; a choice of the player counts on every preset.
func test_texture_setting_and_presets() -> String:
	var g := get_node("/root/Graphics")
	var was = UserOptions.get_v("aircraft_textures")
	var bad := ""
	for v: String in UserOptions.CHOICES.aircraft_textures:
		UserOptions._v["aircraft_textures"] = v
		for p in g.PRESETS:
			var want: int = (2 if p in ["ultra", "max"] else 0) if v == "Auto" else ["Standard", "High", "8K"].find(v)
			if PaintHd.asked(p, g) != want:
				bad = "%s on %s: level %d" % [v, p, PaintHd.asked(p, g)]
	if UserOptions.DEFAULTS.aircraft_textures != "Auto":
		bad = "the default is not Auto"
	if RenderingServer.get_rendering_device() == null and PaintHd.level() != 0:
		bad = "big sheets without a rendering device"
	UserOptions._v["aircraft_textures"] = was
	return bad


## LiveryPaint.compose leaves a sheet unpainted when a mask has another size: every sheet needs masks of its own size.
func test_masks_have_the_size_of_their_sheet_at_every_level() -> String:
	var def := AircraftDef.load_def("a320")
	var lv := Livery.of(def)
	for level in 3:
		var big := {}
		for h in PaintHd.offers(def, level):
			big[h.atlas] = h
		if big.size() != level:
			return "level %d has %d big sheets" % [level, big.size()]
		for id: String in lv.atlases:
			var normal := (load(def.dir + "/" + lv.atlases[id]) as Texture2D).get_size()
			var size := Vector2i(normal)
			if big.has(id):
				size = PaintHd.read(big[id].texture).get_size()
				if size != Vector2i(normal) * int(big[id].scale):
					return "%s at level %d is %s, not %d times the normal sheet" % [id, level, size, big[id].scale]
			for r in Livery.regions_on(lv, id):
				var m := LiveryPaint.mask_image(def, r.mask) if not big.has(id) else LiveryPaint._grey(big[id].masks + str(r.mask).get_file())
				if m == null or m.get_size() != size:
					return "mask of %s for %s at level %d is missing or not %s" % [r.key, id, level, size]
	return ""


## The number and the pictures sit on the same spot of the aircraft at 4K and 8K, and every size has a cache entry of its own.
func test_number_and_pictures_stay_in_place_on_big_sheets() -> String:
	var def := AircraftDef.load_def("a320")
	var stored := {"colors": {"body": "#102030", "engines": "#405060"}, "stickers": {"side": {"image": "x.png"}, "fin": {"image": "y.png"}}}
	var plan := PaintPipeline.plan(def, "VT-ABC", stored)
	var big := PaintHd.upgrade(def, plan, PaintHd.offers(def))
	var checked := 0
	for i in plan.size():
		if big[i].key == plan[i].key or big[i].steps.size() != plan[i].steps.size() or big[i].stickers.size() != plan[i].stickers.size():
			return "%s: shares the cache entry of the normal sheet, or lost steps" % plan[i].atlas
		var k: int = big[i].hd.scale
		for pair in [["steps", ["erase", "box"]], ["stickers", ["box", "mirror_box"]]]:
			for n in plan[i][pair[0]].size():
				for key in pair[1]:
					if not plan[i][pair[0]][n].has(key):
						continue
					checked += 1
					if PaintHd.times(plan[i][pair[0]][n][key], k) != big[i][pair[0]][n][key]:
						return "%s %s of %s is not moved to the big sheet's pixels" % [pair[0], key, plan[i].atlas]
	if checked < 8:
		return "only %d boxes checked" % checked
	return "" if PaintHd.upgrade(def, [], PaintHd.offers(def)).size() == 2 else "the factory look gets no big sheets"


## The unpainted maps: twice the pixels of the normal ones, the relief at 8K only, one gloss map a strength; none stay when not wanted.
func test_big_maps_by_level() -> String:
	if not FinishMaps.wanted(0).is_empty():
		return "Standard loads big maps"
	var high := FinishMaps.wanted(1)
	var all := FinishMaps.wanted(2)
	if high.has(FinishMaps.RELIEF) or not all.has(FinishMaps.RELIEF) or high.size() != 3 or all.size() != 4:
		return "High: %s, 8K: %s" % [high, all]
	for p: String in all:
		var img := PaintHd.read(FinishMaps.hd_file(p))
		if img == null or img.get_size() != Vector2i((load(p) as Texture2D).get_size()) * 2:
			return "%s is not twice the normal map" % FinishMaps.hd_file(p)
	for suffix in FinishDetail.RM.values():
		if not ResourceLoader.exists(FinishMaps.hd_file("exterior_panels" + str(suffix) + ".png")):
			return "no big gloss map " + str(suffix)
	return "" if FinishMaps.of(FinishMaps.GEAR) == load(FinishMaps.GEAR) else "the normal gear sheet is not used before the big one is ready"


## One big sheet of an atlas is kept, and none that the setting no longer wants.
func test_big_sheets_do_not_pile_up() -> String:
	var def := AircraftDef.load_def("a320")
	var was := PaintPipeline._cache.duplicate()
	PaintPipeline._cache.clear()
	var tex := ImageTexture.create_from_image(Image.create_empty(4, 4, false, Image.FORMAT_RGBA8))
	var fuse: String = Livery.of(def).atlases.fuselage
	var eng: String = Livery.of(def).atlases.engine
	for text in ["VT-A", "VT-B"]:
		for rel in [fuse, eng]:
			PaintPipeline._remember(PaintPipeline.cache_key("a320", text, rel, "factory") + PaintHd.SUFFIX, tex)
	var two := PaintPipeline._cache.size()
	PaintPipeline.drop_big(def, ["engine"])
	var one: Array = PaintPipeline._cache.keys()
	PaintPipeline._cache.clear()
	PaintPipeline._cache.merge(was)
	if two != 2 or one.size() != 1 or not str(one[0]).contains(eng):
		return "%d big sheets kept, then %s" % [two, one]
	return ""


## A sheet nobody shows any more gives its memory back (it kept 85 MB: a deleted object cannot call its own functions).
func test_replaced_sheets_are_given_back() -> String:
	if RenderingServer.get_rendering_device() != null:
		return ""  # a made-up picture must not reach a real card
	var before := PaintTexture.freed
	var t := PaintTexture.new()
	t._rid = RenderingServer.texture_2d_placeholder_create()
	var rid := t._rid
	t = null
	RenderingServer.free_rid(rid)
	return "" if PaintTexture.freed == before + 1 else "not freed"


## Going up, down and up again reads the same files again, on a worker thread: the second time gave nothing once.
func test_big_pictures_can_be_read_again() -> String:
	var file := FinishMaps.hd_file(FinishMaps.GEAR)
	for i in 3:
		var box := [null]
		WorkerThreadPool.wait_for_task_completion(WorkerThreadPool.add_task(func(): box[0] = PaintHd.read(file)))
		if box[0] == null or box[0].get_format() != Image.FORMAT_RGBA8:
			return "read %d gave %s" % [i + 1, box[0]]
	return ""


## The rivets of the engine pylon (light on grey) are as clear on the large sheet as on the normal one: two rows once ran into lines.
func test_large_engine_sheet_keeps_its_rivets() -> String:
	var dir := "res://aircraft/a320/models/"
	var normal := (load(dir + "exterior_engine.png") as Texture2D).get_image()
	if normal.is_compressed():
		normal.decompress()
	var big := PaintHd.read(FinishMaps.hd_file(dir + "exterior_engine.png"))
	var light := [0, 0]
	for y in range(875, 912):
		for x in range(470, 526):
			light[0] += int(normal.get_pixel(x, y).get_luminance() > 146.0 / 255.0)
			var c := 0.0
			for i in 4:
				c += big.get_pixel(x * 2 + i % 2, y * 2 + i / 2).get_luminance() / 4.0
			light[1] += int(c > 146.0 / 255.0)
	return "" if light[0] > 300 and light[1] >= light[0] * 0.95 else "light pixels %s" % [light]
