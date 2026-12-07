class_name HomeScrim
extends RefCounted
## Two small pieces of the start screen's scenic look (UI plan C, 3.1 and 4.1): the left-to-right shade that keeps the
## home screen's big words readable over the photo, and the quiet text links of the top bar (Handbook, Credits, Quit).
## The shade is one gradient texture drawn once: no shader, no per-frame work, the same on every renderer.

const SHADE := Color(4.0 / 255.0, 6.0 / 255.0, 10.0 / 255.0)
## The plain shade every start-screen page lays over the photo first (start_screen.gd).
const BASE := Color(0.02, 0.03, 0.05, 0.45)
## [offset across the screen, alpha]: dark under the words and their line (to about 60 % of the width), clear on the
## right where the scenery shows. Text on it stays readable even over a white sky (test_home_screen).
const STOPS := [[0.0, 0.85], [0.5, 0.70], [0.8, 0.0], [1.0, 0.0]]


static func make() -> TextureRect:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array(STOPS.map(func(s): return s[0]))
	g.colors = PackedColorArray(STOPS.map(func(s): return Color(SHADE, s[1])))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.width = 256  # a smooth ramp; stretched to the window
	tex.height = 1
	tex.fill_from = Vector2(0, 0)
	tex.fill_to = Vector2(1, 0)
	var r := TextureRect.new()
	r.name = "HomeScrim"
	r.texture = tex
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


## The shade's alpha at this fraction of the screen width (tests: the words sit where it is darkest).
static func alpha_at(x: float) -> float:
	for i in range(1, STOPS.size()):
		if x <= STOPS[i][0]:
			var a: Array = STOPS[i - 1]
			var b: Array = STOPS[i]
			return lerpf(a[1], b[1], (x - a[0]) / maxf(b[0] - a[0], 0.0001))
	return STOPS[-1][1]


## A quiet text link for the top bar: dim text, a light fill under the mouse, the scenic focus ring.
static func top_link(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 40)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for s in ["normal", "pressed", "disabled"]:
		var e := StyleBoxFlat.new()
		e.bg_color = Color(0, 0, 0, 0)
		e.content_margin_left = 14
		e.content_margin_right = 14
		b.add_theme_stylebox_override(s, e)
	var hover := StyleBoxFlat.new()
	hover.bg_color = Color(1, 1, 1, 0.12)
	hover.set_corner_radius_all(ScenicTheme.RADIUS_ROW)
	hover.content_margin_left = 14
	hover.content_margin_right = 14
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("focus", ScenicTheme.focus_ring())
	b.add_theme_font_override("font", ScenicTheme.font("medium"))
	b.add_theme_color_override("font_color", ScenicTheme.DIM)
	for k in ["font_hover_color", "font_focus_color", "font_pressed_color"]:
		b.add_theme_color_override(k, ScenicTheme.TEXT)
	return b
