class_name BottomText
extends RefCounted
## Finds a free place near the bottom of the screen for text and bars drawn over the flight, so that none of them ever covers
## a piece of the 2D instrument panel or another text. Everything down there joins ORDER with its kind; each one stays clear
## of the kinds before its own. A new text at the bottom: add its kind to ORDER, join() it, and settle() it while it shows
## (tests/test_text_over_panels.gd checks every kind on every aircraft, layout and screen size).

const ORDER := ["panel", "credits", "replay", "hint", "view", "callout"]  # who gives way to whom: the later one moves
const EDGE := 24.0  # kept free at the left and right edge of the screen (UI units)
const GAP := 8.0  # kept free beside a neighbour
const BOTTOM := 4.0  # kept free under the lowest text
const FLAGS := TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE


static func join(c: Control, kind: String) -> void:
	c.add_to_group("bottom_text_" + kind)


## The visible rectangles that `kind` has to stay clear of.
static func obstacles(tree: SceneTree, kind: String) -> Array:
	var out := []
	for k in ORDER.slice(0, ORDER.find(kind)):
		for n in tree.get_nodes_in_group("bottom_text_" + k):
			var c := n as Control
			if c != null and c.is_visible_in_tree() and c.size.x > 0.0 and c.size.y > 0.0:
				out.append(c.get_global_rect())
	return out


## The widest free stretch (x from, x to) of a vs screen between the heights y0 and y1; (0, 0) if there is none.
static func gap(vs: Vector2, rects: Array, y0: float, y1: float) -> Vector2:
	var taken := []
	for r: Rect2 in rects:
		if r.position.y < y1 and r.end.y > y0:
			taken.append(Vector2(r.position.x - GAP, r.end.x + GAP))
	taken.append(Vector2(vs.x - EDGE, vs.x))
	taken.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	var best := Vector2.ZERO
	var from := EDGE
	for t: Vector2 in taken:
		if t.x - from > best.y - best.x:
			best = Vector2(from, t.x)
		from = maxf(from, t.y)
	return best


## The lowest place for a box up to `width` wide and at least `least` wide: beside the rects if there is room, else above the
## lowest ones that are in the way, as near the middle as it can. height_of(width) gives its height at a width.
static func place(vs: Vector2, rects: Array, width: float, least: float, height_of: Callable) -> Rect2:
	var bottoms := [vs.y - BOTTOM]
	for r: Rect2 in rects:
		bottoms.append(r.position.y - GAP * 0.5)
	bottoms.sort()
	bottoms.reverse()
	var best := Rect2()
	for b: float in bottoms:
		var at := _fit(vs, rects, width, height_of, b)
		if at.size.x > best.size.x:
			best = at
		if at.size.x >= minf(minf(least, width), vs.x - EDGE * 2.0) - 0.01:
			break
	return best


static func _fit(vs: Vector2, rects: Array, width: float, height_of: Callable, bottom: float) -> Rect2:
	var h: float = height_of.call(minf(width, vs.x - EDGE * 2.0))
	for _i in 12:  # narrower is taller, and taller may meet another piece
		if bottom - h < 0.0:
			break
		var free := gap(vs, rects, bottom - h, bottom)
		var w := minf(width, free.y - free.x)
		if w <= 0.0:
			break
		var need: float = height_of.call(w)
		if need <= h:
			return Rect2(clampf((vs.x - w) * 0.5, free.x, free.y - w), bottom - need, w, need)
		h = need
	return Rect2()


## Size of a wrapped text, as a Label with wrap() draws it.
static func text_size(font: Font, text: String, px: int, width := -1.0) -> Vector2:
	return font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, width, px, -1, FLAGS).ceil()


## Make a label wrap to the box settle() gives it (its height is measured here, so it must not ask for its own).
static func wrap(l: Label) -> void:
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.clip_text = true
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	l.add_theme_constant_override("line_spacing", 0)


## Put a joined control at its place on this screen: a wrap()ped label may get narrower than its text, anything else keeps
## its own size (put_whole). `lift` = how far above the bottom it starts when nothing is in the way.
static func settle(c: Control, kind: String, lift := 0.0) -> void:
	var vs := c.get_viewport_rect().size
	var rects := obstacles(c.get_tree(), kind)
	if lift > 0.0:
		rects.append(Rect2(0.0, vs.y - lift, vs.x, lift))
	var l := c as Label
	if l == null or l.autowrap_mode == TextServer.AUTOWRAP_OFF:
		put_whole(c, vs, rects)
		return
	var font := l.get_theme_font("font")
	var px := l.get_theme_font_size("font_size")
	var at := place(vs, rects, text_size(font, l.text, px).x + 2.0, 240.0, func(w: float) -> float: return text_size(font, l.text, px, w).y)
	l.position = at.position
	l.size = at.size


## Put a control that cannot wrap at its place, `width` wide at most (0 = its own width) and beside pieces only where `least`
## fits (0 = its own width). In a place narrower than it needs it is drawn smaller, never cut off.
static func put_whole(c: Control, vs: Vector2, rects: Array, width := 0.0, least := 0.0) -> void:
	var own := c.get_combined_minimum_size()
	var at := place(vs, rects, width if width > 0.0 else own.x, least if least > 0.0 else own.x, func(w: float) -> float: return own.y * minf(1.0, w / own.x))
	var k := minf(1.0, at.size.x / maxf(own.x, 1.0))
	c.scale = Vector2(k, k)
	c.position = Vector2(at.position.x, at.end.y - own.y * k)
	c.size = Vector2(at.size.x / maxf(k, 0.01), own.y)
