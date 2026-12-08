class_name ChallengeHud
extends TrainingHud
## Challenge overlay. While flying it shows nothing of its own: no clock, no step card (the base class's lesson card stays
## hidden). The only things on screen are a small goal toast when the flight starts (show_intro, gone after INTRO_LIFE s) and,
## at the end, the result card (ChallengeCard, docs/USAGE.md "Leaderboard and result card"): the score out of 1000 with the stars,
## each scored part, the last attempts and the leaderboard (show_score), or why the run ended with no score (show_incomplete);
## Try again, Full leaderboard (opens LeaderboardOverlay over the card) and Menu.
## After a crash (show_ended) the crash card owns the bottom, so the report is a narrow card docked at the top left: No score,
## and that the flight goes in the logbook but not on the leaderboard.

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


## `s`: ChallengeScore.score() merged with save_best() and TrainingSession's same_weather: {total, stars, items, time, best, new_best,
## prev_best, attempts, bests, same_weather}. The card reads every pilot's scores once, here (core/leaderboard.gd).
func show_score(s: Dictionary) -> void:
	var aircraft := str(Session.setup.get("aircraft", AircraftDef.DEFAULT_ID))
	var card := _card_view()
	card.show_complete(ChallengeCardData.build(_lesson, s, aircraft, Pilots.store, Pilots.current_id()))
	card.leaderboard.connect(_open_leaderboard.bind(aircraft))


## The run cannot be finished any more (touched down short, left the approach, a landing gear failed ...). `info` is
## TrainingLogic.abort() plus `time`.
func show_incomplete(info: Dictionary) -> void:
	_card_view().show_incomplete(str(_lesson.title), info)


## A fresh result card over the flight (it replaces any earlier result); Try again and Menu go through this HUD's signals.
func _card_view() -> ChallengeCard:
	_clear_result()
	_card.visible = false
	_sub.visible = false
	var c := ChallengeCard.new()
	c.window_units = window_units
	_result = c
	_wrap = c
	add_child(c)
	c.retry.connect(func(): retry.emit())
	c.to_menu.connect(func(): to_menu.emit())
	Motion.appear(c, false)
	return c


## Full leaderboard: the page over the card, this challenge and aircraft chosen; Back returns to the card.
func _open_leaderboard(aircraft: String) -> void:
	if get_node_or_null("LeaderboardOverlay") == null:
		var ov := LeaderboardOverlay.open(self, str(_lesson.get("id", "")), aircraft)
		ov.closed.connect(func(): if _result is ChallengeCard: (_result as ChallengeCard).focus_leaderboard())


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
	var eyebrow := ResultBand.line(vb, "CRASHED", 12, BAD)
	eyebrow.custom_minimum_size.x = DOCK_W
	var title := ResultCard.headline(str(_lesson.get("title", info.title)), 22)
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
	ResultBand.line(col, "No score", 30, DIM)
	ResultBand.line(col, str(info.reason), 16)
	var tip := str(info.get("tip", ""))
	ResultBand.line(col, ("To improve: " + tip + "\n" if tip != "" else "") + "A crashed flight does not count for the leaderboard, but it goes in your logbook. Press F5 to try the challenge again.", 14, DIM)
	_goal(col)
	_steps(col, info.steps)
	ResultBand.line(col, "%s flown" % ChallengeReport.clock(float(info.get("time", 0.0))), 15, DIM)
	scroll.custom_minimum_size.y = scroll_height(col.get_combined_minimum_size().y, _window().y)
	_refit.call_deferred(scroll, col)


## Wrapped text has its height only once the card has a width: measure again after the first layout so the card is not taller than its text.
func _refit(scroll: ScrollContainer, col: Control) -> void:
	if is_instance_valid(scroll) and is_instance_valid(col):
		scroll.custom_minimum_size.y = scroll_height(col.get_combined_minimum_size().y, _window().y)
		(scroll.get_parent().get_parent() as Control).reset_size()


func _goal(parent: Control) -> void:
	ResultBand.line(parent, str(_lesson.get("goal", _lesson.get("summary", ""))), 14, DIM)


## The steps one under another (ChallengeReport.step_line: ✓ done, ✗ not completed, ○ not reached).
func _steps(parent: Control, steps: Array) -> void:
	var row := VBoxContainer.new()
	row.add_theme_constant_override("separation", 2)
	parent.add_child(row)
	for st in steps:
		var l := Label.new()
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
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
