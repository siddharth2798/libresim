class_name ControlCard
extends PanelContainer
## The slim bar of the control being practised (training/control_lesson_ui.gd, bottom centre). While practising: a chip per
## direction (hold_chip.gd: the key, or the pad's move when a pad is used) that fills while held, Show me and Skip. When the last
## direction is held: a tick, what the control is for, Why? and Next. Why? opens the chain from the input to the aircraft (input,
## cockpit control, part, air, aircraft), whose links light as the control moves, and a tip. A control picked again after it was
## done keeps its chips (ticked), so it can be practised, with Next still lit.

signal held(dir: int, down: bool)
signal show_me
signal next  # Next, Skip or Finish lesson: the lesson knows where that leads

const WHY_W := 760.0  # the widest the chain gets (UI units)
const LEVERS := ["throttle", "levers", "flaps_lever"]  # pad parts that stay where they are put

var buttons := {}  # dir -> HoldChip
var next_btn: Button
var demo_btn: Button
var why_btn: Button
var links: Array[PanelContainer] = []
var ready_to_go := false
var _keys: HBoxContainer
var _done: HBoxContainer
var _use: Label
var _why: VBoxContainer
var _tip: Label
var _parts: Array = []
var _lit := -1
var _dir := 0
var _table := {}
var _device: ControlDevice
var _fresh := true  # just taken up: the next set_done() says whether it was done before
var _again := false  # it was: practising it again


func _init() -> void:
	add_theme_stylebox_override("panel", ScenicTheme.glass(false, ScenicTheme.RADIUS_CARD, 12.0))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	add_child(v)
	_why = VBoxContainer.new()  # above the buttons: opening it grows the bar upward and Why? stays under the mouse
	_why.add_theme_constant_override("separation", 8)
	_why.visible = false
	v.add_child(_why)
	var chain := HBoxContainer.new()
	chain.add_theme_constant_override("separation", 6)
	_why.add_child(chain)
	for i in 5:
		links.append(_link(chain))
	_tip = _text(_why, ScenicTheme.SIZE_HINT + 1, ScenicTheme.DIM)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	v.add_child(row)
	_keys = HBoxContainer.new()
	_keys.add_theme_constant_override("separation", 10)
	row.add_child(_keys)
	_done = HBoxContainer.new()
	_done.custom_minimum_size.y = HoldChip.HEIGHT  # the bar keeps its height when the chips go
	_done.add_theme_constant_override("separation", 12)
	row.add_child(_done)
	var tick := _text(_done, 22, ScenicTheme.OK)
	tick.text = "✓"
	_use = _text(_done, ScenicTheme.SIZE_BODY, ScenicTheme.TEXT)
	for l: Label in [tick, _use]:
		l.autowrap_mode = TextServer.AUTOWRAP_OFF
		l.size_flags_vertical = SIZE_SHRINK_CENTER
	demo_btn = _button(row, "Show me", "Space")
	demo_btn.pressed.connect(func(): show_me.emit())
	why_btn = _button(row, "Why?", "How it works")
	why_btn.pressed.connect(func(): open_why(not _why.visible))
	next_btn = _button(row, "Skip", "")
	next_btn.pressed.connect(func(): next.emit())


static func _button(row: Control, text: String, tip: String) -> Button:
	var b := pill(text)
	b.tooltip_text = tip
	b.size_flags_vertical = SIZE_SHRINK_CENTER
	row.add_child(b)
	return b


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


func _link(parent: Control) -> PanelContainer:
	var p := PanelContainer.new()
	p.size_flags_horizontal = SIZE_EXPAND_FILL
	p.custom_minimum_size = Vector2(0, 36)
	var l := _text(p, ScenicTheme.SIZE_HINT, ScenicTheme.DIM)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	parent.add_child(p)
	return p


## A control is taken up (again): chips first, Why? closed.
func begin() -> void:
	_fresh = true
	open_why(false)


## `table`: the key bindings; `device`: whose moves the chips show.
func show_control(c: Dictionary, table: Dictionary, device: ControlDevice) -> void:
	_let_go()
	_table = table
	_device = device
	_parts = c.parts
	_use.text = c.use
	_tip.text = KeyText.fill(c.tip, table)
	for ch in _keys.get_children():
		_keys.remove_child(ch)
		ch.queue_free()
	buttons.clear()
	for p in by_dir(_parts):
		var b := HoldChip.new()
		b.stays = device.part_of(c) in LEVERS
		if device.words(p) == "":
			b.set_key(KeyText.of(p.action, table), p.say)
		else:
			b.set_key(device.chip(c), _pad_words(p), true)
		var dir := int(p.dir)
		b.button_down.connect(func(): held.emit(dir, true))
		b.button_up.connect(func(): held.emit(dir, false))
		_keys.add_child(b)
		buttons[dir] = b
	_dir = 0
	set_side(int(_parts[0].dir))


## The pad's move with a capital, "" on the keyboard.
func _pad_words(p: Dictionary) -> String:
	var words := _device.words(p)
	return words if words == "" else words[0].to_upper() + words.substr(1)


## The "less" side first, as the keys sit on the keyboard (↑ ↓, ← →, − =).
static func by_dir(parts: Array) -> Array:
	var out := parts.duplicate()
	out.sort_custom(func(a, b): return int(a.dir) < int(b.dir))
	return out


## Each chip's hold: `hold` the timers, `done` {dir: true} ticked off, `down` the directions held now.
func show_holds(hold: ControlHold, done: Dictionary, down: Array) -> void:
	for d in buttons:
		(buttons[d] as HoldChip).show_hold(hold.seconds(d), done.has(d), d in down)


## `done`: every direction was held. `next_name`: the next open control in a word, "" when no other one is open.
func set_done(done: bool, next_name: String) -> void:
	if _fresh:
		_fresh = false
		_again = done
	var line := done and not _again
	if line and _keys.visible:
		_let_go()
	_keys.visible = not line
	demo_btn.visible = not line
	_done.visible = line
	why_btn.visible = done
	next_btn.text = "Skip" if not done else ("Finish lesson" if next_name == "" else "Next: %s →" % next_name)
	next_btn.tooltip_text = "Enter" if done else "Leave this one for later"
	if done != ready_to_go or not next_btn.has_meta("styled"):
		next_btn.set_meta("styled", true)
		ScenicTheme.style_pill(next_btn, done)
	ready_to_go = done


func shows_use() -> bool:
	return _done.visible


## A chip that disappears under a pressed mouse never says button_up: let go for it, or the control stays held.
func _let_go() -> void:
	for d in buttons:
		if (buttons[d] as HoldChip).is_pressed():
			held.emit(d, false)


func open_why(on: bool) -> void:
	_why.visible = on


func why_open() -> bool:
	return _why.visible


## The chain of one direction of the control.
func set_side(dir: int) -> void:
	if dir == _dir:
		return
	_dir = dir
	for p in _parts:
		if int(p.dir) == dir:
			for i in links.size():
				(links[i].get_child(0) as Label).text = KeyText.fill(p.chain[i], _table)
			if _pad_words(p) != "":
				(links[0].get_child(0) as Label).text = _pad_words(p)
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


## `room`: the widest the bar may be. The chain's text wraps inside it.
func set_room(room: float) -> void:
	_why.custom_minimum_size.x = minf(room - 24.0, WHY_W)
