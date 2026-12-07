class_name ChallengeHud
extends TrainingHud
## Challenge overlay. While flying it shows nothing of its own: no clock, no step card (the base class's lesson card stays
## hidden). The only things on screen are a small goal toast when the flight starts (show_intro, gone after INTRO_LIFE s) and,
## at the end, the report card: the goal, the steps (done / not done), the time flown and the outcome. The outcome is the score
## out of 1000 with the stars, each scored item and the best (show_score), or why the run ended (show_incomplete, and show_ended
## after a crash). Two columns when the window is wide, one when it is narrow; the middle scrolls when it is taller than the
## window (UI scale 200 % of a small window), the buttons never scroll away.

const INTRO_LIFE := 10.0
const INTRO_KEY := "challenge_goal"
const WIDE_PX := 860.0  # UI units needed for two columns
const COL_W := 340.0
const DOCK_W := 290.0  # the narrow crash report at the left: clear of the centred crash card (380 to 900 at 1280 wide)
const FIXED_H := 170.0  # UI units the card needs besides the scrolling middle: title, buttons, margins, a gap to the window edge

var _col_w := COL_W
var window_units := Vector2.ZERO  # tests and screenshots: pretend the window is this big (UI units); zero = the real one


func setup(lesson: Dictionary, _assist: String) -> void:
	super.setup(lesson, "off")
	_card.visible = false


## A challenge has no step card: the run's steps only show in the report.
func show_step(_idx: int) -> void:
	pass


func reset() -> void:
	super.reset()
	_card.visible = false


## The goal, once, when the flight starts: a small toast in the notification stack that fades.
func show_intro() -> void:
	var n := get_tree().get_first_node_in_group("notifications") as Notifications if is_inside_tree() else null
	if n == null:
		return
	if n.has(INTRO_KEY):
		n.touch(INTRO_KEY, INTRO_LIFE)
		return
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Notifications.card_style(ACCENT))
	p.mouse_filter = MOUSE_FILTER_IGNORE
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 2)
	p.add_child(vb)
	var t := Label.new()
	t.text = "CHALLENGE  ·  %s" % str(_lesson.title).to_upper()
	t.add_theme_font_size_override("font_size", 14)
	t.add_theme_color_override("font_color", ACCENT)
	vb.add_child(t)
	var g := _label(vb, 17, Color(1, 1, 1))
	g.text = str(_lesson.get("goal", _lesson.get("summary", "")))
	g.custom_minimum_size = Vector2(412, 0)
	n.adopt(p, INTRO_LIFE, INTRO_KEY)


## `s`: ChallengeScore.score() merged with save_best(): {total, stars, items, best, new_best, attempts, time}.
func show_score(s: Dictionary) -> void:
	var r := _report(GOOD, "%s complete" % _lesson.title, ChallengeReport.all_done(_lesson), float(s.get("time", 0.0)))
	var vb: VBoxContainer = r.outcome
	var total := Label.new()
	total.text = "%d" % int(s.total)
	total.add_theme_font_size_override("font_size", 52)
	total.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(total)
	var stars := Label.new()
	stars.text = "★".repeat(int(s.stars)) + "☆".repeat(3 - int(s.stars))
	stars.add_theme_font_size_override("font_size", 30)
	stars.add_theme_color_override("font_color", Color(1.0, 0.8, 0.2))
	stars.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(stars)
	var best := Label.new()
	best.text = "New best!" if bool(s.get("new_best", false)) else "Best: %d" % int(s.get("best", 0))
	best.add_theme_color_override("font_color", GOOD if bool(s.get("new_best", false)) else DIM)
	best.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(best)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 18)
	vb.add_child(grid)
	for it in s.items:
		var a := Label.new()
		a.text = str(it.label)
		grid.add_child(a)
		var b := Label.new()
		b.text = "—" if is_nan(it.value) else ("%s %s" % [_num(float(it.value)), it.unit])
		b.add_theme_color_override("font_color", DIM)
		grid.add_child(b)
		var c := Label.new()
		var f := float(it.frac)
		c.text = "%d %%" % roundi(f * 100.0)
		c.add_theme_color_override("font_color", GOOD if f >= 0.95 else (WARN if f > 0.0 else BAD))
		grid.add_child(c)
	_buttons(r.vb, false)


## The run cannot be finished any more (touched down short, left the approach, a landing gear failed ...). `info` is
## TrainingLogic.abort() plus `time`.
func show_incomplete(info: Dictionary) -> void:
	var r := _report(WARN, str(info.title), info.steps, float(info.get("time", 0.0)))
	_why(r.outcome, info, "")
	_buttons(r.vb, false)


