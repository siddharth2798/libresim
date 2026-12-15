class_name ControlCard
extends PanelContainer
## The card of the control being practised (training/control_lesson_ui.gd, along the bottom): two steps along its top ("Hold each
## way for 2 seconds", "Next control, when you are ready"), the control's name and what it does, a chip per direction
## (hold_chip.gd: the key, or the pad's move when a pad is used) that fills while held and ticks itself off, Show me and Next
## control (dimmed and inert until the control is done; Finish lesson on the last open one), "Done." with what the control is
## for, and the chain from key to aircraft (key, cockpit control, part, air, aircraft), whose links light as the control moves.

signal held(dir: int, down: bool)
signal show_me
signal next

var buttons := {}  # dir -> HoldChip
var next_btn: Button
var demo_btn: Button
var links: Array[PanelContainer] = []
var ready_to_go := false
var _stages: HBoxContainer
var _steps: Array[Label] = []
var _dots: Array[Label] = []
var _title: Label
var _keys: HBoxContainer
var _does: Label
var _hint: Label
var _done: PanelContainer
var _done_text: Label
var _tip: Label
var _parts: Array = []
var _lit := -1
var _dir := 0
var _table := {}
var _last := false


func _init() -> void:
	add_theme_stylebox_override("panel", ScenicTheme.glass(false, ScenicTheme.RADIUS_CARD, 18.0))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	add_child(v)
	_stages = HBoxContainer.new()
	var stages := _stages
	stages.add_theme_constant_override("separation", 16)
	v.add_child(stages)
	for i in 2:
		var dot := Label.new()
		dot.custom_minimum_size = Vector2(20, 20)
		dot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		dot.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		ScenicTheme.use_font(dot, "semibold", 11)
		stages.add_child(dot)
		_dots.append(dot)
		_steps.append(_text(stages, ScenicTheme.SIZE_HINT, ScenicTheme.DIM))
		_steps[i].autowrap_mode = TextServer.AUTOWRAP_OFF
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 28)
	v.add_child(top)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 8)
	top.add_child(left)
	_title = ResultCard.headline("", 26)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	left.add_child(_title)
	_does = _text(left, ScenicTheme.SIZE_BODY - 1, ScenicTheme.DIM)
	_keys = HBoxContainer.new()
	_keys.add_theme_constant_override("separation", 10)
	left.add_child(_keys)
	var right := VBoxContainer.new()
	right.alignment = BoxContainer.ALIGNMENT_END
	right.add_theme_constant_override("separation", 8)
	top.add_child(right)
	_hint = _text(right, ScenicTheme.SIZE_HINT, ScenicTheme.DIM)
	_hint.autowrap_mode = TextServer.AUTOWRAP_OFF
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	right.add_child(row)
	demo_btn = pill("Show me")
	demo_btn.tooltip_text = "Space"
	demo_btn.pressed.connect(func(): show_me.emit())
	row.add_child(demo_btn)
	next_btn = pill("Next control →")
	next_btn.tooltip_text = "Enter"
	next_btn.pressed.connect(func(): if ready_to_go: next.emit())
	row.add_child(next_btn)
	_done = PanelContainer.new()
	var ds := StyleBoxFlat.new()
	ds.bg_color = Color(ScenicTheme.OK, 0.12)
	ds.set_corner_radius_all(ScenicTheme.RADIUS_ROW)
	ds.set_content_margin_all(10.0)
	_done.add_theme_stylebox_override("panel", ds)
	_done_text = _text(_done, ScenicTheme.SIZE_BODY - 1, ScenicTheme.TEXT)
	v.add_child(_done)
	_tip = _text(v, ScenicTheme.SIZE_HINT + 1, ScenicTheme.DIM)
	var chain := HBoxContainer.new()
	chain.add_theme_constant_override("separation", 6)
	v.add_child(chain)
	for i in 5:
		links.append(_link(chain))
	set_done(false, false)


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


## `table`: the key bindings; `device`: whose moves the chips show.
func show_control(c: Dictionary, table: Dictionary, device: ControlDevice) -> void:
	_table = table
	_parts = c.parts
	_title.text = c.name
	_does.text = c.does
	_done_text.text = "✓  Done. Used for: %s Keep practising, or go on when you are ready." % c.use
	_tip.text = KeyText.fill(c.tip, table)
	_steps[0].text = "Hold each way for %d seconds" % int(ControlHold.HOLD_S) if _parts.size() > 1 else "Hold it for %d seconds" % int(ControlHold.HOLD_S)
	_steps[1].text = "Next control, when you are ready"
	for ch in _keys.get_children():
		_keys.remove_child(ch)
		ch.queue_free()
	buttons.clear()
	for p in by_dir(_parts):
		var b := HoldChip.new()
		var words := device.words(p)
		if words == "":
			b.set_key(KeyText.of(p.action, table), p.say)
		else:
			b.set_key(device.chip(c), words[0].to_upper() + words.substr(1), true)
		var dir := int(p.dir)
		b.button_down.connect(func(): held.emit(dir, true))
		b.button_up.connect(func(): held.emit(dir, false))
		_keys.add_child(b)
		buttons[dir] = b
	_dir = 0
	set_side(int(_parts[0].dir))


## The "less" side first, as the keys sit on the keyboard (↑ ↓, ← →, − =).
static func by_dir(parts: Array) -> Array:
	var out := parts.duplicate()
	out.sort_custom(func(a, b): return int(a.dir) < int(b.dir))
	return out


## Each chip's hold: `hold` the timers, `done` {dir: true} ticked off, `down` the directions held now.
func show_holds(hold: ControlHold, done: Dictionary, down: Array) -> void:
	for d in buttons:
		(buttons[d] as HoldChip).show_hold(hold.seconds(d), done.has(d), d in down)


## Done: the green line, step 2 current and the filled Next button. `last`: no other control is open (Finish lesson).
func set_done(done: bool, last: bool) -> void:
	_done.visible = done
	_hint.text = "Hold each move for %d seconds." % int(ControlHold.HOLD_S) if not done else ("All done." if last else "Go on when you are ready.")
	for i in 2:
		var now := 1 if done else 0
		_dots[i].text = "✓" if i < now else str(i + 1)
		var s := StyleBoxFlat.new()
		s.bg_color = ScenicTheme.OK if i < now else (ScenicTheme.ACCENT if i == now else Color(1, 1, 1, 0.16))
		s.set_corner_radius_all(10)
		_dots[i].add_theme_stylebox_override("normal", s)
		_dots[i].add_theme_color_override("font_color", ScenicTheme.ACCENT_INK if i <= now else ScenicTheme.TEXT)
		_steps[i].add_theme_color_override("font_color", ScenicTheme.TEXT if i == now else ScenicTheme.DIM)
	next_btn.text = "Finish lesson" if last else "Next control →"
	if done != ready_to_go or last != _last or not next_btn.has_meta("styled"):
		next_btn.set_meta("styled", true)
		ScenicTheme.style_pill(next_btn, done)
		next_btn.mouse_default_cursor_shape = CURSOR_POINTING_HAND if done else CURSOR_ARROW
	ready_to_go = done
	_last = last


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


## A small window drops the two steps (the Next button says where you are), the tip and what it does, and tightens the text.
func set_compact(on: bool) -> void:
	_stages.visible = not on
	_tip.visible = not on
	_does.visible = not on
	for p in links:
		(p.get_child(0) as Label).add_theme_font_size_override("font_size", ScenicTheme.SIZE_LABEL if on else ScenicTheme.SIZE_HINT)
