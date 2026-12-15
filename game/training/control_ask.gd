class_name ControlAsk
extends PanelContainer
## The check of one control in the controls lesson (training/control_lesson_ui.gd, along the top): a chip per action (done,
## now, to come), why you would want it, the request in plain words with no key named, the answer to what the pilot moved, and
## a reminder of the key on request. When every action is done: how each went, and where to go next.

signal remind
signal repeat
signal check_next
signal practise_next
signal finish

var request: Label
var answer: Label
var main_btn: Button  # the filled button of the finished check
var _chips: HBoxContainer
var _why: Label
var _hint: Button
var _row: HBoxContainer


func _init() -> void:
	add_theme_stylebox_override("panel", ScenicTheme.glass(false, ScenicTheme.RADIUS_CARD, 22.0))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	add_child(v)
	_chips = HBoxContainer.new()
	_chips.alignment = BoxContainer.ALIGNMENT_CENTER
	_chips.add_theme_constant_override("separation", 8)
	v.add_child(_chips)
	_why = _line(v, ScenicTheme.SIZE_BODY, ScenicTheme.DIM)
	request = ResultCard.headline("", 32)
	request.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(request)
	answer = _line(v, ScenicTheme.SIZE_BODY + 1, ScenicTheme.TEXT)
	_hint = Button.new()
	_hint.flat = true
	_hint.focus_mode = FOCUS_NONE
	_hint.text = "Remind me of the key"
	_hint.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	_hint.size_flags_horizontal = SIZE_SHRINK_CENTER
	_hint.custom_minimum_size = Vector2(0, 32)
	_hint.add_theme_color_override("font_color", ScenicTheme.ACCENT)
	_hint.pressed.connect(func(): remind.emit())
	v.add_child(_hint)
	_row = HBoxContainer.new()
	_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_row.add_theme_constant_override("separation", 8)
	v.add_child(_row)


static func _line(parent: Control, size: int, col: Color) -> Label:
	var l := ControlCard._text(parent, size, col)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


func _fill_chips(c: Dictionary, results: Dictionary, now: int) -> void:
	for ch in _chips.get_children():
		_chips.remove_child(ch)
		ch.queue_free()
	for p in c.parts:
		var ok: bool = results.get(int(p.dir), {}).get("ok", false)
		var cur := int(p.dir) == now and not ok
		var box := PanelContainer.new()
		var s := StyleBoxFlat.new()
		s.bg_color = ScenicTheme.OK if ok else Color(1, 1, 1, 0.0)
		s.border_color = ScenicTheme.OK if ok else (ScenicTheme.ACCENT if cur else ScenicTheme.LINE)
		s.set_border_width_all(2)
		s.set_corner_radius_all(ScenicTheme.RADIUS_PILL)
		s.content_margin_left = 14.0
		s.content_margin_right = 14.0
		s.content_margin_top = 2.0
		s.content_margin_bottom = 2.0
		box.add_theme_stylebox_override("panel", s)
		var l := Label.new()
		l.text = ("✓ " if ok else "") + str(p.say)
		ScenicTheme.use_font(l, "medium", ScenicTheme.SIZE_HINT + 1)
		l.add_theme_color_override("font_color", ScenicTheme.ACCENT_INK if ok else (ScenicTheme.TEXT if cur else ScenicTheme.DIM))
		box.add_child(l)
		_chips.add_child(box)


func show_part(c: Dictionary, p: Dictionary, results: Dictionary) -> void:
	_fill_chips(c, results, int(p.dir))
	_why.text = p.why
	_why.visible = true
	request.text = p.ask
	say("Which control does it?", ScenicTheme.TEXT)
	_hint.visible = true
	_clear_row()


func say(text: String, col: Color) -> void:
	answer.text = text
	answer.add_theme_color_override("font_color", col)


func right(c: Dictionary, results: Dictionary, text: String) -> void:
	_fill_chips(c, results, 0)
	say("✓ Yes. " + text, ScenicTheme.OK)
	_hint.visible = false


func wrong(text: String) -> void:
	say("▲ Not that one. " + text, ScenicTheme.WARN)


## `next`: the next unchecked control, {} when this was the last.
func show_done(c: Dictionary, results: Dictionary, next: Dictionary) -> void:
	_fill_chips(c, results, 0)
	_why.visible = false
	_hint.visible = false
	request.text = "%s: done" % c.name
	var how := []
	for p in c.parts:
		how.append("%s, %s" % [p.say, ControlChecks.how(results.get(int(p.dir), {}))])
	say(". ".join(how) + ".", ScenicTheme.TEXT)
	_clear_row()
	_add("Repeat", func(): repeat.emit())
	if next.is_empty():
		main_btn = _add("See how you did", func(): finish.emit())
	else:
		_add("Check the %s" % next.short, func(): check_next.emit())
		main_btn = _add("Practise the %s" % next.short, func(): practise_next.emit())
	ScenicTheme.style_pill(main_btn, true)


func _clear_row() -> void:
	main_btn = null
	for b in _row.get_children():
		_row.remove_child(b)
		b.queue_free()


func _add(text: String, fn: Callable) -> Button:
	var b := ControlCard.pill(text)
	b.pressed.connect(fn)
	_row.add_child(b)
	return b
