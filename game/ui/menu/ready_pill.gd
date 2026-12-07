extends VBoxContainer
## The readiness pill of the Free-flight setup (UI plan C, 4.2), top left over the map: "Ready to fly" with a green dot,
## or "2 things to check" with an amber or red triangle (a word and a shape, never colour alone). Clicking it opens the
## list of SetupChecks reasons, problems first; each one jumps to the tab that fixes it (jump). Texts: FlowValues.

signal jump(tab: String)

## SetupChecks step -> the tab that changes it.
const TAB_OF_STEP := {"aircraft": "aircraft", "airport": "where", "weather": "conditions", "route": "where"}

var head: Button
var rows: Array[Button] = []
var _list: VBoxContainer
var _level := "ok"


func _init() -> void:
	add_theme_constant_override("separation", 6)
	head = Button.new()
	head.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	head.add_theme_font_override("font", ScenicTheme.font("medium"))
	for k in ["normal", "hover", "pressed"]:
		var s := ScenicTheme.glass(k != "hover", ScenicTheme.RADIUS_PILL, 16.0)
		head.add_theme_stylebox_override(k, s)
	head.add_theme_stylebox_override("focus", ScenicTheme.focus_ring(ScenicTheme.RADIUS_PILL))
	head.pressed.connect(func(): _list.visible = not _list.visible and not rows.is_empty())
	add_child(head)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 4)
	_list.visible = false
	add_child(_list)


## Show the readiness of this SetupChecks list.
func refresh(list: Array) -> void:
	_level = SetupChecks.worst(list)
	var t := FlowValues.ready_text(list)
	var mark := "●" if _level == "ok" else "▲"
	head.text = "%s  %s" % [mark, "Ready to fly" if _level == "ok" else t[0]]
	var col := ScenicTheme.OK if _level == "ok" else (ScenicTheme.BAD if _level == "bad" else ScenicTheme.WARN)
	for k in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
		head.add_theme_color_override(k, col.lerp(ScenicTheme.TEXT, 0.35))
	head.tooltip_text = t[1]
	for r in rows:
		r.queue_free()
	rows.clear()
	var sorted := list.duplicate()
	sorted.sort_custom(func(a, b): return a.level == "bad" and b.level != "bad")
	for c in sorted:
		var b := Button.new()
		b.text = "▲  %s%s" % ["" if c.level == "bad" else "Note: ", c.text]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_color_override("font_color", ScenicTheme.BAD if c.level == "bad" else ScenicTheme.WARN)
		b.add_theme_stylebox_override("normal", ScenicTheme.glass(false, ScenicTheme.RADIUS_ROW, 12.0))
		b.add_theme_stylebox_override("focus", ScenicTheme.focus_ring())
		var tab: String = TAB_OF_STEP.get(str(c.step), "where")
		b.pressed.connect(func():
			_list.visible = false
			jump.emit(tab))
		_list.add_child(b)
		rows.append(b)
	if rows.is_empty():
		_list.visible = false


func level() -> String:
	return _level


func list_open() -> bool:
	return _list.visible
