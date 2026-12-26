class_name PaintPipeline
extends RefCounted
## One pass over every atlas of the player's aircraft at flight start: the livery colours and the tail number.
## Per atlas, in this order: base atlas -> livery recolour (LiveryPaint.compose, async GPU one-shot; factory livery or a
## renderer without pixels gives null = the original) -> stickers (LiveryStickers.stamp, on the recoloured copy, or on
## a copy of the atlas when the colours are factory) -> registration (wipe the old number, stamp the new one) ->
## generate_mipmaps -> cached ImageTexture set as a surface override on every glb surface whose albedo is that atlas.
## One pass because a surface with an override no longer shows its atlas path. This order because the registration boxes
## are outside every livery mask and the wipe reads the recoloured rows; mipmaps last so no level shows the old paint.
## Cache key: aircraft | TEXT | atlas | livery key of the regions on that atlas (Livery.cache_key). Nothing to do (factory
## colours and no registration, or the number is baked in, RegistrationPaint.is_baked) = no override.
## With "Aircraft textures" High or 8K the plan is changed to the big sheets of the aircraft, where it has them (paint_hd.gd).
## While atlases paint (a frame or two the first time) the exterior is hidden. A headless run does not paint; a renderer
## with no pixels, or a timeout, shows the factory look.

const MAX_CACHE := 9  # textures kept: 3 atlases x 3 looks (about 22 MB each with mipmaps)
const WATCHDOG_S := 12.0  # the exterior is shown again after this long whatever happens

static var _cache := {}  # cache_key -> ImageTexture, oldest first
## Tests only (a headless renderer draws nothing): replace the GPU compose and the glyph render by plain functions.
## compose: (atlas_id: String, atlas: Texture2D, colors: Dictionary) -> Image | null; glyphs: (text: String, italic: bool) -> Image | null.
static var test_compose := Callable()
static var test_glyphs := Callable()


static func cache_key(aircraft_id: String, text: String, atlas_rel: String, livery_key: String) -> String:
	return "%s|%s|%s|%s" % [aircraft_id, text.strip_edges().to_upper(), atlas_rel, livery_key]


static func clear_cache() -> void:
	_cache.clear()
	LiveryView.clear()


## What to paint: [{rel, path, atlas, steps, colors, stickers, layers, livery, key}], one per atlas with something to do.
## Pure: `text` is the registration ("" = none), `stored` the setup entry ({colors, stickers} or a bare colour map).
static func plan(def: AircraftDef, text: String, stored: Variant) -> Array:
	var out := []
	var lv := Livery.of(def)
	var section := def.section("registration")
	var colors := Livery.colors_of(lv, stored)
	var ink: Variant = Livery.number_of(stored)
	var steps_all := RegistrationPaint.plan(section, text)
	for st in steps_all:
		st["ink"] = ink
	var baked := RegistrationPaint.is_baked(section, text) and ink == null
	var rels := []  # atlases in a stable order: the livery's, then any only the registration paints on
	var ids := {}  # rel -> livery atlas id
	for id in lv.atlases:
		rels.append(lv.atlases[id])
		ids[lv.atlases[id]] = id
	for st in ([] if baked else steps_all):
		if st.texture != "" and not rels.has(st.texture):
			rels.append(st.texture)
	var placed := LiveryStickers.placed(lv, stored)
	for rel in rels:
		var id: String = ids.get(rel, "")
		var on := Livery.colors_on(lv, id, colors) if id != "" else {}
		var changed := id != "" and not Livery.is_identity(lv, on)
		var layers := LiveryArt.layers(def, lv, stored, id) if id != "" else []
		var steps := steps_all.filter(func(s): return s.texture == rel)
		if baked and not changed and layers.is_empty():
			steps = []  # the atlas carries this number; on other paint its old box would show
		var mine := placed.filter(func(s): return s.atlas == id)
		if not changed and steps.is_empty() and mine.is_empty() and layers.is_empty():
			continue
		var sticker_key := {}
		for s in mine:
			sticker_key[s.key] = {"image": s.image, "scale": s.scale, "dx": s.dx, "dy": s.dy, "mirror": s.mirror}
		var lkey := "factory"
		if changed or not mine.is_empty():
			lkey = Livery.cache_key(def.id, on, sticker_key)
		if not layers.is_empty():
			lkey = Livery.cache_key(def.id, on, sticker_key) + "|art:" + LiveryArt.key(layers)
		if not steps.is_empty() and ink != null:
			lkey += "|number:" + Livery.to_hex(ink)
		out.append({"rel": rel, "path": def.dir + "/" + rel, "atlas": id, "steps": steps, "colors": on,
			"stickers": mine, "livery": changed or not layers.is_empty(), "layers": layers,
			"key": cache_key(def.id, text if not steps.is_empty() else "", rel, lkey)})
	return out


