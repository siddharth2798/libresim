class_name TrainingHud
extends Control
## Training overlay: the coaching (UserOptions coaching_style, UI plan C 4.6): Subtitles (the default; coach_subtitle.gd:
## one line above the panel, step dots, side cues from the gauges) or the lesson card (steps, current instruction and hint,
## live target gauges: value against target and tolerance); F4 shows or hides the card either way. At the end the result
## card with stars (or, when the lesson cannot be finished any more, the "not completed" card).

signal retry
signal next_lesson
signal to_menu

const ACCENT := Color(0.35, 0.75, 1.0)
const GOOD := Color(0.35, 0.9, 0.45)
const WARN := Color(1.0, 0.72, 0.2)
const BAD := Color(1.0, 0.4, 0.35)
const DIM := Color(0.62, 0.66, 0.72)

var _lesson: Dictionary
var _assist := "full"
var _card: PanelContainer
var _title: Label
var _list: VBoxContainer
var _instr: Label
var _hint: Label
var _gauges_box: VBoxContainer
var _gauges: Array = []
var _cur := 0
var _result: Control  # the result band (ResultBand), or the challenge's docked crash report
var _wrap: Control  # what _clear_result() frees: the band, or the dock
var coach := true  # false in a challenge: no card, no subtitle while flying
var coaching := "Subtitles"  # UserOptions coaching_style, read in setup()
var _sub: CoachSubtitle
var _card_open := false  # F4
var _tick := TickRate.new(30.0)


## One horizontal target gauge: the marker's position within [min, max], the tolerance band
## around the target in green, the marker green inside the band and amber outside.
class BarGauge extends Control:
	var g: Dictionary
	var v := 0.0

	func _init(def: Dictionary) -> void:
		g = def
		custom_minimum_size = Vector2(330, 38)

	func _draw() -> void:
		var f := ThemeDB.fallback_font
		var lo := float(g.min)
		var hi := float(g.max)
		var w := size.x
		var x := func(val: float) -> float: return clampf((val - lo) / (hi - lo), 0.0, 1.0) * w
		draw_string(f, Vector2(0, 14), str(g.label), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.85, 0.88, 0.92))
		var unit: String = g.get("unit", "")
		var txt := ("%.1f" % v if absf(float(g.max) - float(g.min)) <= 12.0 else "%.0f" % v) + (" " + unit if unit != "" else "")
		draw_string(f, Vector2(0, 14), txt, HORIZONTAL_ALIGNMENT_RIGHT, w, 14, Color(1, 1, 1))
		var y := 24.0
		draw_rect(Rect2(0, y, w, 8), Color(1, 1, 1, 0.12))
		var t := float(g.target)
		var tol := float(g.tol)
		draw_rect(Rect2(x.call(t - tol), y, x.call(t + tol) - x.call(t - tol), 8), Color(GOOD, 0.45))
		draw_line(Vector2(x.call(t), y - 3), Vector2(x.call(t), y + 11), Color(1, 1, 1, 0.8), 2.0)
		var ok := absf(v - t) <= tol
		var col := GOOD if ok else (WARN if absf(v - t) <= tol * 2.5 else Color(1.0, 0.35, 0.3))
		var mx: float = x.call(v)
		draw_colored_polygon(PackedVector2Array([Vector2(mx, y + 9), Vector2(mx - 6, y + 20), Vector2(mx + 6, y + 20)]), col)


