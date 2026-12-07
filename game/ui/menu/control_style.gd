class_name ControlStyle
extends RefCounted
## The controls inside the pages, UI plan C controls option A "Quiet rows" (chosen 2026-12-08): calm rows with the control
## on the right, thin sliders with a white knob ringed in the accent, a segmented choice as one pill group whose chosen part
## is filled with the accent (dark text on it), text fields and drop-downs as soft rounded boxes that take an accent border
## on focus, and a side rail whose chosen entry has a faint fill and an accent bar on its left. Pure styling: Segmented,
## SwitchRow, MenuTabs and MenuTheme.make() call these; no behaviour changes. The slider knob is one small texture made once.

const FIELD_BG := Color(1, 1, 1, 0.06)
const FIELD_LINE := Color(1, 1, 1, 0.18)
const KNOB := 18

static var _knob: ImageTexture


## The page theme's fields, drop-downs, spin boxes and sliders (MenuTheme.make()).
static func apply_theme(t: Theme) -> void:
	var field := _box(FIELD_BG, 10, FIELD_LINE, 1, 12.0)
	var focused := _box(FIELD_BG, 10, ScenicTheme.ACCENT, ScenicTheme.FOCUS_WIDTH, 12.0)  # the 3-unit focus ring of every control
	for type in ["LineEdit", "SpinBox"]:  # their "focus" stays MenuTheme.focus_box(): the 3-unit accent ring of every control
		t.set_stylebox("normal", type, field)
		t.set_stylebox("read_only", type, _box(Color(1, 1, 1, 0.03), 10, Color(1, 1, 1, 0.08), 1, 12.0))
	t.set_color("caret_color", "LineEdit", ScenicTheme.ACCENT)
	t.set_color("selection_color", "LineEdit", Color(ScenicTheme.ACCENT, 0.35))
	t.set_stylebox("normal", "OptionButton", field)
	t.set_stylebox("hover", "OptionButton", _box(Color(1, 1, 1, 0.10), 10, FIELD_LINE, 1, 12.0))
	t.set_stylebox("pressed", "OptionButton", focused)
	t.set_stylebox("slider", "HSlider", _box(Color(1, 1, 1, 0.14), 2, Color(0, 0, 0, 0), 0, 0.0, 2.0))
	t.set_stylebox("grabber_area", "HSlider", _box(ScenicTheme.ACCENT, 2, Color(0, 0, 0, 0), 0, 0.0, 2.0))
	t.set_stylebox("grabber_area_highlight", "HSlider", _box(ScenicTheme.ACCENT, 2, Color(0, 0, 0, 0), 0, 0.0, 2.0))
	t.set_icon("grabber", "HSlider", knob())
	t.set_icon("grabber_highlight", "HSlider", knob())


## One part of a segmented choice: clear, a faint fill on hover, the accent with dark text when chosen; fully round so
## the parts sit in the group's pill (Segmented draws it).
static func segment(b: Button, pad_x: float) -> void:
	var states := {"normal": Color(0, 0, 0, 0), "hover": Color(1, 1, 1, 0.08), "pressed": ScenicTheme.ACCENT,
		"hover_pressed": ScenicTheme.ACCENT, "disabled": Color(0, 0, 0, 0)}
	for k in states:
		var s := _box(states[k], 999, Color(0, 0, 0, 0), 0, pad_x)
		s.content_margin_top = 6.0
		s.content_margin_bottom = 6.0
		b.add_theme_stylebox_override(k, s)
	for k in ["font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(k, ScenicTheme.ACCENT_INK)
	b.add_theme_color_override("font_color", ScenicTheme.DIM)
	b.add_theme_color_override("font_hover_color", ScenicTheme.TEXT)


## The pill behind a segmented choice's parts.
static func group_box() -> StyleBoxFlat:
	return _box(Color(1, 1, 1, 0.06), 999, Color(1, 1, 1, 0.12), 1, 0.0)


## A side rail's entry: clear; a faint fill on hover; chosen: a faint fill and a 3-unit accent bar on its left.
static func rail_tab(b: Button) -> void:
	var clear := _box(Color(0, 0, 0, 0), 6, Color(0, 0, 0, 0), 0, 16.0)
	var lit := _box(Color(1, 1, 1, 0.05), 6, Color(0, 0, 0, 0), 0, 16.0)
	var on := _box(Color(1, 1, 1, 0.07), 6, ScenicTheme.ACCENT, 0, 13.0)
	on.border_width_left = 3
	b.add_theme_stylebox_override("normal", clear)
	b.add_theme_stylebox_override("hover", lit)
	b.add_theme_stylebox_override("pressed", on)
	b.add_theme_stylebox_override("hover_pressed", on)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT


## The slider knob: a white disc with an accent ring (KNOB px; made once).
static func knob() -> ImageTexture:
	if _knob != null:
		return _knob
	var img := Image.create(KNOB, KNOB, false, Image.FORMAT_RGBA8)
	var c := (KNOB - 1) / 2.0
	for y in KNOB:
		for x in KNOB:
			var d := Vector2(x - c, y - c).length()
			var a := clampf(c + 0.5 - d, 0.0, 1.0)  # soft edge
			var col := ScenicTheme.TEXT if d < c - 3.0 else ScenicTheme.ACCENT
			img.set_pixel(x, y, Color(col, a))
	_knob = ImageTexture.create_from_image(img)
	return _knob


static func _box(bg: Color, radius: int, line: Color, width: int, pad_x: float, pad_y := 4.0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(radius)
	s.border_color = line
	s.set_border_width_all(width)
	s.content_margin_left = pad_x
	s.content_margin_right = pad_x
	s.content_margin_top = pad_y
	s.content_margin_bottom = pad_y
	s.anti_aliasing = true
	return s
