class_name ControlList
extends PanelContainer
## The pill at the top left of the controls lesson (training/control_lesson_ui.gd): "The controls  1 of 7" (green once that one is
## done). A click unfolds the list under it: a row per control with a dot per direction (● held, ○ not yet) or ✓ when done, the
## device the lesson shows ("Using: Joystick", found automatically or your choice) with a Change menu (Automatic, Keyboard,
## Joystick, Captain Pack), and Finish lesson. Picking a control folds it again.

signal picked(id: String)
signal finish
signal choose(what: String)

const WIDTH := 232.0  # unfolded

var rows := {}  # control id -> [Button, mark Label]
var head := Button.new()
var count: Label
var finish_btn: Button
var change: MenuButton
var using: Label
var tag: Label
var _head_row := HBoxContainer.new()
var _arrow := Control.new()
var _body := VBoxContainer.new()


func build(checks: ControlChecks) -> void:
	add_theme_stylebox_override("panel", ScenicTheme.glass(false, ScenicTheme.RADIUS_CARD, 6.0))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	add_child(v)
	_build_head(v)
	_body.add_theme_constant_override("separation", 2)
	_body.custom_minimum_size.x = WIDTH
	_body.visible = false
	v.add_child(_body)
	for c in checks.controls:
		var b := Button.new()
		b.focus_mode = FOCUS_NONE
		b.text = c.name
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.clip_text = true
		b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		b.pressed.connect(func():
			unfold(false)
			picked.emit(c.id))
		var m := Label.new()
		m.mouse_filter = MOUSE_FILTER_IGNORE
		m.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		m.offset_right = -10.0
		m.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		m.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		b.add_child(m)
		_body.add_child(b)
		rows[c.id] = [b, m]
	_build_device()
	finish_btn = ControlCard.pill("Finish lesson")
	finish_btn.pressed.connect(func():
		unfold(false)
		finish.emit())
	_body.add_child(finish_btn)


func _build_head(v: Control) -> void:
	head.focus_mode = FOCUS_NONE
	head.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	head.tooltip_text = "All the controls"
	head.pressed.connect(func(): unfold(not _body.visible))
	for st in [["normal", 0.0], ["hover", 0.1], ["pressed", 0.2]]:
		var s := StyleBoxFlat.new()
		s.bg_color = Color(1, 1, 1, st[1])
		s.set_corner_radius_all(ScenicTheme.RADIUS_ROW)
		head.add_theme_stylebox_override(st[0], s)
	v.add_child(head)
	_head_row.mouse_filter = MOUSE_FILTER_IGNORE
	_head_row.add_theme_constant_override("separation", 8)
	head.add_child(_head_row)
	var title := ControlCard._text(_head_row, ScenicTheme.SIZE_BODY - 1, ScenicTheme.TEXT)
	ScenicTheme.use_font(title, "semibold", ScenicTheme.SIZE_BODY - 1)
	title.text = "The controls"
	count = ControlCard._text(_head_row, ScenicTheme.SIZE_BODY - 1, ScenicTheme.DIM)
	for l: Label in [title, count]:
		l.autowrap_mode = TextServer.AUTOWRAP_OFF
		l.size_flags_vertical = SIZE_SHRINK_CENTER
		l.mouse_filter = MOUSE_FILTER_IGNORE
	_arrow.mouse_filter = MOUSE_FILTER_IGNORE
	_arrow.custom_minimum_size = Vector2(12, 8)
	_arrow.size_flags_vertical = SIZE_SHRINK_CENTER
	_arrow.draw.connect(_draw_arrow)
	_head_row.add_child(_arrow)
	_head_row.minimum_size_changed.connect(_fit_head)  # a Button does not lay out children
	_fit_head()


func _fit_head() -> void:
	var w := _head_row.get_combined_minimum_size().x
	head.custom_minimum_size = Vector2(w + 16.0, 28.0)
	_head_row.position = Vector2(8.0, 0.0)
	_head_row.size = Vector2(w, 28.0)


func _draw_arrow() -> void:
	var y := [6.5, 1.5] if _body.visible else [1.5, 6.5]
	_arrow.draw_polyline(PackedVector2Array([Vector2(1, y[0]), Vector2(6, y[1]), Vector2(11, y[0])]), ScenicTheme.DIM, 2.0, true)


