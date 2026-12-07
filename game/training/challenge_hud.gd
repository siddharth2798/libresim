class_name ChallengeHud
extends TrainingHud
## Challenge overlay. While flying it shows nothing of its own: no clock, no step card (the base class's lesson card stays
## hidden). The only things on screen are a small goal toast when the flight starts (show_intro, gone after INTRO_LIFE s) and,
## at the end, the report on the result band along the bottom (ResultBand, UI plan C results "Lower third"): the score out
## of 1000 with the stars, the best and the time flown on the left; the goal, each scored part as a bar and the steps (done /
## not done) in the middle (show_score), or why the run ended (show_incomplete); Try again, Keep flying, Menu on the right.
## After a crash (show_ended) the crash card owns the bottom, so the report is a narrow card docked at the top left. On a
## narrow window (UI scale 200 % of a small one) the band's columns stack and its middle scrolls.

const INTRO_LIFE := 10.0
const INTRO_KEY := "challenge_goal"
const DOCK_W := 290.0  # the docked crash report at the left
const FIXED_H := 170.0  # UI units the docked report needs besides its scrolling middle: title, margins, a gap to the edge

var window_units := Vector2.ZERO  # tests and screenshots: pretend the window is this big (UI units); zero = the real one


func setup(lesson: Dictionary, _assist: String) -> void:
	coach = false  # no card and no subtitle while flying (apply_coaching hides both)
	super.setup(lesson, "off")


## A challenge has no step card: the run's steps only show in the report.
func show_step(_idx: int) -> void:
	pass


func reset() -> void:
	super.reset()  # coach is false: the card and the subtitle stay hidden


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
	var band := _result_panel(ACCENT)
	band.eyebrow("Challenge · %s" % _lesson.title)
	band.headline("%d" % int(s.total), 96)
	var stars := ResultBand.line(band.left, "★".repeat(int(s.stars)) + "☆".repeat(3 - int(s.stars)) + "   out of 1000", 18)
	stars.add_theme_color_override("font_color", Color(1.0, 0.8, 0.2))
	var best := ResultBand.line(band.left, "New best!" if bool(s.get("new_best", false)) else "Best: %d" % int(s.get("best", 0)), 15)
	best.add_theme_color_override("font_color", GOOD if bool(s.get("new_best", false)) else DIM)
	ResultBand.line(band.left, "%s flown" % ChallengeReport.clock(float(s.get("time", 0.0))), 15, DIM)
	_goal(band.middle)
	for it in s.items:
		var f := float(it.frac)
		var value := "—" if is_nan(it.value) else "%s %s" % [_num(float(it.value)), it.unit]
		band.middle.add_child(ResultBand.bar_row("%s · %s" % [it.label, value], "%d %%" % roundi(f * 100.0), f,
			GOOD if f >= 0.95 else (WARN if f > 0.0 else BAD)))
	_steps(band.middle, ChallengeReport.all_done(_lesson))
	_buttons(band, false)


## The run cannot be finished any more (touched down short, left the approach, a landing gear failed ...). `info` is
## TrainingLogic.abort() plus `time`.
func show_incomplete(info: Dictionary) -> void:
	var band := _result_panel(WARN)
	band.eyebrow("▲ Challenge · %s" % _lesson.title)
	band.headline(str(info.title), 48)
	ResultBand.line(band.left, str(info.reason), 17)
	ResultBand.line(band.left, "%s flown" % ChallengeReport.clock(float(info.get("time", 0.0))), 15, DIM)
	_goal(band.middle)
	_steps(band.middle, info.steps)
	var tip := str(info.get("tip", ""))
	var text := ("To improve: " + tip + "\n" if tip != "" else "") + str(info.get("hint", ""))
	if text.strip_edges() != "":
		ResultBand.line(band.middle, text, 14, DIM)
	_buttons(band, false)


## A crash: the crash card owns the bottom and the buttons, so this report is a narrow card docked at the top left and
## says F5 tries again.
func show_ended(info: Dictionary) -> void:
	_clear_result()
	_card.visible = false
	_sub.visible = false
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", ResultCard.style(BAD))
	p.position = Vector2(16, 70)
	p.mouse_filter = MOUSE_FILTER_IGNORE
	_result = p
	_wrap = p
	add_child(p)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	p.add_child(vb)
	var title := ResultCard.headline(str(info.title), 22)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.custom_minimum_size = Vector2(DOCK_W, 0)
	vb.add_child(title)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(scroll)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	col.custom_minimum_size = Vector2(DOCK_W, 0)
	scroll.add_child(col)
	ResultBand.line(col, str(info.reason), 16)
	var tip := str(info.get("tip", ""))
	ResultBand.line(col, ("To improve: " + tip + "\n" if tip != "" else "") + "Press F5 to try the challenge again.", 14, DIM)
	_goal(col)
	_steps(col, info.steps, true)
	ResultBand.line(col, "%s flown" % ChallengeReport.clock(float(info.get("time", 0.0))), 15, DIM)
	scroll.custom_minimum_size.y = scroll_height(col.get_combined_minimum_size().y, _window().y)


func _goal(parent: Control) -> void:
	ResultBand.line(parent, str(_lesson.get("goal", _lesson.get("summary", ""))), 14, DIM)


## The steps (ChallengeReport.step_line: ✓ done, ✗ not completed, ○ not reached): in a row, or one under another (`stacked`).
func _steps(parent: Control, steps: Array, stacked := false) -> void:
	var row: Container = VBoxContainer.new() if stacked else HFlowContainer.new()
	row.add_theme_constant_override("h_separation" if not stacked else "separation", 14 if not stacked else 2)
	parent.add_child(row)
	for st in steps:
		var l := Label.new()
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if stacked else TextServer.AUTOWRAP_OFF
		l.add_theme_font_size_override("font_size", 14)
		l.text = ChallengeReport.step_line(st)
		l.add_theme_color_override("font_color", {"done": GOOD, "current": BAD}.get(str(st.state), DIM))
		row.add_child(l)


## Three columns when the window is wide enough (ResultBand.WIDE_W).
static func is_wide(window_w: float) -> bool:
	return ResultBand.is_wide(window_w)


## Height of the docked report's scrolling middle: all of it, or what the window leaves when that is less (never under 120).
static func scroll_height(content_h: float, window_h: float) -> float:
	return minf(content_h, maxf(window_h - FIXED_H, 120.0))


## The window in UI units (it already counts the UI scale; 1280 x 720 at 100 % of a 720p window).
func _window() -> Vector2:
	if window_units != Vector2.ZERO:
		return window_units
	return get_viewport_rect().size if is_inside_tree() else Vector2(1280, 720)


static func _num(v: float) -> String:
	return "%.1f" % v if absf(v) < 10.0 else "%.0f" % v
