class_name ConfirmCard
extends Control
## The question dialog of UI plan C, dialogs option B "Badge header" (chosen 2026-12-08): "Fly anyway?" (FlyConfirm), the
## pause screen's Restart flight, Main menu and Quit game, and built from the same parts (frame, badge, stack_button) the
## renderer restart, live weather and Captain Pack questions. A dim backdrop and one centred glass card: a badge with a line
## icon in the dialog's tone (DialogIcon), the title in condensed type and one sentence, centred; problems (if any) in a
## tinted box; then full-width stacked buttons: the action on top (filled in the tone), Go back under it with its Esc hint.
## Go back has the focus first; Esc = Go back, Enter presses the focused button; Tab and the arrows stay on the buttons,
## and every other key is swallowed so nothing behind reacts.
##   var c := ConfirmCard.ask("Quit libresim?", "The flight ends.", "Quit game", ScenicTheme.BAD, [], "power")
##   add_child(c); c.confirmed / c.cancelled  (the owner frees it)

signal confirmed
signal cancelled
signal extra  # the second answer, when the dialog has one (extra_text)

const WIDTH := 400.0

var title_text := ""
var reason := ""
var lines: Array[String] = []
var action_text := ""
var extra_text := ""  # "" = two buttons; else a button above the action (set before add_child)
var extra_btn: Button
var tone := ScenicTheme.WARN
var icon := "warn"
var title_label: Label
var reason_label: Label
var line_labels: Array[Label] = []
var go_back_btn: Button
var action_btn: Button


static func ask(title_: String, reason_: String, action_: String, tone_ := ScenicTheme.WARN, lines_: Array[String] = [], icon_ := "warn") -> ConfirmCard:
	var c := ConfirmCard.new()
	c.setup(title_, reason_, action_, tone_, lines_, icon_)
	return c


func setup(title_: String, reason_: String, action_: String, tone_ := ScenicTheme.WARN, lines_: Array[String] = [], icon_ := "warn") -> void:
	title_text = title_
	reason = reason_
	action_text = action_
	tone = tone_
	lines = lines_
	icon = icon_


func _ready() -> void:
	var v := frame(self)
	v.add_child(DialogIcon.new(icon, tone))
	title_label = heading(v, title_text)
	reason_label = body(v, reason)
	reason_label.visible = reason != ""
	if not lines.is_empty():
		var box := PanelContainer.new()
		var s := StyleBoxFlat.new()
		s.bg_color = Color(tone, 0.08)
		s.set_corner_radius_all(10)
		s.content_margin_left = 12.0
		s.content_margin_right = 12.0
		s.content_margin_top = 8.0
		s.content_margin_bottom = 8.0
		box.add_theme_stylebox_override("panel", s)
		v.add_child(box)
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 4)
		box.add_child(col)
		for t in lines:
			var l := body(col, "▲  " + t)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			l.add_theme_font_size_override("font_size", ScenicTheme.SIZE_BODY - 1)
			line_labels.append(l)
	if extra_text != "":
		extra_btn = stack_button(v, extra_text, true, ScenicTheme.ACCENT)
		extra_btn.pressed.connect(func(): extra.emit())
	action_btn = stack_button(v, action_text, extra_btn == null, tone)
	action_btn.pressed.connect(func(): confirmed.emit())
	go_back_btn = stack_button(v, "Go back", false, tone, "Esc")
	go_back_btn.pressed.connect(func(): cancelled.emit())
	var all: Array[Button] = [action_btn, go_back_btn]
	if extra_btn != null:
		all.push_front(extra_btn)
	trap_focus(all)
	go_back_btn.grab_focus.call_deferred()
	Motion.appear(self, false)


## The dialog's frame on `host` (a full-window Control): the dim backdrop, the centred card; returns the card's column.
static func frame(host: Control, width := WIDTH) -> VBoxContainer:
	host.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	host.mouse_filter = MOUSE_FILTER_STOP  # what is behind cannot be clicked
	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.02, 0.04, 0.72)
	dim.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	dim.mouse_filter = MOUSE_FILTER_IGNORE
	host.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	center.mouse_filter = MOUSE_FILTER_IGNORE
	host.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(width, 0)
	panel.add_theme_stylebox_override("panel", card_style())
	center.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	panel.add_child(v)
	return v


## The card: glass with a hairline edge, round corners (the badge carries the tone).
static func card_style(_col := Color.TRANSPARENT) -> StyleBoxFlat:
	var s := ScenicTheme.glass(false, ScenicTheme.RADIUS_PANEL, 26.0)
	s.bg_color = Color(ScenicTheme.GLASS_MAP, 0.97)
	s.content_margin_top = 28.0
	s.content_margin_bottom = 22.0
	return s


## The title, centred, in condensed type.
static func heading(parent: Control, text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(WIDTH - 60.0, 0)
	l.add_theme_font_override("font", ScenicTheme.condensed())
	l.add_theme_font_size_override("font_size", 28)
	l.add_theme_color_override("font_color", ScenicTheme.TEXT)
	parent.add_child(l)
	return l


## A centred wrapped sentence.
static func body(parent: Control, text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(WIDTH - 80.0, 0)
	l.add_theme_font_size_override("font_size", ScenicTheme.SIZE_BODY)
	l.add_theme_color_override("font_color", ScenicTheme.DIM)
	parent.add_child(l)
	return l


## A full-width button of the stack: filled in `tone` (the action) or quiet with an accent outline; a key hint (Esc,
## F5 ...) at its right end.
static func stack_button(parent: Control, text: String, primary: bool, tone: Color, hint := "") -> Button:
	var b := Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(0, 46)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size", ScenicTheme.SIZE_BODY)
	var fill := tone if primary else Color(1, 1, 1, 0.06)
	for k in ["normal", "hover", "pressed", "hover_pressed"]:
		var s := StyleBoxFlat.new()
		s.bg_color = fill.lightened(0.08) if k.begins_with("hover") else fill
		s.set_corner_radius_all(12)
		s.border_color = Color(1, 1, 1, 0.22 if k.begins_with("hover") else 0.12)  # a hairline: only the focus ring is accent
		s.set_border_width_all(0 if primary else 1)
		s.content_margin_left = 16.0
		s.content_margin_right = 16.0
		b.add_theme_stylebox_override(k, s)
	b.add_theme_stylebox_override("focus", MenuTheme.focus_box(12, Color.WHITE if primary else MenuTheme.ACCENT))  # white on a filled button
	var ink := ScenicTheme.ACCENT_INK if primary else ScenicTheme.TEXT
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, ink)
	if hint != "":
		var k := Label.new()
		k.text = hint
		k.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		k.offset_right = -16.0
		k.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		k.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		k.mouse_filter = MOUSE_FILTER_IGNORE
		k.add_theme_font_size_override("font_size", ScenicTheme.SIZE_LABEL)
		k.add_theme_color_override("font_color", Color(ink, 0.6))
		b.add_child(k)
	parent.add_child(b)
	return b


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
		b.focus_neighbor_bottom = b.get_path_to(nxt)  # the buttons are stacked: up and down walk them too
		b.focus_neighbor_top = b.get_path_to(prv)


func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_ESCAPE and is_visible_in_tree():
		get_viewport().set_input_as_handled()
		cancelled.emit()


func _unhandled_key_input(_e: InputEvent) -> void:
	if is_visible_in_tree():
		get_viewport().set_input_as_handled()  # keys stay with the dialog: nothing behind it reacts
