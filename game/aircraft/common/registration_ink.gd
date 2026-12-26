class_name RegistrationInk
extends RefCounted
## The colour of the tail number, so that it reads on whatever paint it lies on (registration_paint.gd draws it).
## Automatic: the aircraft's own colour where it stands out, else white or near-black, whichever reads on more of the paint.
## The pilot's own colour (livery entry "number", Livery.number_of) is always kept.
## Where part of the paint is still too close to the number (a stripe through it), the number gets a thin outline.

const WHITE := Color(0.96, 0.96, 0.96)
const DARK := Color(0.08, 0.1, 0.14)
const OWN_NEED := 0.5  # difference in luminance the aircraft's own colour needs to be kept
const NEED := 0.35  # the least that still reads: under it the outline is drawn
const SPARE := 0.01  # share of the number that may lie on paint too close to it
const OUTLINE := 0.07  # width of the outline, part of the height of the number
const GRID := 24  # samples over the height of the number


## The colour to use: `own` is the aircraft's. `glyphs` (fitted to `r`) limits the look to the paint under the letters.
static func pick(img: Image, r: Rect2i, own: Color, glyphs: Image = null) -> Color:
	if weak(img, r, own, OWN_NEED, glyphs) <= SPARE:
		return own
	var w := weak(img, r, WHITE, NEED, glyphs)
	var d := weak(img, r, DARK, NEED, glyphs)
	if absf(w - d) > SPARE:
		return WHITE if w < d else DARK
	return WHITE if _mean(img, r) < 0.55 else DARK


## Share (0..1) of the paint under the number whose luminance is within `need` of `ink`.
static func weak(img: Image, r: Rect2i, ink: Color, need: float, glyphs: Image = null) -> float:
	var l := LiveryRecolor.luma(ink)
	var step := maxi(1, mini(r.size.x, r.size.y) / GRID)
	var bad := 0
	var n := 0
	for y in range(0, r.size.y, step):
		for x in range(0, r.size.x, step):
			if glyphs != null and glyphs.get_pixel(x, y).a < 0.5:
				continue
			n += 1
			bad += int(absf(LiveryRecolor.luma(_at(img, r.position + Vector2i(x, y))) - l) < need)
	return float(bad) / maxi(n, 1)


## White round a dark number, near-black round a light one.
static func outline_of(ink: Color) -> Color:
	return DARK if LiveryRecolor.luma(ink) > 0.5 else WHITE


## Draw the glyphs (their alpha is the coverage) fitted to `r`. `chosen`: the pilot's colour, null = pick one that reads.
## Returns the colour used.
static func draw(img: Image, glyphs: Image, r: Rect2i, own: Color, chosen: Variant) -> Color:
	var g := glyphs.duplicate() as Image
	g.resize(r.size.x, r.size.y, Image.INTERPOLATE_LANCZOS)
	var ink: Color = chosen if chosen is Color else pick(img, r, own, g)
	if weak(img, r, ink, NEED, g) > SPARE:
		var halo := tinted(g, outline_of(ink))
		var width := maxf(1.5, mini(r.size.x, r.size.y) * OUTLINE)
		for i in 16:
			img.blend_rect(halo, Rect2i(Vector2i.ZERO, halo.get_size()), r.position + Vector2i((Vector2.from_angle(i * TAU / 16.0) * width).round()))
	RegistrationPaint.stamp(img, g, r, ink)
	return ink


## The glyphs in one colour; their alpha stays.
static func tinted(g: Image, c: Color) -> Image:
	var out := g.duplicate() as Image
	for y in out.get_height():
		for x in out.get_width():
			out.set_pixel(x, y, Color(c.r, c.g, c.b, g.get_pixel(x, y).a))
	return out


static func _mean(img: Image, r: Rect2i) -> float:
	var sum := 0.0
	for i in 32:
		sum += LiveryRecolor.luma(_at(img, r.position + Vector2i(r.size.x * (i % 8) / 8, r.size.y * (i / 8) / 4)))
	return sum / 32.0


static func _at(img: Image, p: Vector2i) -> Color:
	return img.get_pixelv(p.clamp(Vector2i.ZERO, img.get_size() - Vector2i.ONE))
