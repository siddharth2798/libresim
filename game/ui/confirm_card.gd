class_name ConfirmCard
extends Control
## The one confirmation dialog of UI plan C (4.8): "Fly anyway?" (FlyConfirm), and the pause screen's Restart flight,
## Main menu and Quit game. A dim backdrop over the whole screen and one centred glass card: the title (condensed), one
## sentence of reason, optional bullet lines, then Go back (a quiet pill, focused first) and the action (filled, in the
## card's tone). Esc = Go back, Enter presses the focused button; Tab and the arrows stay on the two buttons, and every
## other key is swallowed so nothing behind reacts.
##   var c := ConfirmCard.ask("Quit game?", "The flight is not saved.", "Quit game", ScenicTheme.BAD)
##   add_child(c); c.confirmed / c.cancelled  (the owner frees it)

signal confirmed
signal cancelled

const WIDTH := 520.0

var title_text := ""
var reason := ""
var lines: Array[String] = []
var action_text := ""
var tone := ScenicTheme.WARN
var title_label: Label
var reason_label: Label
var line_labels: Array[Label] = []
var go_back_btn: Button
var action_btn: Button


static func ask(title_: String, reason_: String, action_: String, tone_ := ScenicTheme.WARN, lines_: Array[String] = []) -> ConfirmCard:
	var c := ConfirmCard.new()
	c.setup(title_, reason_, action_, tone_, lines_)
	return c


func setup(title_: String, reason_: String, action_: String, tone_ := ScenicTheme.WARN, lines_: Array[String] = []) -> void:
	title_text = title_
	reason = reason_
	action_text = action_
	tone = tone_
	lines = lines_


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP  # what is behind cannot be clicked
	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.02, 0.04, 0.72)
	dim.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	dim.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	center.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(WIDTH, 0)
	panel.add_theme_stylebox_override("panel", card_style(tone))
	center.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	panel.add_child(v)
	title_label = Label.new()
	title_label.text = title_text
	title_label.add_theme_font_override("font", ScenicTheme.condensed())
	title_label.add_theme_font_size_override("font_size", ScenicTheme.SIZE_BIG - 4)
	title_label.add_theme_color_override("font_color", tone)
	v.add_child(title_label)
	reason_label = _text(v, reason, ScenicTheme.TEXT)
	reason_label.visible = reason != ""
	for t in lines:
		line_labels.append(_text(v, "•  " + t, ScenicTheme.TEXT))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 12)
	v.add_child(row)
	go_back_btn = _button("Go back", false)
	go_back_btn.pressed.connect(func(): cancelled.emit())
	row.add_child(go_back_btn)
	action_btn = _button(action_text, true)
	action_btn.pressed.connect(func(): confirmed.emit())
	row.add_child(action_btn)
	trap_focus([go_back_btn, action_btn])
	go_back_btn.grab_focus.call_deferred()
	Motion.appear(self, false)


## The card's look: glass with a line of the tone along the top (also the result cards', result_card.gd).
static func card_style(col: Color) -> StyleBoxFlat:
	var s := ScenicTheme.glass(false, ScenicTheme.RADIUS_CARD, 26.0)
	s.bg_color = Color(ScenicTheme.GLASS_MAP, 0.97)
	s.border_color = col
	s.border_width_top = 4
	return s


## A wrapped line of text added to `parent`.
func _text(parent: Control, t: String, col: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_color_override("font_color", col)
	l.add_theme_font_size_override("font_size", ScenicTheme.SIZE_BODY + 1)
	parent.add_child(l)
	return l


## Tab, Shift+Tab and the arrow keys cycle through these controls only: the screen behind is dimmed and unclickable, so
## the keyboard must not be able to reach it either (the engine's default order is the whole scene tree).
static func trap_focus(ring: Array[Button]) -> void:
	for i in ring.size():
		var b := ring[i]
		var nxt := ring[(i + 1) % ring.size()]
		var prv := ring[(i - 1 + ring.size()) % ring.size()]
		b.focus_next = b.get_path_to(nxt)
		b.focus_previous = b.get_path_to(prv)
		b.focus_neighbor_right = b.get_path_to(nxt)
		b.focus_neighbor_left = b.get_path_to(prv)
		b.focus_neighbor_top = b.get_path_to(b)
		b.focus_neighbor_bottom = b.get_path_to(b)


func _button(text: String, primary: bool) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(150, 48)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size", ScenicTheme.SIZE_BODY + 2)
	ScenicTheme.style_pill(b, primary, tone)
	return b


func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_ESCAPE and is_visible_in_tree():
		get_viewport().set_input_as_handled()
		cancelled.emit()


func _unhandled_key_input(_e: InputEvent) -> void:
	if is_visible_in_tree():
		get_viewport().set_input_as_handled()  # keys stay with the dialog: nothing behind it reacts
