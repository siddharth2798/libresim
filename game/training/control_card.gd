class_name ControlCard
extends PanelContainer
## The card of the control being practised (training/control_lesson_ui.gd, along the bottom): its keys as key caps that can be
## held with the mouse, Show me and Check, what it does and what it is for, and the chain from key to aircraft (key, cockpit
## control, part, air, aircraft), whose links light one after another as the control moves.

signal held(dir: int, down: bool)
signal show_me
signal check

var buttons := {}  # dir -> KeyButton
var check_btn: Button
var demo_btn: Button
var links: Array[PanelContainer] = []
var _title: Label
var _keys: HBoxContainer
var _stick: Label
var _does: Label
var _use: Label
var _tip: Label
var _facts: HBoxContainer
var _parts: Array = []
var _lit := -1
var _dir := 0
var _table := {}


func _init() -> void:
	add_theme_stylebox_override("panel", ScenicTheme.glass(false, ScenicTheme.RADIUS_CARD, 18.0))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	add_child(v)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 28)
	v.add_child(top)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 6)
	top.add_child(left)
	_title = ResultCard.headline("", 26)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	left.add_child(_title)
	_keys = HBoxContainer.new()
	_keys.add_theme_constant_override("separation", 10)
	left.add_child(_keys)
	_stick = _text(left, ScenicTheme.SIZE_HINT, ScenicTheme.DIM)
	_stick.autowrap_mode = TextServer.AUTOWRAP_OFF
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	left.add_child(row)
	demo_btn = pill("Show me")
	demo_btn.tooltip_text = "Space"
	demo_btn.pressed.connect(func(): show_me.emit())
	row.add_child(demo_btn)
	check_btn = pill("Check")
	check_btn.tooltip_text = "Enter"
	check_btn.pressed.connect(func(): check.emit())
	row.add_child(check_btn)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 6)
	top.add_child(right)
	_facts = HBoxContainer.new()
	_facts.add_theme_constant_override("separation", 24)
	right.add_child(_facts)
	_does = _fact("What it does")
	_use = _fact("What it is for")
	_tip = _text(right, ScenicTheme.SIZE_HINT + 1, ScenicTheme.DIM)
	var chain := HBoxContainer.new()
	chain.add_theme_constant_override("separation", 6)
	v.add_child(chain)
	for i in 5:
		links.append(_link(chain))


static func pill(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 40)
	b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size", ScenicTheme.SIZE_BODY - 1)
	ScenicTheme.style_pill(b, false)
	return b


static func _text(parent: Control, size: int, col: Color) -> Label:
	var l := Label.new()
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ScenicTheme.use_font(l, "regular", size)
	l.add_theme_color_override("font_color", col)
	parent.add_child(l)
	return l


func _fact(head: String) -> Label:
	var v := VBoxContainer.new()
	v.size_flags_horizontal = SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 1)
	_facts.add_child(v)
	var h := Label.new()
	h.text = head
	ScenicTheme.use_font(h, "medium", ScenicTheme.SIZE_HINT)
	h.add_theme_color_override("font_color", ScenicTheme.ACCENT)
	v.add_child(h)
	return _text(v, ScenicTheme.SIZE_BODY - 1, ScenicTheme.TEXT)


func _link(parent: Control) -> PanelContainer:
	var p := PanelContainer.new()
	p.size_flags_horizontal = SIZE_EXPAND_FILL
	p.custom_minimum_size = Vector2(0, 36)
	var l := _text(p, ScenicTheme.SIZE_HINT, ScenicTheme.DIM)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	parent.add_child(p)
	return p


## `table`: the key bindings; `stick`: a joystick or gamepad is connected, so its words show too.
func show_control(c: Dictionary, table: Dictionary, stick: bool) -> void:
	_table = table
	_parts = c.parts
	_title.text = c.name
	_does.text = c.does
	_use.text = c.use
	_tip.text = KeyText.fill(c.tip, table)
	check_btn.text = "Check the %s" % c.short
	for ch in _keys.get_children():
		_keys.remove_child(ch)
		ch.queue_free()
	buttons.clear()
	var words := []
	for p in _by_dir():
		var b := KeyButton.new(KeyText.of(p.action, table), p.say)
		var dir := int(p.dir)
		b.button_down.connect(func(): held.emit(dir, true))
		b.button_up.connect(func(): held.emit(dir, false))
		_keys.add_child(b)
		buttons[dir] = b
		if p.has("stick"):
			words.append(str(p.stick))
	_stick.visible = stick and not words.is_empty()
	_stick.text = "On your stick or pad: %s" % ", ".join(words)
	_dir = 0
	set_side(int(_parts[0].dir))


## The "less" side first, as the keys sit on the keyboard (↑ ↓, ← →, − =).
func _by_dir() -> Array:
	return by_dir(_parts)


static func by_dir(parts: Array) -> Array:
	var out := parts.duplicate()
	out.sort_custom(func(a, b): return int(a.dir) < int(b.dir))
	return out


## The chain of one direction of the control.
func set_side(dir: int) -> void:
	if dir == _dir:
		return
	_dir = dir
	for p in _parts:
		if int(p.dir) == dir:
			for i in links.size():
				(links[i].get_child(0) as Label).text = KeyText.fill(p.chain[i], _table)
	_lit = -1
	set_lit(0)


## Light the first `n` links; the last one (what the aircraft does) in the part's colour.
func set_lit(n: int) -> void:
	if n == _lit:
		return
	_lit = n
	for i in links.size():
		var on := i < n
		var s := StyleBoxFlat.new()
		s.bg_color = (ControlFx.PART if i == links.size() - 1 else ScenicTheme.ACCENT) if on else Color(1, 1, 1, 0.09)
		s.set_corner_radius_all(7)
		s.content_margin_left = 10.0
		s.content_margin_right = 10.0
		s.content_margin_top = 4.0
		s.content_margin_bottom = 4.0
		links[i].add_theme_stylebox_override("panel", s)
		(links[i].get_child(0) as Label).add_theme_color_override("font_color", ScenicTheme.ACCENT_INK if on else ScenicTheme.DIM)


func set_pressed_dir(dir: int) -> void:
	for d in buttons:
		(buttons[d] as KeyButton).lit = d == dir


## Check is the filled button once the control was tried both ways.
func set_ready(tried: bool, checked: bool) -> void:
	var want := tried and not checked
	if check_btn.get_meta("filled", not want) != want:
		check_btn.set_meta("filled", want)
		ScenicTheme.style_pill(check_btn, want)


## A small window drops the tip and tightens the text.
func set_compact(on: bool) -> void:
	_tip.visible = not on
	for l in [_does, _use]:
		l.add_theme_font_size_override("font_size", ScenicTheme.SIZE_HINT if on else ScenicTheme.SIZE_BODY - 1)
	for p in links:
		(p.get_child(0) as Label).add_theme_font_size_override("font_size", ScenicTheme.SIZE_LABEL if on else ScenicTheme.SIZE_HINT)
