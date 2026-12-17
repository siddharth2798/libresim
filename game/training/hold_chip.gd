class_name HoldChip
extends Button
## One direction of a control in the controls lesson's card (training/control_card.gd): its key cap (or the pad's part, "STICK"),
## the move in words, and under it "Hold 2 s", "Holding… 1.2 s" or "✓ Held", with a fill growing behind as it is held. Holding
## it with the mouse counts as holding the key (the owner listens to button_down / button_up). A Button does not lay out
## children, so its size follows the row inside it. Text and styles change only when what they show changed.

var _fill: ColorRect
var _cap: PanelContainer
var _key: Label
var _say: Label
var _sub: Label
var _row: HBoxContainer
var _shown := Vector3(-1.0, -1.0, -1.0)  # seconds (tenths), done, lit: what is drawn now


func _init() -> void:
	focus_mode = FOCUS_NONE  # the arrow keys fly the aircraft here, they do not walk the buttons
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	clip_contents = true
	for s in ["normal", "hover", "pressed", "disabled", "focus"]:
		add_theme_stylebox_override(s, StyleBoxEmpty.new())
	_fill = ColorRect.new()
	_fill.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_fill)
	_row = HBoxContainer.new()
	_row.mouse_filter = MOUSE_FILTER_IGNORE
	_row.add_theme_constant_override("separation", 10)
	add_child(_row)
	_cap = PanelContainer.new()
	_cap.mouse_filter = MOUSE_FILTER_IGNORE
	_cap.size_flags_vertical = SIZE_SHRINK_CENTER
	_row.add_child(_cap)
	_key = Label.new()
	_key.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cap.add_child(_key)
	var words := VBoxContainer.new()
	words.mouse_filter = MOUSE_FILTER_IGNORE
	words.add_theme_constant_override("separation", 0)
	words.size_flags_vertical = SIZE_SHRINK_CENTER
	_row.add_child(words)
	_say = Label.new()
	ScenicTheme.use_font(_say, "medium", ScenicTheme.SIZE_BODY - 1)
	words.add_child(_say)
	_sub = Label.new()
	ScenicTheme.use_font(_sub, "regular", ScenicTheme.SIZE_HINT)
	words.add_child(_sub)
	_row.minimum_size_changed.connect(_fit)
	resized.connect(_place_fill)


## `key`: the key's name, or the pad's part in capitals (`small` then); `say`: the move.
func set_key(key: String, say: String, small := false) -> void:
	_key.text = key
	_say.text = say
	ScenicTheme.use_font(_key, "semibold", 11 if small else 16)
	_cap.custom_minimum_size = Vector2(30.0, 30.0)
	_shown = Vector3(-1.0, -1.0, -1.0)
	show_hold(0.0, false, false)
	_fit()


func key_text() -> String:
	return _key.text


func say_text() -> String:
	return _say.text


func sub_text() -> String:
	return _sub.text


## `seconds` held now, `done` ticked off, `lit` pressed now (by any device). Redraws only on a change of a tenth of a second.
func show_hold(seconds: float, done: bool, lit: bool) -> void:
	var now := Vector3(floorf(seconds * 10.0 + 0.001), float(done), float(lit))
	if now == _shown:
		return
	_shown = now
	_sub.text = "✓ Held" if done else ("Holding… %.1f s" % (now.x / 10.0) if seconds > 0.0 else "Hold %d s" % int(ControlHold.HOLD_S))
	_sub.add_theme_color_override("font_color", ScenicTheme.OK if done else (ScenicTheme.TEXT if seconds > 0.0 else ScenicTheme.DIM))
	_say.add_theme_color_override("font_color", ScenicTheme.TEXT)
	_fill.color = Color(ScenicTheme.OK, 0.18) if done else Color(ScenicTheme.ACCENT, 0.28)
	_place_fill()
	var s := StyleBoxFlat.new()
	s.bg_color = Color(1, 1, 1, 0.05)
	s.border_color = ScenicTheme.OK if done else (ScenicTheme.ACCENT if lit or seconds > 0.0 else Color(1, 1, 1, 0.25))
	s.set_border_width_all(1)
	s.set_corner_radius_all(ScenicTheme.RADIUS_ROW)
	add_theme_stylebox_override("normal", s)
	add_theme_stylebox_override("hover", s)
	add_theme_stylebox_override("pressed", s)
	var c := StyleBoxFlat.new()
	c.bg_color = ScenicTheme.ACCENT if lit or done else Color(ScenicTheme.ACCENT, 0.0)
	c.border_color = ScenicTheme.ACCENT
	c.set_border_width_all(2)
	c.set_corner_radius_all(7)
	c.content_margin_left = 7.0
	c.content_margin_right = 7.0
	_cap.add_theme_stylebox_override("panel", c)
	_key.add_theme_color_override("font_color", ScenicTheme.ACCENT_INK if lit or done else ScenicTheme.ACCENT)


## How far the fill has grown, 0..1.
func fill_share() -> float:
	return 1.0 if _shown.y > 0.0 else clampf(_shown.x / 10.0 / ControlHold.HOLD_S, 0.0, 1.0)


func _place_fill() -> void:
	_fill.position = Vector2.ZERO
	_fill.size = Vector2(size.x * fill_share(), size.y)


func _fit() -> void:
	custom_minimum_size = _row.get_combined_minimum_size() + Vector2(26.0, 14.0)
	_row.position = Vector2(10.0, 7.0)
	_row.size = custom_minimum_size - Vector2(26.0, 14.0)
	_place_fill()
