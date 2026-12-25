class_name LiveryPaint
extends RefCounted
## The livery compositor: one GPU pass over an atlas (SubViewport + livery.gdshader, as RegistrationPaint.render_glyphs draws its
## text) that recolours the regions of aircraft.json "livery" and returns an Image. Rule and data are in livery.gd. Colours only;
## the registration number is stamped on the result afterwards (RegistrationPaint wipes the old number from the recoloured rows
## around it, which is why the registration boxes are outside every mask).
## compose() does not generate mipmaps: the caller does, once, after everything else is drawn (img.generate_mipmaps();
## ImageTexture.create_from_image(img)), as RegistrationPaint.texture does.

const SHADER := preload("res://aircraft/common/livery.gdshader")
const ABORTED := &"livery_aborted"  # host meta: it left the tree during a pass


## The atlas `atlas_id` recoloured with `colors` ({region key: Color}, Livery.colors_of), as an RGBA8 image of the atlas size
## without mipmaps. null = "use the original": factory livery, no region on this atlas, a mask missing or of another size, or the
## renderer gives no pixels (headless). Awaits one drawn frame.
## `layers` is art over whole regions (LiveryArt.layers); `wipes` the baked markings it covers ([{rect, axis}]): they are wiped
## (`hd`: an entry of PaintHd.offers, the big sheet and its masks instead; the wipes stay in pixels of the normal one)
## from the atlas and from the masks first, so the art runs through where the old registration was.
static func compose(host: Node, def: AircraftDef, atlas_id: String, atlas: Texture2D, colors: Dictionary, layers := [], wipes := [], hd := {}) -> Image:
	var lv := Livery.of(def)
	if atlas == null or lv.regions.is_empty() or (Livery.is_identity(lv, colors) and layers.is_empty()):
		return null
	var regs := Livery.regions_on(lv, atlas_id)
	if regs.is_empty() or not is_instance_valid(host) or not host.is_inside_tree() or host.has_meta(ABORTED):
		return null
	var big: Array = [] if hd.is_empty() else await PaintHd.fetch(host, hd, regs.map(func(r): return hd.masks + str(r.mask).get_file()))
	if not is_instance_valid(host) or not host.is_inside_tree():
		return null
	var src: Image = atlas.get_image() if hd.is_empty() else big[0]
	if not hd.is_empty():
		wipes = wipes.map(func(w): return {"rect": PaintHd.times(w.rect, hd.scale), "axis": w.axis})
	if src == null or src.is_empty():
		return null
	if src.is_compressed():
		src.decompress()
	src.convert(Image.FORMAT_RGBA8)
	_wipe(src, wipes)
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter("atlas", ImageTexture.create_from_image(src))
	var black := ImageTexture.create_from_image(_flat(Vector2i(1, 1)))
	var lumas := Vector4(1, 1, 1, 1)
	for i in Livery.MAX_SLOTS:
		var tex: Texture2D = black
		var col := Vector3.ZERO
		if i < regs.size():
			var m := mask_image(def, regs[i].mask) if hd.is_empty() else big[i + 1] as Image
			if m == null or m.get_size() != src.get_size():
				push_warning("LiveryPaint: mask %s is missing or not the size of the atlas" % regs[i].mask)
				return null
			_wipe(m, wipes)
			tex = ImageTexture.create_from_image(m)
			var c: Color = colors.get(regs[i].key, regs[i].default)
			col = Vector3(c.r, c.g, c.b)
			lumas[i] = regs[i].luma
		mat.set_shader_parameter("mask%d" % i, tex)
		mat.set_shader_parameter("colour%d" % i, col)
	mat.set_shader_parameter("lumas", lumas)
	var sheet: SubViewport = null
	if not layers.is_empty():
		var nodes: Array = await LiveryArt.nodes(host, def, lv, atlas_id, src.get_size(), layers, float(hd.get("scale", 1)))
		if not nodes.is_empty() and is_instance_valid(host) and host.is_inside_tree():
			sheet = await _frame(host, nodes, src.get_size())
		if sheet != null:
			mat.set_shader_parameter("art", sheet.get_texture())
			mat.set_shader_parameter("has_art", 1.0)
	if not is_instance_valid(host) or not host.is_inside_tree():
		return null
	var img: Image = await _draw(host, mat, src.get_size())
	if is_instance_valid(sheet):
		sheet.queue_free()
	return img


static func _wipe(img: Image, wipes: Array) -> void:
	for w in wipes:
		RegistrationPaint.erase(img, w.rect, w.axis)


## A region mask as an 8-bit grey image (R8), loaded through the resource loader (so it also works in an export); null if missing.
static func mask_image(def: AircraftDef, rel: String) -> Image:
	return _grey(def.dir + "/" + rel)


static func _grey(p: String) -> Image:
	if not ResourceLoader.exists(p):
		return null
	var r := load(p)
	var img: Image = r.get_image() if r is Texture2D else (r.duplicate() if r is Image else null)
	if img == null or img.is_empty():
		return null
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_R8)
	return img


static func _flat(size: Vector2i) -> Image:
	var img := Image.create(size.x, size.y, false, Image.FORMAT_R8)
	img.fill(Color.BLACK)
	return img


## Draws a full-size ColorRect with the material into a one-shot SubViewport and reads it back. null without pixels.
static func _draw(host: Node, mat: ShaderMaterial, size: Vector2i) -> Image:
	var rect := ColorRect.new()
	rect.size = Vector2(size)
	rect.material = mat
	var vp: SubViewport = await _frame(host, [rect], size)
	if vp == null:
		return null
	var img := vp.get_texture().get_image()
	vp.queue_free()
	if img == null or img.is_empty():
		return null
	img.convert(Image.FORMAT_RGBA8)
	if img.get_used_rect().size == Vector2i.ZERO:
		return null  # blank frame (dummy renderer)
	return img


## A SubViewport that has drawn `nodes` once (the caller frees it), or null when it left the tree first.
static func _frame(host: Node, nodes: Array, size: Vector2i) -> SubViewport:
	var vp := SubViewport.new()
	vp.size = size
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	for n in nodes:
		vp.add_child(n)
	# On the scene root, not on host. A SubViewportContainer (the livery mockup) resizes every
	# SubViewport child down to itself, which clips the atlas and drops the sticker off the model.
	host.get_tree().root.add_child(vp)
	# Resumed after the next drawn frame, or at once (ok = false) when the viewport leaves the tree first: see
	# RegistrationPaint.render_glyphs, a chain of awaits that never resumes would leak at exit.
	vp.add_user_signal("drawn", [{"name": "ok", "type": TYPE_BOOL}])
	RenderingServer.frame_post_draw.connect(vp.emit_signal.bind("drawn", true), CONNECT_ONE_SHOT)
	vp.tree_exiting.connect(vp.emit_signal.bind("drawn", false), CONNECT_ONE_SHOT)
	# A method of vp, not a lambda capturing it: Godot drops this connection when vp is freed. A lambda stayed
	# connected after vp was freed and logged "Lambda capture at index 0 was freed" when host left the tree.
	host.tree_exiting.connect(vp.queue_free, CONNECT_ONE_SHOT)
	var ok: bool = await Signal(vp, "drawn")
	if not ok:
		if is_instance_valid(host):
			host.set_meta(ABORTED, true)
		return null
	return vp