## Called from AircraftModel.build() once the exterior glb is in the tree. Cached atlases are swapped in at once (this returns
## without waiting); otherwise it awaits the GPU frames, with the exterior hidden meanwhile.
static func apply(host: Node, glb_root: Node, def: AircraftDef, hide := true) -> void:
	MaterialFinish.stamp_surfaces(glb_root, def.id, true)  # roughness / metal before the albedo copy (restamp repeats it on the copy)
	var text := RegistrationPaint.text_for(def.section("registration"))
	var todo := []
	var hd := PaintHd.level()
	glb_root.set_meta(&"paint_hd", hd)
	var jobs := plan(def, text, Livery.entry(Session.setup.get("livery"), def.id))
	for a in PaintHd.upgrade(def, jobs, PaintHd.offers(def, hd)) if hd > 0 else jobs:
		if _cache.has(a.key):
			override(glb_root, a.path, _cache[a.key])
		else:
			todo.append(a)
	if todo.is_empty() or not is_instance_valid(glb_root):
		return
	if DisplayServer.get_name() == "headless" and not test_compose.is_valid():
		return  # no renderer: no frame is ever drawn to wait for, the model keeps the factory look (and is never hidden)
	var root := glb_root as Node3D
	if root != null and hide:
		root.visible = false
		if host.is_inside_tree():
			host.get_tree().create_timer(WATCHDOG_S).timeout.connect(_show.bind(root))
	if not test_compose.is_valid() and host.is_inside_tree():
		await host.get_tree().process_frame  # the first viewport is added after the scene finished building (flight._ready calls build)
	var glyphs := {}  # italic -> glyph image, shared by the atlases
	for a in todo:
		var tex: Texture2D = await build(host, def, a, text, glyphs)
		if tex == null:
			continue  # nothing could be drawn: that atlas keeps the factory look
		if is_instance_valid(glb_root) and glb_root.get_meta(&"paint_hd") != hd:
			break  # the sheet size changed meanwhile: a newer pass paints
		_remember(a.key, tex)
		if is_instance_valid(glb_root):
			override(glb_root, a.path, tex)
	_show(root)


static func _show(root: Variant) -> void:
	if is_instance_valid(root):
		root.visible = true


static func _remember(key: String, tex: Texture2D) -> void:
	_cache.erase(key)
	for k in _cache.keys():
		if str(k).ends_with(PaintHd.SUFFIX) and key.ends_with(PaintHd.SUFFIX) and str(k).split("|")[2] == key.split("|")[2]:
			_cache.erase(k)  # one big sheet of an atlas at a time (85 MB at 8192 px)
	_cache[key] = tex
	while _cache.size() > MAX_CACHE:
		_cache.erase(_cache.keys()[0])


## Forgets the big sheets of `def` but those of the atlases `kept`: the setting went down.
static func drop_big(def: AircraftDef, kept: Array) -> void:
	var files := kept.map(func(id): return Livery.of(def).atlases.get(id, ""))
	for k: String in _cache.keys():
		if k.ends_with(PaintHd.SUFFIX) and k.begins_with(def.id + "|") and not files.has(k.split("|")[2]):
			_cache.erase(k)


## One atlas through the pipeline (an entry of plan): the finished texture, or null when nothing could be drawn (no pixels from the
## renderer, no glyphs and no livery). `glyphs` is the caller's {italic: Image} (filled on demand).
static func build(host: Node, def: AircraftDef, a: Dictionary, text: String, glyphs: Dictionary) -> Texture2D:
	var atlas := load(a.path) as Texture2D if ResourceLoader.exists(a.path) else null
	if atlas == null:
		return null
	var hd: Dictionary = a.get("hd", {})
	var img: Image = null
	if a.livery:
		img = await _compose(host, def, a, atlas)
	if img == null and not hd.is_empty():
		img = (await PaintHd.fetch(host, hd))[0]
	var wiped: bool = img != null and not a.get("layers", []).is_empty()
	var stickers: Array = a.get("stickers", [])
	if not stickers.is_empty() and img == null:
		img = _rgba(atlas)
	if img != null and not stickers.is_empty():
		LiveryStickers.stamp(img, stickers)
	var drawn := false
	if not a.steps.is_empty():
		drawn = await _glyphs(host, text, a.steps, glyphs)
	if img == null and not drawn:
		return null
	if img == null:
		img = _rgba(atlas)
		if img == null:
			return null
	if drawn:
		RegistrationPaint.stamp_steps(img, a.steps, glyphs, wiped)
	var tex: Texture2D
	if hd.is_empty():
		img.generate_mipmaps()
		tex = ImageTexture.create_from_image(img)
	else:
		tex = await PaintHd.finish(host, img)
	tex.set_meta(&"atlas", a.path)
	return tex