## A crash: the crash card owns the buttons, so this report sits on the left, narrow, and says F5 tries again.
func show_ended(info: Dictionary) -> void:
	var r := _report(BAD, str(info.title), info.steps, float(info.get("time", 0.0)), false)
	_why(r.outcome, info, "Press F5 to try the challenge again.")
	_result.position = Vector2(16, 70)
	_wrap.remove_child(_result)
	_wrap.queue_free()
	_wrap = _result  # _clear_result() frees it with the rest
	add_child(_result)


func _why(vb: VBoxContainer, info: Dictionary, last: String) -> void:
	var why := _label(vb, 18, Color(1, 1, 1))
	why.custom_minimum_size = Vector2(_col_w, 0)
	why.text = str(info.reason)
	var tip := str(info.get("tip", ""))
	var text := ("To improve: " + tip + "\n" if tip != "" else "") + (str(info.get("hint", "")) if last == "" else last)
	if text != "":
		var l := _label(vb, 14, DIM)
		l.custom_minimum_size = Vector2(_col_w, 0)
		l.text = text


## The report card shell: title, then the scrolling middle (outcome column | goal, steps, time), then the buttons' place.
## Returns {vb: the card's VBox (add the buttons to it), outcome: the VBox to fill with the outcome}.
func _report(accent: Color, title: String, steps: Array, time_s: float, centred := true) -> Dictionary:
	var vb := _result_panel(accent)
	_title_label(vb, title)
	if not centred:  # the narrow card: a smaller, wrapping title
		var tl := vb.get_child(vb.get_child_count() - 1) as Label
		tl.add_theme_font_size_override("font_size", 20)
		tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tl.custom_minimum_size = Vector2(DOCK_W, 0)
	var wide := centred and is_wide(_window().x)
	_col_w = COL_W if centred else DOCK_W
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(scroll)
	var body := BoxContainer.new()
	body.vertical = not wide
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 14)
	scroll.add_child(body)
	var outcome := VBoxContainer.new()
	outcome.add_theme_constant_override("separation", 8)
	outcome.custom_minimum_size = Vector2(_col_w, 0)
	body.add_child(outcome)
	body.add_child(VSeparator.new() if wide else HSeparator.new())
	body.add_child(_task_column(steps, time_s))
	_fit(scroll, body)
	return {"vb": vb, "outcome": outcome}


## Goal, steps with done / not done, time flown.
func _task_column(steps: Array, time_s: float) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	col.custom_minimum_size = Vector2(_col_w, 0)
	_head(col, "GOAL")
	var goal := _label(col, 16, Color(1, 1, 1))
	goal.custom_minimum_size = Vector2(_col_w, 0)
	goal.text = str(_lesson.get("goal", _lesson.get("summary", "")))
	_head(col, "STEPS")
	for st in steps:
		var l := Label.new()
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(_col_w, 0)
		l.add_theme_font_size_override("font_size", 14)
		l.text = ChallengeReport.step_line(st)
		l.add_theme_color_override("font_color", {"done": GOOD, "current": BAD}.get(str(st.state), DIM))
		col.add_child(l)
	_head(col, "TIME")
	var t := Label.new()
	t.text = "%s flown" % ChallengeReport.clock(time_s)
	t.add_theme_font_size_override("font_size", 16)
	col.add_child(t)
	return col


func _head(parent: Control, text: String) -> void:
	var h := Label.new()
	h.text = text
	h.add_theme_font_size_override("font_size", 12)
	h.add_theme_color_override("font_color", ACCENT)
	parent.add_child(h)


## ScrollContainer has no height of its own: it gets the middle's height, or what is left of the window when that is more.
## Two passes, because wrapped labels only know their height once laid out.
func _fit(scroll: ScrollContainer, body: Control, passes := 2) -> void:
	if passes > 0 and is_inside_tree():  # a connection to this node ends with it (an await would resume after it is freed)
		get_tree().process_frame.connect(_fit_pass.bind(scroll, body, passes), CONNECT_ONE_SHOT)


func _fit_pass(scroll: ScrollContainer, body: Control, passes: int) -> void:
	if not is_instance_valid(scroll) or not is_instance_valid(body):
		return
	scroll.custom_minimum_size.y = scroll_height(body.get_combined_minimum_size().y, _window().y)
	_fit(scroll, body, passes - 1)


## Two columns when the window (UI units) is wide enough.
static func is_wide(window_w: float) -> bool:
	return window_w >= WIDE_PX


## Height of the scrolling middle: all of the content, or what the window leaves when that is less (never under 120).
static func scroll_height(content_h: float, window_h: float) -> float:
	return minf(content_h, maxf(window_h - FIXED_H, 120.0))


## The window in UI units (it already counts the UI scale; 1280 x 720 at 100 % of a 720p window).
func _window() -> Vector2:
	if window_units != Vector2.ZERO:
		return window_units
	return get_viewport_rect().size if is_inside_tree() else Vector2(1280, 720)


static func _num(v: float) -> String:
	return "%.1f" % v if absf(v) < 10.0 else "%.0f" % v
