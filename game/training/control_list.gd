class_name ControlList
extends PanelContainer
## The list of the controls lesson (training/control_lesson_ui.gd, at the left): "N of 7 done" with a bar, the device the lesson
## shows ("Using: Joystick", found automatically or your choice) with a Change menu (Automatic, Keyboard, Joystick, Captain
## Pack), a row per control with a dot per direction held (● held, ○ not yet) or ✓ when done, and Finish lesson.

signal picked(id: String)
signal finish
signal choose(what: String)

var rows := {}  # control id -> [Button, mark Label]
var finish_btn: Button
var change: MenuButton
var progress: Label
var using: Label
var tag: Label
var _bar_fill: ColorRect
var _bar: Control
var _sub: Label
var _share := 0.0


func build(checks: ControlChecks) -> void:
	add_theme_stylebox_override("panel", ScenicTheme.glass(false, ScenicTheme.RADIUS_CARD, 10.0))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	add_child(v)
	var head := ResultCard.headline("The controls", 22)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	v.add_child(head)
	var dev := HBoxContainer.new()
	dev.add_theme_constant_override("separation", 6)
	v.add_child(dev)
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
	progress = ControlCard._text(v, ScenicTheme.SIZE_HINT, ScenicTheme.DIM)
	_bar = Control.new()
	_bar.custom_minimum_size = Vector2(0, 6)
	_bar.resized.connect(_place_bar)
	v.add_child(_bar)
	var back := ColorRect.new()
	back.color = Color(1, 1, 1, 0.15)
	back.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_bar.add_child(back)
	_bar_fill = ColorRect.new()
	_bar_fill.color = ScenicTheme.OK
	_bar.add_child(_bar_fill)
	_sub = ControlCard._text(v, ScenicTheme.SIZE_HINT, ScenicTheme.DIM)
	_sub.text = "Hold each one both ways."
	for c in checks.controls:
		var b := Button.new()
		b.focus_mode = FOCUS_NONE
		b.text = c.name
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.clip_text = true
		b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		b.pressed.connect(func(): picked.emit(c.id))
		var m := Label.new()
		m.mouse_filter = MOUSE_FILTER_IGNORE
		m.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		m.offset_right = -10.0
		m.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		m.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		b.add_child(m)
		v.add_child(b)
		rows[c.id] = [b, m]
	finish_btn = ControlCard.pill("Finish lesson")
	finish_btn.pressed.connect(func(): finish.emit())
	v.add_child(finish_btn)


## The device line and the menu's tick.
func show_device(device: ControlDevice) -> void:
	using.text = "Using: %s" % device.title()
	tag.text = "found automatically" if device.auto else "your choice"
	var menu := change.get_popup()
	for i in ControlDevice.CHOICES.size():
		var what: String = ControlDevice.CHOICES[i]
		menu.set_item_checked(i, device.auto if what == ControlDevice.AUTO else (not device.auto and device.kind == what))


## The marks: ✓ when done, else a dot per direction (● held, ○ not yet); the current row filled; "N of M done" and its bar.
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
	ScenicTheme.style_pill(finish_btn, checks.all_done())
	progress.text = "%d of %d done" % [checks.done_count(), checks.controls.size()]
	_share = float(checks.done_count()) / maxf(checks.controls.size(), 1.0)
	_place_bar()


func bar_share() -> float:
	return _share


func _place_bar() -> void:
	_bar_fill.position = Vector2.ZERO
	_bar_fill.size = Vector2(_bar.size.x * _share, _bar.size.y)


func set_compact(small: bool) -> void:
	for id in rows:
		(rows[id][0] as Button).custom_minimum_size.y = 26.0 if small else 36.0
	finish_btn.custom_minimum_size.y = 30.0 if small else 40.0
	_sub.visible = not small
	tag.visible = not small