## The colours and the art of an entry of plan. Art also wipes the baked markings it runs over: the old number of the atlas and
## the logos named in the view (LiveryView "covers", on the fin).
static func _compose(host: Node, def: AircraftDef, a: Dictionary, atlas: Texture2D) -> Image:
	if test_compose.is_valid():
		return await test_compose.call(a.atlas, atlas, a.colors)
	var layers: Array = a.get("layers", [])
	var wipes := []
	if not layers.is_empty():
		for st in RegistrationPaint.plan(def.section("registration"), "X").filter(func(s): return s.texture == a.rel):
			wipes.append({"rect": st.erase, "axis": st.erase_axis})
		if layers.any(func(l): return l.part != LiveryView.SIDE):
			for r in Livery.of(def).view.covers.get(a.atlas, []):
				wipes.append({"rect": r, "axis": "y"})
	return await LiveryPaint.compose(host, def, a.atlas, atlas, a.colors, layers, wipes, a.get("hd", {}))


## Clears paint overrides and restamps roughness before a turntable pass. The mockup calls this when the
## set of painted atlases changes; a sticker nudge only updates the texture already on the mesh.
static func begin_preview(glb_root: Node, def: AircraftDef) -> void:
	_clear_overrides(glb_root)
	MaterialFinish.stamp_surfaces(glb_root, def.id, true)


## The atlas recoloured, before stickers and before mipmaps. null when the file is missing.
## Factory colours skip the GPU pass and copy the atlas. The turntable caches this and restamps pictures itself.
static func preview_base(host: Node, def: AircraftDef, a: Dictionary) -> Image:
	var atlas := load(a.path) as Texture2D if ResourceLoader.exists(a.path) else null
	if atlas == null:
		return null
	var img: Image = null
	if a.livery:
		img = await _compose(host, def, a, atlas)
	if img == null:
		img = _rgba(atlas)
	return img


## The start-screen turntable. Same paint as a flight, but the model stays visible and the registration is
## left as the atlas carries it (the flight pass stamps the call sign). Does nothing headless.
static func preview(host: Node, glb_root: Node, def: AircraftDef, stored: Variant) -> void:
	if DisplayServer.get_name() == "headless" or not is_instance_valid(glb_root):
		return
	_clear_overrides(glb_root)
	MaterialFinish.stamp_surfaces(glb_root, def.id, true)
	var glyphs := {}
	for a in plan(def, "", stored):
		var tex: Texture2D = await build(host, def, a, "", glyphs)
		if tex != null and is_instance_valid(glb_root):
			override(glb_root, a.path, tex)


static func _rgba(atlas: Texture2D) -> Image:
	var img := atlas.get_image()
	if img == null or img.is_empty():
		return null
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	return img


static func _clear_overrides(glb_root: Node) -> void:
	for mi in glb_root.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		for i in m.mesh.get_surface_count():
			if not m.get_surface_override_material(i) is ShaderMaterial:  # the panes (AircraftModel.fix_glass) are not paint
				m.set_surface_override_material(i, null)


## The glyph images the steps need, drawn into `glyphs` (the turntable stamps the number like a flight does).
static func glyph_images(host: Node, text: String, steps: Array, glyphs: Dictionary) -> bool:
	return await _glyphs(host, text, steps, glyphs)


static func _glyphs(host: Node, text: String, steps: Array, glyphs: Dictionary) -> bool:
	if not test_glyphs.is_valid():
		return await RegistrationPaint.glyph_set(host, text, steps, glyphs)
	for s in steps:
		if not glyphs.has(s.italic):
			glyphs[s.italic] = await test_glyphs.call(text.to_upper(), s.italic)
		if glyphs[s.italic] == null:
			glyphs.erase(s.italic)
			return false
	return true


## The atlas file a texture comes from: its own path, or for painted copies the one they were made from.
static func source_of(tex: Texture2D) -> String:
	return str(tex.get_meta(&"atlas")) if tex.has_meta(&"atlas") else tex.resource_path


## Every surface of the glb whose albedo texture file is `tex_path` gets a copy of its material with `tex`.
static func override(glb_root: Node, tex_path: String, tex: Texture2D) -> void:
	for mi in glb_root.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		for i in m.mesh.get_surface_count():
			FinishDetail.repaint_sign(m.get_active_material(i), tex_path, tex)
			var mat := m.get_active_material(i) as BaseMaterial3D
			if mat != null and mat.albedo_texture != null and source_of(mat.albedo_texture) == tex_path:
				var d := mat.duplicate() as BaseMaterial3D
				d.albedo_texture = tex
				d.next_pass = mat.next_pass  # stain / rain stay; a deep duplicate would otherwise drop the shared pass
				MaterialFinish.restamp(d)  # roughness, metal, clearcoat survive the albedo swap
				m.set_surface_override_material(i, d)
