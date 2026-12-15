class_name DialQuiz
extends PanelContainer
## The dial check at the end of "The dials": a step's "quiz" {items: [dials shown], names: {dial: what it shows}, ask: [{q, a}]},
## with the flight held (lesson_guide.gd). The dials are the aircraft's own, live, each with a number; click one or press its
## number. A wrong one says what it shows, and the question stays; a question counts for the grade when right the first time.

signal finished(first_try_pct: float)

const ANSWER_S := 1.6  # a right answer shows this long

var data: Dictionary
var dial: DialView
var question: Label
var reply: Label
var at := 0
var firsts := 0
var _missed := false
var _wait := 0.0
var _over := false
var _hover := ""
var _right := ""


func _init(quiz: Dictionary, view: DialView) -> void:
	data = quiz
	dial = view
	mouse_filter = MOUSE_FILTER_STOP
	var s := ConfirmCard.card_style()
	s.content_margin_top = 20.0
	s.content_margin_bottom = 18.0
	add_theme_stylebox_override("panel", s)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	add_child(v)
	question = ResultCard.headline("", 28)
	question.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(question)
	dial.mouse_filter = MOUSE_FILTER_STOP
	dial.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	dial.size_flags_horizontal = SIZE_SHRINK_CENTER
	dial.gui_input.connect(_on_dial_input)
	dial.draw.connect(_draw_numbers)
	dial.resized.connect(dial.queue_redraw)
	v.add_child(dial)
	reply = Label.new()
	reply.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	reply.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ScenicTheme.use_font(reply, "medium", 17)
	v.add_child(reply)
	_ask()


func show_dials(_look: String) -> void:
	dial.show_items(data.items, 300.0)


## Centred, but off the map credit at the bottom (more lines of it in a narrow window).
func place(vs: Vector2) -> void:
	var low := vs.y < 560.0
	dial.set_height(clampf(vs.y * (0.4 if low else 0.5), 170.0, 360.0))
	custom_minimum_size.x = minf(dial.custom_minimum_size.x + 60.0, vs.x - 24.0)
	size = get_combined_minimum_size()
	position = ((vs - size) * 0.5).floor()
	position.y = maxf(minf(position.y, vs.y - size.y - (80.0 if low else 44.0)), 6.0)


func _ask() -> void:
	_missed = false
	_right = ""
	question.text = str(data.ask[at].q)
	_say("Click the dial, or press its number.  %d of %d" % [at + 1, data.ask.size()], ScenicTheme.DIM)
	dial.queue_redraw()


func _say(t: String, col: Color) -> void:
	reply.text = t
	reply.add_theme_color_override("font_color", col)


## The pilot points at dial `item`.
func answer(item: String) -> void:
	if item == "" or _wait > 0.0 or _over:
		return
	var shows := str(data.names.get(item, ""))
	if item == str(data.ask[at].a):
		firsts += 0 if _missed else 1
		_right = item
		_wait = ANSWER_S
		_say("✓  Right. It shows %s." % shows, ScenicTheme.OK)
	else:
		_missed = true
		_say("✗  That one shows %s. Try another." % shows, ScenicTheme.WARN)
	dial.queue_redraw()


func key(code: Key) -> bool:
	var n := int(code) - KEY_1 if code >= KEY_1 and code <= KEY_9 else int(code) - KEY_KP_1
	if n < 0 or n >= data.items.size():
		return false
	answer(str(data.items[n]))
	return true


func _process(dt: float) -> void:
	if _wait <= 0.0 or not is_visible_in_tree():
		return
	_wait -= dt
	if _wait > 0.0:
		return
	at += 1
	if at < data.ask.size():
		_ask()
	else:
		_over = true
		finished.emit(100.0 * firsts / data.ask.size())


func _on_dial_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		var h := dial.item_at(e.position)
		if h != _hover:
			_hover = h
			dial.queue_redraw()
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		answer(dial.item_at(e.position))


## The dials' numbers, the dial under the pointer, and a right answer's ring.
func _draw_numbers() -> void:
	var f := ScenicTheme.font("semibold")
	for i in data.items.size():
		var r := dial.rect_of(str(data.items[i]))
		if data.items[i] in [_hover, _right]:
			dial.draw_arc(r.get_center(), r.size.x * 0.5 - 3.0, 0.0, TAU, 48, ScenicTheme.OK if data.items[i] == _right else ScenicTheme.ACCENT, 4.0, true)
		var c := r.position + Vector2(15, 15)
		dial.draw_circle(c, 13.0, ScenicTheme.ACCENT)
		dial.draw_string(f, c + Vector2(-13, 6), str(i + 1), HORIZONTAL_ALIGNMENT_CENTER, 26.0, 17, ScenicTheme.ACCENT_INK)
