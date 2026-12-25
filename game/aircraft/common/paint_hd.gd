class_name PaintHd
extends RefCounted
## Larger paint sheets, and the setting behind them: "Aircraft textures" (Options, Graphics), Auto | Standard | High | 8K.
##   Standard  the normal sheets
##   High      engines, gear and gloss at 4096 px
##   8K        also the fuselage, wing and tail paint and its relief at 8192 px
## Auto takes the level of the preset (Graphics key "aircraft_tex": 8K on Ultra and Max, Standard below). What a livery paints is
## handled here, the other maps in FinishMaps. An aircraft offers its painted sheets with
##   "livery": {"hd": [{"atlas": "fuselage", "level": "8K", "texture": "models/exterior_fuselage_8k.png", "masks": "livery/8k/", "scale": 2}]}
## where texture and masks (same file names as the normal ones) are imported as images, not textures: they are only read while
## painting. PaintPipeline then paints the big sheet instead of the normal one; every box in aircraft.json stays in pixels of the
## normal sheet and is scaled here. The finished sheet is compressed (Bc7Encoder), so 8192 px take the memory of 4096 px.
## The normal sheets stay on a renderer without a rendering device (Compatibility), without BC7, on a graphics card whose largest
## texture is smaller, or where files are missing.

const SUFFIX := "|hd"  # end of the cache key of a big sheet
const LEVELS := {"Standard": 0, "High": 1, "8K": 2}


## The level in use: what the player or the preset asks for, as far as this machine can.
static func level() -> int:
	var rd := RenderingServer.get_rendering_device()
	if rd == null or not Bc7Encoder.available():
		return 0
	var px := rd.limit_get(RenderingDevice.LIMIT_MAX_TEXTURE_SIZE_2D)
	var g := (Engine.get_main_loop() as SceneTree).root.get_node_or_null("Graphics")
	return mini(2 if px >= 8192 else (1 if px >= 4096 else 0), asked(str(g.get("preset")), g) if g != null else 0)


static func asked(preset: String, g: Node) -> int:
	var v := str(UserOptions.get_v("aircraft_textures"))
	if not LEVELS.has(v):  # Auto
		v = str(g.get_script().get_script_constant_map().get("PRESETS", {}).get(preset, {}).get("aircraft_tex", "Standard"))
	return int(LEVELS.get(v, 0))


## The usable entries of the section up to a level: [{atlas, texture (full path), masks (full folder), scale}].
static func offers(def: AircraftDef, up_to := 2) -> Array:
	var out := []
	var raw = def.section("livery").get("hd")
	for h in (raw if raw is Array else []):
		if h is Dictionary and int(LEVELS.get(h.get("level"), 2)) <= up_to and ResourceLoader.exists(def.dir + "/" + str(h.get("texture", ""))):
			out.append({"atlas": str(h.get("atlas", "")), "texture": def.dir + "/" + str(h.texture),
				"masks": def.dir + "/" + str(h.get("masks", "")), "scale": maxi(1, int(h.get("scale", 2)))})
	return out


## The plan of PaintPipeline with the big sheets in place of the normal ones; an atlas with nothing to paint gets an entry too.
static func upgrade(def: AircraftDef, plan: Array, offered: Array) -> Array:
	var out := plan.duplicate()
	var lv := Livery.of(def)
	for h in offered:
		if not lv.atlases.has(h.atlas):
			continue
		var i := -1
		for n in out.size():
			if out[n].atlas == h.atlas:
				i = n
		var rel: String = lv.atlases[h.atlas]
		var e: Dictionary = out[i].duplicate() if i >= 0 else {"rel": rel, "path": def.dir + "/" + rel, "atlas": h.atlas, "steps": [],
			"colors": {}, "stickers": [], "livery": false, "layers": [], "key": PaintPipeline.cache_key(def.id, "", rel, "factory")}
		e["hd"] = h
		e.key = str(e.key) + SUFFIX
		e.steps = e.steps.map(func(s): return _scaled(s, ["erase", "box"], h.scale))
		e.stickers = e.stickers.map(func(s): return _scaled(s, ["box", "mirror_box"], h.scale))
		if i >= 0:
			out[i] = e
		else:
			out.append(e)
	return out


static func _scaled(d: Dictionary, keys: Array, k: int) -> Dictionary:
	var out := d.duplicate()
	for key in keys:
		if out.has(key):
			out[key] = times(out[key], k)
	return out


## A box in pixels of the normal sheet ([x, y, w, h], Rect2i or Rect2) in pixels of the big one.
static func times(box: Variant, k: int) -> Variant:
	if box is Array:
		return box.map(func(v): return v * k)
	if box is Rect2i:
		return Rect2i(box.position * k, box.size * k)
	return Rect2(box.position * k, box.size * k)


## A big picture as RGBA8, the caller's own. (CACHE_MODE_IGNORE gives null from the second read on a worker thread in Godot 4.7.)
static func read(file: String) -> Image:
	var img := load(file) as Image if ResourceLoader.exists(file) else null
	if img == null or img.is_empty():
		return null
	img = img.duplicate()
	img.convert(Image.FORMAT_RGBA8)
	return img


## The painted sheet as a texture: mipmaps and compression on a worker thread, a few frames later.
static func finish(host: Node, img: Image) -> Texture2D:
	return PaintTexture.make(await on_worker(host, func(): return img))


## The image `get_img` returns, with mipmaps and compressed where the machine can: all of it on a worker thread. null stays null.
static func on_worker(host: Node, get_img: Callable) -> Image:
	return await _wait(host, _work.bind(get_img, Bc7Encoder.available()))


## The big sheet as RGBA8 and the masks (files) as R8, read on a worker thread; null where one is missing.
static func fetch(host: Node, h: Dictionary, masks := []) -> Array:
	return await _wait(host, func(): return [read(h.texture)] + masks.map(LiveryPaint._grey))


static func _wait(host: Node, job: Callable) -> Variant:
	var box := [null]
	var id := WorkerThreadPool.add_task(func(): box[0] = job.call(), false, "aircraft sheet")
	while not WorkerThreadPool.is_task_completed(id):
		if not is_instance_valid(host) or not host.is_inside_tree():
			break
		await host.get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(id)
	return box[0]


static func _work(get_img: Callable, small: bool) -> Image:
	var img: Image = get_img.call()
	if img == null:
		return null
	img.generate_mipmaps()
	var c: Image = Bc7Encoder.encode(img) if small else null
	return c if c != null else img


## The preset, the setting or a strength changed in flight: paint again when the size of the sheets does (what is no longer
## wanted goes back to the normal sheet first), then the maps.
static func on_preset(host: Node, glb: Node, def: AircraftDef) -> void:
	if not is_instance_valid(glb):
		return
	var was := int(glb.get_meta(&"paint_hd", 0))
	var now := level()
	if was != now and not offers(def).is_empty():
		var kept := offers(def, now).map(func(h): return h.atlas)
		for h in offers(def, was):
			if not kept.has(h.atlas):
				var p := def.dir + "/" + str(Livery.of(def).atlases.get(h.atlas, ""))
				PaintPipeline.override(glb, p, load(p) as Texture2D)
		PaintPipeline.drop_big(def, kept)
		await PaintPipeline.apply(host, glb, def, false)
	if is_instance_valid(glb) and is_instance_valid(host):
		FinishMaps.follow(host, glb)
