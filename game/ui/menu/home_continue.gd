extends PanelContainer
## The home screen's "Continue" card (UI plan C, 4.1), bottom right: what the player can pick up at once. "Fly again" (the
## last Free-flight setup, key R) is the one filled button; "Next lesson: <title>" (key C) is outlined beside it, or
## filled when it is alone. The card hides when there is nothing to continue, so a first-time player sees only the menu.
## For a pilot who is new to flying it says "Start here" and offers lesson 1 until a lesson was flown.
## Texts come from HomeShortcuts; this only shows them.

const WIDTH := 440.0  # UI units at scale 1.0

var fly_btn: Button
var next_btn: Button
var _head: Label
var _title: Label
var _detail: Label
var _k := 1.0


func _init() -> void:
	add_theme_stylebox_override("panel", ScenicTheme.glass(false, ScenicTheme.RADIUS_PANEL, 22.0))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	add_child(v)
	_head = _label("CONTINUE", ScenicTheme.DIM, "semibold")
	v.add_child(_head)
	_title = _label("", ScenicTheme.TEXT, "semibold")
	v.add_child(_title)
	_detail = _label("", ScenicTheme.DIM, "regular")
	v.add_child(_detail)
	var gap := Control.new()
	gap.custom_minimum_size.y = 10
	v.add_child(gap)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	v.add_child(row)
	fly_btn = Button.new()
	fly_btn.tooltip_text = "Start the last flight again, straight away (key R)"
	next_btn = Button.new()
	next_btn.tooltip_text = "Start the next lesson (key C)"
	for b in [fly_btn, next_btn]:
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.clip_text = true
		b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		row.add_child(b)
	visible = false


func _label(text: String, col: Color, weight: String) -> Label:
	var l := Label.new()
	l.text = text
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.add_theme_font_override("font", ScenicTheme.font(weight))
	l.add_theme_color_override("font_color", col)
	return l


## fly: HomeShortcuts.fly_again_info ({} = no saved flight); lesson: HomeShortcuts.next_lesson ({} = none);
## progress: HomeShortcuts.progress_info; first: `lesson` is where a new pilot starts (HomeShortcuts.start_here).
func show_info(fly: Dictionary, lesson: Dictionary, progress: Dictionary, first := false) -> void:
	_head.text = "START HERE" if first and fly.is_empty() else "CONTINUE"
	fly_btn.visible = not fly.is_empty()
	next_btn.visible = not lesson.is_empty()
	fly_btn.text = "Fly again  (R)"
	next_btn.text = "Next lesson: %s  (C)" % lesson.get("title", "") if not lesson.is_empty() else ""
	if first:
		next_btn.text = "Start lesson 1  (C)"
	if not fly.is_empty():
		_title.text = str(fly.get("title", ""))
		_detail.text = str(fly.get("detail", ""))
	elif first:
		_title.text = "Lesson 1 · %s" % lesson.title
		_detail.text = "About %d minutes, with the aircraft held still" % int(lesson.get("minutes", 5))
	elif not lesson.is_empty():
		_title.text = "Training · %s" % progress.get("detail", "")
		_detail.text = "Last flown: %s" % progress.get("title", "")
	ScenicTheme.style_pill(fly_btn, true)
	ScenicTheme.style_pill(next_btn, fly.is_empty())
	visible = fly_btn.visible or next_btn.visible


## Is this button the filled one?
func is_primary(b: Button) -> bool:
	return ScenicTheme.is_filled(b)


func set_scale_k(k: float) -> void:
	_k = k
	custom_minimum_size.x = WIDTH * k
	_head.add_theme_font_size_override("font_size", int(ScenicTheme.SIZE_LABEL * k))
	_title.add_theme_font_size_override("font_size", int(ScenicTheme.SIZE_PANEL_TITLE * k))
	_detail.add_theme_font_size_override("font_size", int(15 * k))
	for b in [fly_btn, next_btn]:
		b.add_theme_font_size_override("font_size", int(16 * k))
		b.custom_minimum_size.y = 46.0 * k
	fly_btn.custom_minimum_size.x = 150.0 * k
	next_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
