class_name RegionRow
extends PanelContainer
## One scenery region in a list: a box with a tick, its name and a line under it, and its size (or a button) at the right. On
## the first start a row can be ticked (`pickable`: the whole row is the control; Space, Enter or a click); in the download
## card and in Options it only shows. Used by SceneryFirstCard and SceneryTab.

signal toggled(on: bool)

var region := ""
var pickable := false
var mark := ""  # "" empty | "on" ticked | "ok" installed | "dl" on its way
var _sub: Label
var _right: Label
var _small: Label
var _bar: ProgressBar
var _row: HBoxContainer
var _tick: Control


func _init(id := "", can_pick := false) -> void:
	region = id
	pickable = can_pick
	custom_minimum_size = Vector2(0, 62)
	size_flags_horizontal = SIZE_EXPAND_FILL
	_row = HBoxContainer.new()
	_row.add_theme_constant_override("separation", 12)
	_row.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_row)
	_tick = Control.new()
	_tick.custom_minimum_size = Vector2(22, 22)
	_tick.size_flags_vertical = SIZE_SHRINK_CENTER
	_tick.mouse_filter = MOUSE_FILTER_IGNORE
	_tick.draw.connect(_draw_tick)
	_row.add_child(_tick)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = SIZE_EXPAND_FILL
	col.size_flags_vertical = SIZE_SHRINK_CENTER
	col.add_theme_constant_override("separation", 1)
	col.mouse_filter = MOUSE_FILTER_IGNORE
	_row.add_child(col)
	var name_l := _label(SceneryRegions.label(id), 16, ScenicTheme.TEXT)
	name_l.add_theme_font_override("font", ScenicTheme.font("medium"))
	col.add_child(name_l)
	_sub = _label(str(SceneryRegions.region(id).get("about", "")), 13, ScenicTheme.DIM)
	_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_sub)
	_bar = ProgressBar.new()
	_bar.show_percentage = false
	_bar.custom_minimum_size = Vector2(0, 6)
	_bar.visible = false
	_bar.mouse_filter = MOUSE_FILTER_IGNORE
	for k in [["background", Color(1, 1, 1, 0.14)], ["fill", ScenicTheme.ACCENT]]:
		_bar.add_theme_stylebox_override(k[0], MenuTheme.box(k[1], 3, Color(0, 0, 0, 0), 0.0))
	col.add_child(_bar)
	var end := VBoxContainer.new()
	end.size_flags_vertical = SIZE_SHRINK_CENTER
	end.add_theme_constant_override("separation", 0)
	end.mouse_filter = MOUSE_FILTER_IGNORE
	_row.add_child(end)
	_right = _label("", 16, ScenicTheme.TEXT)
	_small = _label("", 12, ScenicTheme.FAINT)
	for l in [_right, _small]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		end.add_child(l)
	if pickable:
		focus_mode = FOCUS_ALL
		mouse_default_cursor_shape = CURSOR_POINTING_HAND
		focus_entered.connect(_restyle)
		focus_exited.connect(_restyle)
	_restyle()


func _label(text: String, size_: int, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size_)
	l.add_theme_color_override("font_color", col)
	l.mouse_filter = MOUSE_FILTER_IGNORE
	return l


func set_mark(m: String) -> void:
	mark = m
	_restyle()
	_tick.queue_redraw()


func set_texts(right: String, small := "", sub := "") -> void:
	_right.text = right
	_small.text = small
	_small.visible = small != ""
	if sub != "":
		_sub.text = sub


func sub_text() -> String:
	return _sub.text


func set_part(part: float) -> void:  # below 0: no bar
	_bar.visible = part >= 0.0
	_bar.value = 100.0 * part


func add_button(text: String, what: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(what)
	ScenicTheme.style_pill(b, false)
	b.custom_minimum_size = Vector2(0, 36)
	b.size_flags_vertical = SIZE_SHRINK_CENTER
	_row.add_child(b)
	return b


func _restyle() -> void:
	var lit := mark == "on"
	var s := MenuTheme.box(Color(ScenicTheme.ACCENT, 0.14) if lit else Color(1, 1, 1, 0.05), 12, Color(ScenicTheme.ACCENT, 0.5) if lit else Color(1, 1, 1, 0.1), 12.0)
	if has_focus():
		s.border_color = ScenicTheme.ACCENT
		s.set_border_width_all(ScenicTheme.FOCUS_WIDTH)
	add_theme_stylebox_override("panel", s)


func _draw_tick() -> void:
	var tone: Color = {"on": ScenicTheme.ACCENT, "ok": ScenicTheme.OK, "dl": ScenicTheme.ACCENT}.get(mark, Color(1, 1, 1, 0.4))
	var fill := tone if mark == "on" else Color(tone, 0.18 if mark != "" else 0.0)
	_tick.draw_style_box(MenuTheme.box(fill, 6, tone, 0.0), Rect2(Vector2.ZERO, Vector2(22, 22)))
	var ink := ScenicTheme.ACCENT_INK if mark == "on" else tone
	if mark in ["on", "ok"]:
		_tick.draw_polyline(PackedVector2Array([Vector2(5.5, 11.5), Vector2(9.5, 15.5), Vector2(16.5, 7.0)]), ink, 2.2, true)
	elif mark == "dl":
		_tick.draw_line(Vector2(11, 5), Vector2(11, 15), ink, 2.0, true)
		_tick.draw_polyline(PackedVector2Array([Vector2(6.5, 11), Vector2(11, 15.5), Vector2(15.5, 11)]), ink, 2.0, true)


func _gui_input(e: InputEvent) -> void:
	if not pickable:
		return
	if (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT) or e.is_action_pressed("ui_accept"):
		set_mark("" if mark == "on" else "on")
		toggled.emit(mark == "on")
		accept_event()