func _build_device() -> void:
	var dev := HBoxContainer.new()
	dev.add_theme_constant_override("separation", 6)
	var pad := MarginContainer.new()  # in line with the rows' text, a little apart from them
	for side in [["left", 10], ["right", 2], ["top", 6], ["bottom", 6]]:
		pad.add_theme_constant_override("margin_" + side[0], side[1])
	_body.add_child(pad)
	pad.add_child(dev)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation", 0)
	dev.add_child(words)
	using = ControlCard._text(words, ScenicTheme.SIZE_HINT, ScenicTheme.TEXT)
	tag = ControlCard._text(words, ScenicTheme.SIZE_LABEL, ScenicTheme.DIM)
	change = MenuButton.new()
	change.text = "Change"
	change.flat = true
	change.focus_mode = FOCUS_NONE
	change.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	change.add_theme_color_override("font_color", ScenicTheme.ACCENT)
	change.size_flags_vertical = SIZE_SHRINK_CENTER
	var menu := change.get_popup()
	for what in ControlDevice.CHOICES:
		menu.add_radio_check_item("Automatic (what is plugged in)" if what == ControlDevice.AUTO else ControlDevice.NAMES[what])
	menu.id_pressed.connect(func(i): choose.emit(ControlDevice.CHOICES[i]))
	dev.add_child(change)


func unfold(on: bool) -> void:
	_body.visible = on
	_arrow.queue_redraw()
	reset_size()


func unfolded() -> bool:
	return _body.visible


## The device line and the menu's tick.
func show_device(device: ControlDevice) -> void:
	using.text = "Using: %s" % device.title()
	tag.text = "found automatically" if device.auto else "your choice"
	var menu := change.get_popup()
	for i in ControlDevice.CHOICES.size():
		var what: String = ControlDevice.CHOICES[i]
		menu.set_item_checked(i, device.auto if what == ControlDevice.AUTO else (not device.auto and device.kind == what))


## The marks: ✓ when done, else a dot per direction (● held, ○ not yet); the current row filled; which one of how many it is.
func refresh(checks: ControlChecks, current: String, compact: bool) -> void:
	for c in checks.controls:
		var b: Button = rows[c.id][0]
		var m: Label = rows[c.id][1]
		var on: bool = c.id == current
		var done := checks.is_tried(c.id)
		var dots := ""
		for p in ControlCard.by_dir(c.parts):
			dots += ("●" if checks.is_tried(c.id, int(p.dir)) else "○") + " "
		m.text = "✓" if done else dots.strip_edges()
		m.add_theme_color_override("font_color", ScenicTheme.ACCENT_INK if on else (ScenicTheme.OK if done else ScenicTheme.DIM))
		for st in [["normal", 1.0 if on else 0.0], ["hover", 1.0 if on else 0.1], ["pressed", 1.0 if on else 0.2]]:
			var s := StyleBoxFlat.new()
			s.bg_color = ScenicTheme.ACCENT if on else Color(1, 1, 1, st[1])
			s.set_corner_radius_all(ScenicTheme.RADIUS_ROW)
			s.content_margin_left = 10.0
			s.content_margin_right = 46.0
			b.add_theme_stylebox_override(st[0], s)
		for k in ["font_color", "font_hover_color", "font_pressed_color"]:
			b.add_theme_color_override(k, ScenicTheme.ACCENT_INK if on else ScenicTheme.TEXT)
		ScenicTheme.use_font(b, "medium", ScenicTheme.SIZE_HINT + (0 if compact else 2))
		if on:
			count.text = "%d of %d" % [checks.controls.find(c) + 1, checks.controls.size()]
			count.add_theme_color_override("font_color", ScenicTheme.OK if done else ScenicTheme.DIM)
	ScenicTheme.style_pill(finish_btn, checks.all_done())


func set_compact(small: bool) -> void:
	for id in rows:
		(rows[id][0] as Button).custom_minimum_size.y = 26.0 if small else 36.0
	finish_btn.custom_minimum_size.y = 30.0 if small else 40.0
	tag.visible = not small
