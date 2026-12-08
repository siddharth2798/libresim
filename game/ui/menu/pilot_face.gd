class_name PilotFace
extends Control
## The square of a pilot tile (ui/menu/pilot_tile.gd): the pilot's colour with their initial, or the dashed "Add pilot" square.
## Drawn in one pass (no child nodes, no per-frame work): a rounded fill, the letter, and a ring when the tile has the focus or
## the mouse. `side` is the square's size in UI units (168 at design size); everything inside follows it.

const HOVER_RING := Color(1, 1, 1, 0.55)

var corner := 20.0  # corner radius and letter height, in units at side 168 (the sheet's 56-unit badge uses 42 and 84)
var letter_size := 76.0
var letter := ""
var fill := Color.WHITE
var is_add := false  # the dashed square with a plus
var badge := ""  # "pencil" draws the small edit mark in the corner (manage mode); "" none
var ring := 0  # 0 none, 1 mouse over, 2 focused
var side := 168.0:
	set(v):
		side = v
		custom_minimum_size = Vector2(v, v)
		queue_redraw()


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE


func set_ring(v: int) -> void:
	if v != ring:
		ring = v
		queue_redraw()


func set_look(letter_: String, fill_: Color, add := false, badge_ := "") -> void:
	letter = letter_
	fill = fill_
	is_add = add
	badge = badge_
	queue_redraw()


func _draw() -> void:
	var k := side / 168.0
	var rect := Rect2(Vector2.ZERO, Vector2(side, side))
	if ring > 0:
		var r := ScenicTheme.focus_ring(int((corner + 5.0) * k),ScenicTheme.ACCENT if ring == 2 else HOVER_RING)
		r.set_border_width_all(maxi(int(3.0 * k), 2))
		r.set_expand_margin_all(5.0 * k)
		r.draw(get_canvas_item(), rect)
	if is_add:
		_draw_add(rect, k)
	else:
		var s := StyleBoxFlat.new()
		s.bg_color = fill
		s.set_corner_radius_all(int(corner * k))
		s.anti_aliasing = true
		s.draw(get_canvas_item(), rect)
		_draw_letter(k)
	if badge != "":
		_draw_badge(k)


func _draw_letter(k: float) -> void:
	var font := ScenicTheme.font("semibold")
	var fs := int(letter_size * k)
	var base := (side + font.get_ascent(fs) - font.get_descent(fs)) * 0.5
	draw_string(font, Vector2(0.0, base), letter, HORIZONTAL_ALIGNMENT_CENTER, side, fs, ScenicTheme.ACCENT_INK)


func _draw_add(rect: Rect2, k: float) -> void:
	var s := StyleBoxFlat.new()
	s.bg_color = ScenicTheme.GLASS_SOFT
	s.set_corner_radius_all(int(corner * k))
	s.anti_aliasing = true
	s.draw(get_canvas_item(), rect)
	_dashed_outline(rect.grow(-1.0), corner * k, Color(1, 1, 1, 0.3), 2.0 * maxf(k, 0.6), 9.0 * k, 7.0 * k)
	var c := rect.get_center()
	var arm := 16.0 * k
	var w := 3.0 * maxf(k, 0.6)
	draw_line(c - Vector2(arm, 0), c + Vector2(arm, 0), ScenicTheme.DIM, w, true)
	draw_line(c - Vector2(0, arm), c + Vector2(0, arm), ScenicTheme.DIM, w, true)


## A rounded rectangle's outline as dashes (no StyleBox draws one).
func _dashed_outline(rect: Rect2, radius: float, col: Color, width: float, dash: float, gap: float) -> void:
	var pts := PackedVector2Array()
	var corners := [[Vector2(rect.end.x - radius, rect.position.y + radius), -PI / 2.0], [Vector2(rect.end.x - radius, rect.end.y - radius), 0.0],
		[Vector2(rect.position.x + radius, rect.end.y - radius), PI / 2.0], [Vector2(rect.position.x + radius, rect.position.y + radius), PI]]
	for c in corners:
		for i in 7:
			var a: float = c[1] + (PI / 2.0) * float(i) / 6.0
			pts.append(c[0] + Vector2(cos(a), sin(a)) * radius)
	pts.append(pts[0])
	var on := true
	var left := dash
	for i in pts.size() - 1:
		var a := pts[i]
		var seg := pts[i + 1] - a
		var seg_len := seg.length()
		var at := 0.0
		while at < seg_len:
			var step := minf(left, seg_len - at)
			if on:
				draw_line(a + seg * (at / seg_len), a + seg * ((at + step) / seg_len), col, width, true)
			at += step
			left -= step
			if left <= 0.001:
				on = not on
				left = dash if on else gap


func _draw_badge(k: float) -> void:
	var r := 15.0 * maxf(k, 0.6)
	var c := Vector2(side - r - 8.0 * k, r + 8.0 * k)
	draw_circle(c, r, Color(ScenicTheme.GLASS_MAP, 0.92))
	# a pencil drawn as shapes (a text glyph would depend on the fonts a machine has): body, then the tip
	var up := Vector2(0.7, -0.7)
	var side_v := Vector2(0.7, 0.7)
	var w := r * 0.17
	var tail := c + up * r * 0.52
	var base := c - up * r * 0.2
	draw_line(tail, base, ScenicTheme.TEXT, w * 2.0)
	var tip := c - up * r * 0.58
	draw_colored_polygon(PackedVector2Array([base + side_v * w, base - side_v * w, tip]), ScenicTheme.TEXT)
