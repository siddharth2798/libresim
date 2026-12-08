class_name PilotSwatch
extends Button
## One colour swatch of the New pilot sheet (ui/menu/pilot_sheet.gd): a 44-unit disc in the colour; the chosen one has a check mark
## and a ring in its colour with a dark gap; the keyboard focus is a white ring. Drawn in one pass, no child nodes.

const SIZE := 44.0

var key := ""  # PilotStore.COLORS key
var color := Color.WHITE
var chosen := false:
	set(v):
		chosen = v
		queue_redraw()


static func make(entry: Array) -> PilotSwatch:
	var s := PilotSwatch.new()
	s.key = entry[0]
	s.color = entry[2]
	s.tooltip_text = entry[1]
	s.flat = true
	s.custom_minimum_size = Vector2(SIZE, SIZE)
	s.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for st in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		s.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	s.focus_entered.connect(s.queue_redraw)
	s.focus_exited.connect(s.queue_redraw)
	return s


func _draw() -> void:
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.5
	if chosen:
		draw_arc(c, r + 4.5, 0.0, TAU, 48, color, 3.0, true)
	if has_focus():
		draw_arc(c, r + (8.5 if chosen else 4.5), 0.0, TAU, 48, Color.WHITE, 2.0, true)
	draw_circle(c, r, color)
	if is_hovered() and not chosen:
		draw_circle(c, r, Color(1, 1, 1, 0.18))
	if chosen:
		var k := r / 22.0
		draw_polyline(PackedVector2Array([c + Vector2(-6.0, 0.5) * k, c + Vector2(-2.0, 4.5) * k, c + Vector2(6.5, -5.0) * k]),
			ScenicTheme.ACCENT_INK, 3.0 * maxf(k, 0.7), true)
