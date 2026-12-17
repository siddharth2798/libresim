class_name PresetRow
extends GridContainer
## A row of toggle buttons for presets (weather, time of day, wind). Exactly one can show
## the selected look (the theme's "pressed" style); select("") clears it, for values that
## no longer match any preset. Clicking only emits picked(); the page applies the preset
## and calls select() again, so the highlight always follows the real values.
## Look (UI plan C controls A): the parts of a segmented choice, the chosen one filled with the accent; one row of them
## sits in a pill group, several rows are separate pills.

signal picked(key: String)

var _btns := {}
var _one_row := false


func setup(keys: Array, cols: int) -> PresetRow:
	columns = cols
	_one_row = cols >= keys.size()
	add_theme_constant_override("h_separation", 2 if _one_row else 6)
	add_theme_constant_override("v_separation", 6)
	for k in keys:
		var b := Button.new()
		b.text = str(k)
		b.toggle_mode = true
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		ControlStyle.segment(b, 12.0)
		b.add_theme_stylebox_override("focus", MenuTheme.focus_box(999))
		b.add_theme_font_override("font", MenuTheme.font("medium"))
		if not _one_row:  # separate pills need their own outline
			b.add_theme_stylebox_override("normal", ControlStyle.group_box())
		b.pressed.connect(func(): picked.emit(str(k)))
		add_child(b)
		_btns[str(k)] = b
	return self


func _draw() -> void:
	if _one_row and get_child_count() > 0:
		draw_style_box(ControlStyle.group_box(), Rect2(Vector2.ZERO, size))


## Highlight `key` (and only it); "" or an unknown key highlights nothing.
func select(key: String) -> void:
	for k in _btns:
		(_btns[k] as Button).set_pressed_no_signal(k == key)


## One hover line per preset ({key: text}); keys without one keep none.
func set_tips(tips: Dictionary) -> void:
	for k in _btns:
		(_btns[k] as Button).tooltip_text = str(tips.get(k, ""))


func button(key: String) -> Button:
	return _btns.get(key)


func set_locked(on: bool) -> void:
	for k in _btns:
		var b := _btns[k] as Button
		b.disabled = on
		b.focus_mode = Control.FOCUS_NONE if on else Control.FOCUS_ALL


func selected() -> String:
	for k in _btns:
		if (_btns[k] as Button).button_pressed:
			return k
	return ""
