class_name HoldChip
extends Button
## One direction of a control in the controls lesson's bar (training/control_card.gd): its key cap (or the pad's part, "STICK") and
## the move in words. A fill grows behind it as it is held, with "Keep holding" under the words; a tick when done. Holding it with
## the mouse counts as holding the key (the owner listens to button_down / button_up). A Button does not lay out children, so its
## size follows the row inside it, and it keeps that size whatever it says. Text and styles change only when what they show did.

const HEIGHT := 56.0
const HOLDING := "Keep holding"
const STAYS := "Leave it there"

var stays := false  # a lever of a pad: it is moved and left there, not held
var _fill: ColorRect
var _cap: PanelContainer
var _key: Label
var _say: Label
var _sub: Label
var _row: HBoxContainer
var _shown := Vector3(-1.0, -1.0, -1.0)  # seconds (fiftieths), done, lit: what is drawn now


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
	_key.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_cap.add_child(_key)
	var words := VBoxContainer.new()
	words.mouse_filter = MOUSE_FILTER_IGNORE
	words.add_theme_constant_override("separation", 0)
	words.size_flags_vertical = SIZE_SHRINK_CENTER
	words.custom_minimum_size.x = ScenicTheme.font("regular").get_string_size(STAYS, HORIZONTAL_ALIGNMENT_LEFT, -1, ScenicTheme.SIZE_HINT).x + 4.0
	_row.add_child(words)
	_say = Label.new()
	ScenicTheme.use_font(_say, "medium", ScenicTheme.SIZE_BODY)
	_say.add_theme_color_override("font_color", ScenicTheme.TEXT)
	words.add_child(_say)
	_sub = Label.new()
	ScenicTheme.use_font(_sub, "regular", ScenicTheme.SIZE_HINT)
	_sub.visible = false
	words.add_child(_sub)
	_row.minimum_size_changed.connect(_fit)
	resized.connect(_place_fill)


## `key`: the key's name, or the pad's part in capitals (`small` then); `say`: the move.
func set_key(key: String, say: String, small := false) -> void:
	_key.text = key
	_say.text = say
	ScenicTheme.use_font(_key, "semibold", 11 if small else 20)
	_cap.custom_minimum_size = Vector2(38.0, 38.0)
	_shown = Vector3(-1.0, -1.0, -1.0)
	show_hold(0.0, false, false)
	_fit()


func key_text() -> String:
	return _key.text


func say_text() -> String:
	return _say.text


## The small line under the move, "" while there is none.
func sub_text() -> String:
	return _sub.text if _sub.visible else ""


## `seconds` held now, `done` ticked off, `lit` pressed now (by any device).
func show_hold(seconds: float, done: bool, lit: bool) -> void:
	var now := Vector3(floorf(minf(seconds, ControlHold.HOLD_S) * 50.0 + 0.001), float(done), float(lit))
	if now == _shown:
		return
	var restyle := now.y != _shown.y or now.z != _shown.z or (now.x > 0.0) != (_shown.x > 0.0)
	_shown = now
	_place_fill()
	if restyle:
		_restyle(done, lit, seconds > 0.0)


func _restyle(done: bool, lit: bool, holding: bool) -> void:
	_sub.visible = done or holding
	_sub.text = "✓ Done" if done else (STAYS if stays else HOLDING)
	_sub.add_theme_color_override("font_color", ScenicTheme.OK if done else ScenicTheme.TEXT)
	_fill.color = Color(ScenicTheme.OK, 0.18) if done else Color(ScenicTheme.ACCENT, 0.38)
	var s := StyleBoxFlat.new()
	s.bg_color = Color(1, 1, 1, 0.08)
	s.border_color = ScenicTheme.OK if done else (ScenicTheme.ACCENT if lit or holding else Color(1, 1, 1, 0.25))
	s.set_border_width_all(2 if lit or holding else 1)
	s.set_corner_radius_all(ScenicTheme.RADIUS_ROW)
	for st in ["normal", "hover", "pressed"]:
		add_theme_stylebox_override(st, s)
	var c := StyleBoxFlat.new()
	c.bg_color = ScenicTheme.ACCENT if lit else (ScenicTheme.OK if done else ScenicTheme.TEXT)
	c.set_corner_radius_all(8)
	c.content_margin_left = 8.0
	c.content_margin_right = 8.0
	_cap.add_theme_stylebox_override("panel", c)
	_key.add_theme_color_override("font_color", ScenicTheme.ACCENT_INK)


## How far the fill has grown, 0..1.
func fill_share() -> float:
	return 1.0 if _shown.y > 0.0 else clampf(_shown.x / 50.0 / ControlHold.HOLD_S, 0.0, 1.0)


func _place_fill() -> void:
	_fill.position = Vector2.ZERO
	_fill.size = Vector2(size.x * fill_share(), size.y)


func _fit() -> void:
	var w := _row.get_combined_minimum_size().x
	custom_minimum_size = Vector2(w + 22.0, HEIGHT)
	_row.position = Vector2(9.0, 0.0)
	_row.size = Vector2(w, HEIGHT)
	_place_fill()
