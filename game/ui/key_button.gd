class_name KeyButton
extends Button
## A key drawn as a key cap with what it does beside it ("[↓] Nose up"). It is a button too: holding it with the mouse counts as
## holding the key (the owner listens to button_down / button_up), and `lit` fills the cap while the key is pressed. A Button
## does not lay out children, so its size follows the row inside it. Used by the controls lesson (training/control_card.gd).

const CAP_MIN := 40.0

var lit := false: set = set_lit
var _cap: PanelContainer
var _key: Label
var _say: Label
var _row: HBoxContainer


func _init(key := "", say := "") -> void:
	focus_mode = FOCUS_NONE  # the arrow keys fly the aircraft here, they do not walk the buttons
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	for s in ["normal", "pressed", "disabled", "focus"]:
		add_theme_stylebox_override(s, StyleBoxEmpty.new())
	var hover := StyleBoxFlat.new()
	hover.bg_color = Color(1, 1, 1, 0.09)
	hover.set_corner_radius_all(ScenicTheme.RADIUS_ROW)
	add_theme_stylebox_override("hover", hover)
	_row = HBoxContainer.new()
	_row.mouse_filter = MOUSE_FILTER_IGNORE
	_row.add_theme_constant_override("separation", 9)
	add_child(_row)
	_cap = PanelContainer.new()
	_cap.mouse_filter = MOUSE_FILTER_IGNORE
	_cap.size_flags_vertical = SIZE_SHRINK_CENTER
	_row.add_child(_cap)
	_key = Label.new()
	_key.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ScenicTheme.use_font(_key, "semibold", 17)
	_cap.add_child(_key)
	_say = Label.new()
	_say.size_flags_vertical = SIZE_SHRINK_CENTER
	ScenicTheme.use_font(_say, "medium", ScenicTheme.SIZE_BODY)
	_row.add_child(_say)
	_row.minimum_size_changed.connect(_fit)
	set_key(key, say)
	set_lit(false)


func set_key(key: String, say: String) -> void:
	_key.text = key
	_say.text = say
	_say.visible = say != ""
	_cap.custom_minimum_size = Vector2(CAP_MIN, 36.0)
	_fit()


func key_text() -> String:
	return _key.text


func _fit() -> void:
	custom_minimum_size = _row.get_combined_minimum_size() + Vector2(10.0, 8.0)
	_row.position = Vector2(4.0, 4.0)
	_row.size = custom_minimum_size - Vector2(8.0, 8.0)


func set_lit(on: bool) -> void:
	if on == lit and _cap.has_theme_stylebox_override("panel"):
		return
	lit = on
	var s := StyleBoxFlat.new()
	s.bg_color = ScenicTheme.ACCENT if on else Color(ScenicTheme.ACCENT, 0.0)
	s.border_color = ScenicTheme.ACCENT
	s.set_border_width_all(2)
	s.set_corner_radius_all(8)
	s.content_margin_left = 9.0
	s.content_margin_right = 9.0
	_cap.add_theme_stylebox_override("panel", s)
	_key.add_theme_color_override("font_color", ScenicTheme.ACCENT_INK if on else ScenicTheme.ACCENT)