func setup(lesson: Dictionary, assist: String) -> void:
	_lesson = lesson
	_assist = assist
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	_card = PanelContainer.new()
	var st := Notifications.card_style(ACCENT)
	st.bg_color = Color(0.05, 0.07, 0.1, 0.86)
	_card.add_theme_stylebox_override("panel", st)
	_card.position = Vector2(16, 70)
	_card.custom_minimum_size = Vector2(372, 0)
	_card.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_card)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	_card.add_child(vb)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 14)
	_title.add_theme_color_override("font_color", ACCENT)
	vb.add_child(_title)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 1)
	vb.add_child(_list)
	vb.add_child(HSeparator.new())
	_instr = _label(vb, 18, Color(1, 1, 1))
	_hint = _label(vb, 14, DIM)
	_gauges_box = VBoxContainer.new()
	_gauges_box.add_theme_constant_override("separation", 2)
	vb.add_child(_gauges_box)
	coaching = str(UserOptions.get_v("coaching_style"))
	_sub = CoachSubtitle.new()
	add_child(_sub)
	apply_coaching()


## Card or subtitle, as coaching and F4 say; neither while a result card shows or in a challenge.
func apply_coaching() -> void:
	var card := coach and (coaching == "Card" or _card_open) and _result == null
	_card.visible = card
	_sub.visible = coach and not card and _result == null


func _unhandled_key_input(e: InputEvent) -> void:
	if coach and e.pressed and not e.echo and e.keycode == KEY_F4 and _result == null:
		_card_open = not _card_open
		apply_coaching()


## The side cues and the subtitle's place, at 30 Hz.
func _process(dt: float) -> void:
	if _sub == null or not _sub.visible or _tick.step(dt) <= 0.0:
		return
	_sub.set_cues(_gauges.map(func(bg): return [bg.g, bg.v]))
	_sub.place(get_viewport_rect().size, panel_rects())


## The 2D instrument panel's shown pieces (the "Panel" overlay beside this HUD), as screen rectangles.
func panel_rects() -> Array:
	var out := []
	var overlay := get_parent().get_node_or_null("Panel") if get_parent() != null else null
	if overlay != null and overlay.visible and overlay.get("_pieces") != null:
		for p in overlay._pieces:
			if p[0].visible:
				out.append(p[0].get_global_rect())
	return out


func _label(parent: Control, size_px: int, col: Color) -> Label:
	var l := Label.new()
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(330, 0)
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", col)
	parent.add_child(l)
	return l


func show_step(idx: int) -> void:
	_cur = idx
	var steps: Array = _lesson.steps
	_title.text = "%s  ·  STEP %d OF %d" % [str(_lesson.title).to_upper(), idx + 1, steps.size()]
	_fill_list(idx, false)
	_instr.text = str(steps[idx].text)
	_sub.show_step(idx, steps)
	_tick.due_now()
	_hint.text = str(steps[idx].get("hint", "")) if _assist != "off" else ""
	_hint.visible = _hint.text != ""
	for c in _gauges_box.get_children():
		c.queue_free()
	_gauges.clear()
	if _assist == "full":
		for g in steps[idx].get("gauges", []):
			var bg := BarGauge.new(g)
			_gauges_box.add_child(bg)
			_gauges.append(bg)


## Step list: done ticked, current marked (a cross when the lesson ended on it), the rest open.
func _fill_list(idx: int, ended: bool) -> void:
	for c in _list.get_children():
		c.queue_free()
	var steps: Array = _lesson.steps
	for i in steps.size():
		var l := Label.new()
		l.add_theme_font_size_override("font_size", 14)
		var mark := "✓  " if i < idx else (("✗  " if ended else "▶  ") if i == idx else "○  ")
		l.text = mark + str(steps[i].title)
		l.add_theme_color_override("font_color", GOOD if i < idx else ((BAD if ended else Color(1, 1, 1)) if i == idx else DIM))
		_list.add_child(l)


## A new attempt (F5 / Try again): the lesson card is back and any result card is gone.
func reset() -> void:
	_clear_result()
	apply_coaching()
	_title.add_theme_color_override("font_color", ACCENT)


func _clear_result() -> void:
	if is_instance_valid(_wrap):
		_wrap.queue_free()
	_wrap = null
	_result = null


func update_gauges(snap: Dictionary, s0: Dictionary) -> void:
	for bg in _gauges:
		bg.v = TrainingLogic.value(snap, s0, bg.g.metric)
		bg.queue_redraw()


