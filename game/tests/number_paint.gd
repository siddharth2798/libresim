extends RefCounted
## Tests only: the paint around one tail number, worked out on the CPU, because a headless renderer draws nothing. The same rule
## as the game (LiveryPaint.compose with LiveryArt): the region masks, the colours, the picture of a ready-made design, and the
## old number wiped. Only a window of the sheet is made, the box of the number and MARGIN pixels round it.

const MARGIN := 6

static var _places := {}  # "<aircraft>|<atlas>|<box>" -> PackedVector2Array: place in the side view per texel, x < 0 = no art


## {img: the window as painted before the number, step: the step with its boxes moved into the window, layers: bool}.
static func window(def: AircraftDef, stored: Dictionary, step: Dictionary) -> Dictionary:
	var lv := Livery.of(def)
	var id: String = lv.atlases.find_key(step.texture)
	var layers := LiveryArt.layers(def, lv, stored, id)
	var full: Rect2i = step.erase.grow(MARGIN)
	var img := _part(def.dir + "/" + step.texture, full)
	var regs := Livery.regions_on(lv, id)
	var masks := regs.map(func(r): return _part(def.dir + "/" + r.mask, full))
	var st := step.duplicate()
	st.erase = Rect2i(step.erase.position - full.position, step.erase.size)
	st.box = Rect2i(step.box.position - full.position, step.box.size)
	var colors := Livery.colors_of(lv, stored)
	var art: Image = null
	var places := PackedVector2Array()
	if not layers.is_empty():
		for m in [img] + masks:
			RegistrationPaint.erase(m, st.erase, st.erase_axis)
		art = (load(layers[0].image) as Texture2D).get_image()
		if art.is_compressed():
			art.decompress()
		places = _place(def, lv.view, id, step.texture, full)
	for y in full.size.y:
		for x in full.size.x:
			var a := Color(0, 0, 0, 0)
			if art != null and places[y * full.size.x + x].x >= 0.0:
				var p := places[y * full.size.x + x] * Vector2(art.get_size())
				a = art.get_pixelv(Vector2i(p).clamp(Vector2i.ZERO, art.get_size() - Vector2i.ONE))
			var cols := regs.map(func(r): return (colors[r.key] as Color).lerp(Color(a.r, a.g, a.b), a.a))
			img.set_pixel(x, y, Livery.recolor_multi(img.get_pixel(x, y), masks.map(func(m): return m.get_pixel(x, y).r), cols,
				regs.map(func(r): return r.luma)))
	return {"img": img, "step": st, "layers": not layers.is_empty()}


static func _part(path: String, r: Rect2i) -> Image:
	var img := (load(path) as Texture2D).get_image()
	if img.is_compressed():
		img.decompress()
	var out := img.get_region(r)
	out.convert(Image.FORMAT_RGBA8)
	return out


## Where every texel of the window lies in the side view (LiveryView.split, the visible skin last).
static func _place(def: AircraftDef, view: Dictionary, id: String, rel: String, r: Rect2i) -> PackedVector2Array:
	var key := "%s|%s|%s" % [def.id, id, r]
	if _places.has(key):
		return _places[key]
	var out := PackedVector2Array()
	out.resize(r.size.x * r.size.y)
	out.fill(Vector2(-1, -1))
	var size := Vector2((load(def.dir + "/" + rel) as Texture2D).get_size())
	for side in LiveryView.split(view, LiveryView.collect(def, view, id, def.dir + "/" + rel)):
		for t in range(0, side.pts.size(), 3):
			var a: Vector2 = side.pts[t] * size - Vector2(r.position)
			var b: Vector2 = side.pts[t + 1] * size - Vector2(r.position)
			var c: Vector2 = side.pts[t + 2] * size - Vector2(r.position)
			var lo := a.min(b).min(c).floor().clamp(Vector2.ZERO, r.size)
			var hi := a.max(b).max(c).ceil().clamp(Vector2.ZERO, r.size)
			var det := (b - a).cross(c - a)
			if lo.x >= hi.x or lo.y >= hi.y or is_zero_approx(det):
				continue
			for y in range(int(lo.y), int(hi.y)):
				for x in range(int(lo.x), int(hi.x)):
					var p := Vector2(x + 0.5, y + 0.5) - a
					var v := p.cross(c - a) / det
					var w := (b - a).cross(p) / det
					if v >= -0.01 and w >= -0.01 and v + w <= 1.01:
						out[y * r.size.x + x] = side.uv[t] * (1.0 - v - w) + side.uv[t + 1] * v + side.uv[t + 2] * w
	_places[key] = out
	return out
