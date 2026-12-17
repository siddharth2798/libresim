class_name StepCard
extends Control
## A question card (ConfirmCard's frame and buttons) that goes through steps: each step rebuilds the card with begin(), head(),
## add() and finish(); a download step has bar() and only its bar and two small lines change while it runs. Esc presses
## the step's quiet answer (the button added with esc). Used by UpdateCard and the scenery cards (SceneryStep).

var buttons: Array[Button] = []
var _esc: Button
var _bar: ProgressBar
var _left_l: Label
var _right_l: Label


func begin(width := 460.0) -> VBoxContainer:
	for c in get_children():
		c.queue_free()
	buttons.clear()
	_esc = null
	_bar = null
	return ConfirmCard.frame(self, width)


## The buttons are in: Tab stays on them, the first has the focus. A step without buttons just takes the focus away.
func finish() -> void:
	if buttons.is_empty():
		if is_inside_tree():
			get_viewport().gui_release_focus()
		return
	ring(buttons)
	buttons[0].grab_focus.call_deferred()


## Tab and the arrows walk these controls only, round and round (ConfirmCard.trap_focus for any control).
static func ring(list: Array) -> void:
	for i in list.size():
		var c: Control = list[i]
		var nxt := c.get_path_to(list[(i + 1) % list.size()])
		var prv := c.get_path_to(list[(i - 1 + list.size()) % list.size()])
		c.focus_next = nxt
		c.focus_previous = prv
		c.focus_neighbor_bottom = nxt
		c.focus_neighbor_right = nxt
		c.focus_neighbor_top = prv
		c.focus_neighbor_left = prv


func head(v: VBoxContainer, icon: String, title: String, text := "", tone := ScenicTheme.ACCENT) -> void:
	v.add_child(DialogIcon.new(icon, tone))
	ConfirmCard.heading(v, title)
	if text != "":
		body(v, text)


func body(v: VBoxContainer, text: String) -> Label:
	var l := ConfirmCard.body(v, text)
	l.custom_minimum_size.x = 400.0
	return l


## A faint box with left-aligned text in it.
func box(v: VBoxContainer, text: String) -> Label:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", MenuTheme.box(Color(1, 1, 1, 0.05), 10))
	v.add_child(p)
	var l := ConfirmCard.body(p, text)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	l.add_theme_font_size_override("font_size", ScenicTheme.SIZE_BODY - 1)
	return l


func add(v: BoxContainer, text: String, primary: bool, what: Callable, esc := false) -> Button:
	var b := ConfirmCard.stack_button(v, text, primary, ScenicTheme.ACCENT, "Esc" if esc else "")
	b.pressed.connect(what)
	buttons.append(b)
	if esc:
		_esc = b
	return b


func bar(v: VBoxContainer, tone := ScenicTheme.ACCENT) -> void:
	_bar = ProgressBar.new()
	_bar.show_percentage = false
	_bar.custom_minimum_size = Vector2(0, 8)
	for k in [["background", Color(1, 1, 1, 0.14)], ["fill", tone]]:
		var s := StyleBoxFlat.new()
		s.bg_color = k[1]
		s.set_corner_radius_all(4)
		_bar.add_theme_stylebox_override(k[0], s)
	v.add_child(_bar)
	var row := HBoxContainer.new()
	v.add_child(row)
	_left_l = ConfirmCard.body(row, "")
	_right_l = ConfirmCard.body(row, "")
	for l in [_left_l, _right_l]:
		l.custom_minimum_size.x = 0
		l.size_flags_horizontal = SIZE_EXPAND_FILL
		l.add_theme_font_size_override("font_size", 14)
	_left_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_right_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT


func set_bar(part: float, left: String, right: String) -> void:
	if _bar != null:
		_bar.value = 100.0 * part
		_left_l.text = left
		_right_l.text = right


## "214 of 682 MB · 12.4 MB/s" of a running download; "Connecting…" while nothing comes in (pure, tested).
static func flow_text(done: int, total: int, per_s: float) -> String:
	var speed := UpdateFeed.speed_text(per_s)
	return UpdateFeed.part_text(done, total) + " · " + (speed if speed != "" else "Connecting…")


## The same with the time left, for a line of its own (pure, tested).
static func flow_line(done: int, total: int, per_s: float) -> String:
	var left := left_text(total - done, per_s)
	return flow_text(done, total, per_s) + (" · " + left if left != "" else "")


## "about 3 min left" for `rest` bytes; "" while nothing comes in (pure, tested).
static func left_text(rest: int, per_s: float) -> String:
	if per_s < 1000.0:
		return ""
	var t := rest / per_s
	return "less than a minute left" if t < 60.0 else "about %d min left" % roundi(t / 60.0)


func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_ESCAPE and is_visible_in_tree():
		get_viewport().set_input_as_handled()
		if _esc != null:
			_esc.pressed.emit()


func _unhandled_key_input(_e: InputEvent) -> void:
	if is_visible_in_tree():
		get_viewport().set_input_as_handled()