## The result band along the bottom (ResultBand, UI plan C results "Lower third"); replaces the lesson card.
func _result_panel(accent: Color) -> ResultBand:
	_clear_result()
	_card.visible = false
	_sub.visible = false
	var band := ResultBand.new(accent)
	_result = band
	_wrap = band
	add_child(band)
	band.layout_for(_window())
	Motion.appear(band, false)
	return band


## The window in UI units (tests may pretend another size: ChallengeHud.window_units).
func _window() -> Vector2:
	return get_viewport_rect().size if is_inside_tree() else Vector2(1280, 720)


## Next lesson (when there is one) or Try again filled on top; Try again / Keep flying quiet; Menu as a link.
func _buttons(band: ResultBand, has_next: bool) -> void:
	var items := [["Try again", func(): retry.emit()], ["Keep flying", func(): _clear_result()], ["Menu", func(): to_menu.emit(), "link"]]
	if has_next:
		items.insert(0, ["Next lesson ▶", func(): next_lesson.emit()])
	band.set_actions(items, 0)


## The steps as one row: ✓ done, ✗ where it ended, ○ not reached.
func _steps_row(parent: Control, steps: Array) -> void:
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 14)
	parent.add_child(row)
	for st in steps:
		var l := Label.new()
		l.add_theme_font_size_override("font_size", 14)
		l.text = ["✓  ", "✗  ", "○  "][["done", "current", "todo"].find(st.state)] + str(st.title) + ("   (not completed)" if st.state == "current" else "")
		l.add_theme_color_override("font_color", {"done": GOOD, "current": BAD, "todo": DIM}[st.state])
		row.add_child(l)


func show_result(grade: Dictionary, has_next: bool) -> void:
	var band := _result_panel(GOOD)
	band.eyebrow("Lesson complete")
	band.headline(str(_lesson.title))
	var stars := ResultBand.line(band.left, "★".repeat(grade.stars) + "☆".repeat(3 - grade.stars) + "   %d of 3 stars" % grade.stars, 18, ScenicTheme.DIM)
	stars.add_theme_color_override("font_color", Color(1.0, 0.8, 0.2))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	band.middle.add_child(grid)
	for it in grade.items:
		var value := "—" if is_nan(it.value) else "%.0f %s" % [it.value, str(it.unit).get_slice(" ", 0)]
		grid.add_child(ResultBand.tile(str(it.label), value, ["needs work", "OK", "good"][it.points], [BAD, WARN, GOOD][it.points]))
	_buttons(band, has_next)


## The lesson cannot be finished any more (touched down early, left the approach ...): why, what
## was done, what to work on. `info` is TrainingLogic.abort().
func show_incomplete(info: Dictionary) -> void:
	var band := _result_panel(WARN)
	band.eyebrow("▲ Not completed")
	band.headline(str(info.title), 48)
	ResultBand.line(band.left, str(info.reason), 17)
	_steps_row(band.middle, info.steps)
	var tip := ("To improve: " + str(info.tip) + "\n" if str(info.tip) != "" else "") + str(info.hint)
	ResultBand.line(band.middle, tip, 14, DIM)
	_buttons(band, false)


## Compact ending on the lesson card itself (a crash: the crash card owns the buttons, F5 retries).
func show_ended(info: Dictionary) -> void:
	_title.text = "%s  ·  ENDED" % str(_lesson.title).to_upper()
	_title.add_theme_color_override("font_color", BAD)
	_fill_list(int(info.step), true)
	_instr.text = str(info.reason)
	_hint.text = ("To improve: " + str(info.tip) + "\n" if str(info.tip) != "" else "") + "Press F5 to try the lesson again."
	_hint.visible = true
	for c in _gauges_box.get_children():
		c.queue_free()
	_gauges.clear()
	_card.visible = true  # the ending is told on the card, in either coaching style
	_sub.visible = false
