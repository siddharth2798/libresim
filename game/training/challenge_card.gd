class_name ChallengeCard
extends Control
## The result card of a challenge (docs/USAGE.md "Leaderboard and result card"): one centred glass card over the dimmed flight,
## drawn by challenge_hud.gd. Three states:
##   show_complete(d)    a new personal best (ChallengeCardData kind "best"): the score, stars, each scored part as a bar, the last
##                       five attempts as bars, and the leaderboard top five with the gap to the next pilot; or landed, not a
##                       best (kind "landed"): the points below the best, the weakest part and the rank that stays
##   show_incomplete(i)  not completed: no score, the steps with check / cross, why it ended (TrainingLogic.abort())
## A crash is not a card of this class: the crash screen owns the bottom and the buttons (challenge_hud.gd docks a small report).
## Buttons: Try again, Full leaderboard (a new best only) and Menu; they emit retry, leaderboard and to_menu. There is no way to save or
## share the card: it stays on the screen. Two columns from ResultBand.WIDE_W; narrower, one column and the card scrolls.

signal retry
signal leaderboard
signal to_menu

const WIDE_CARD_W := 1120.0
const SMALL_CARD_W := 560.0
const MARGIN_X := 40.0
const MARGIN_Y := 24.0

var state := ""  # "best" | "landed" | "incomplete"
var window_units := Vector2.ZERO  # tests and screenshots: pretend the window is this big (UI units); zero = the real one
var buttons: Array[Button] = []
var body: BoxContainer
var right: Control  # the leaderboard column of a new best
var _scroll: ScrollContainer
var _panel: PanelContainer
var _width := SMALL_CARD_W


func _init() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.04, 0.06, 0.62)
	dim.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	dim.mouse_filter = MOUSE_FILTER_STOP  # the flight behind is not clicked through
	add_child(dim)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	add_child(_scroll)
	_panel = PanelContainer.new()
	_panel.size_flags_horizontal = SIZE_EXPAND_FILL
	_scroll.add_child(_panel)
	resized.connect(_place)
	_panel.minimum_size_changed.connect(_place)


func _window() -> Vector2:
	if window_units != Vector2.ZERO:
		return window_units
	return get_viewport_rect().size if is_inside_tree() else Vector2(1280, 720)


func is_wide() -> bool:
	return ResultBand.is_wide(_window().x)


## Centre the card; it scrolls when the window is smaller than it.
func _place() -> void:
	var win := _window()
	var w := maxf(minf(_width, win.x - (2.0 * MARGIN_X if is_wide() else 24.0)), 280.0)
	_panel.custom_minimum_size.x = w
	var h := minf(_panel.get_combined_minimum_size().y, win.y - 2.0 * MARGIN_Y)
	_scroll.size = Vector2(w, h)
	_scroll.position = ((win - _scroll.size) * 0.5).floor()
	if right != null:
		right.custom_minimum_size.x = clampf(w * 0.4, 320.0, 460.0) if is_wide() else 0.0


func _frame(border: Color, width: float) -> void:
	_width = width
	var sb := ScenicTheme.glass(false, 16, 32.0 if is_wide() else 20.0)
	sb.bg_color = Color(10.0 / 255.0, 14.0 / 255.0, 20.0 / 255.0, 0.94)
	sb.border_color = border
	_panel.add_theme_stylebox_override("panel", sb)


func _finish() -> void:
	_place()
	_place.call_deferred()
	if not buttons.is_empty():
		_focus_first.call_deferred()


## Try again has the focus, but the card opens at its top (the score first); follow_focus would have scrolled down to the buttons.
func _focus_first() -> void:
	buttons[0].grab_focus()
	_scroll.scroll_vertical = 0


## The leaderboard page was closed: the focus goes back to its button.
func focus_leaderboard() -> void:
	if state == "best" and buttons.size() > 1:
		buttons[1].grab_focus()


func _text(parent: Control, text: String, size: int, col: Color, weight := "regular") -> Label:
	var l := LeaderboardRows.label(text, size, col, weight)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 100.0
	parent.add_child(l)
	return l


## The score with "/ 1000" and the stars; `big` is the score's size.
func _score_row(parent: Control, d: Dictionary, big: int, star_size: int) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	parent.add_child(h)
	var n := LeaderboardRows.label(str(d.total), big, ScenicTheme.ACCENT, "semibold")
	h.add_child(n)
	var of := LeaderboardRows.label("/ 1000", 18 if big > 70 else 16, ScenicTheme.FAINT)
	of.size_flags_vertical = SIZE_SHRINK_END
	of.add_theme_constant_override("line_spacing", 0)
	h.add_child(of)
	var st := LeaderboardRows.stars(int(d.stars), star_size)
	st.size_flags_vertical = SIZE_SHRINK_END
	h.add_child(st)


func _buttons(parent: Control, items: Array) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	parent.add_child(row)
	for it in items:
		var b := ChallengeCardParts.button(str(it[0]), str(it[2]))
		b.pressed.connect(it[1])
		row.add_child(b)
		buttons.append(b)


# ---- complete ---------------------------------------------------------------------------------------

## `d`: ChallengeCardData.build().
func show_complete(d: Dictionary) -> void:
	state = str(d.kind)
	if state == "landed":
		_landed(d)
		return
	_frame(Color(ScenicTheme.ACCENT, 0.25), WIDE_CARD_W)
	body = BoxContainer.new()
	body.vertical = not is_wide()
	body.add_theme_constant_override("separation", 40)
	_panel.add_child(body)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 18)
	left.size_flags_horizontal = SIZE_EXPAND_FILL
	body.add_child(left)
	var head := VBoxContainer.new()
	head.add_theme_constant_override("separation", 4)
	left.add_child(head)
	_text(head, "CHALLENGE COMPLETE", 13, ScenicTheme.FAINT)
	_text(head, str(d.title), 28, ScenicTheme.TEXT, "semibold")
	_text(head, str(d.sub), 14, ScenicTheme.DIM)
	_score_row(left, d, 88 if is_wide() else 64, 34)
	_text(left, str(d.note), 14, ScenicTheme.OK)
	var bars := VBoxContainer.new()
	bars.add_theme_constant_override("separation", 12)
	left.add_child(bars)
	for it in d.items:
		bars.add_child(ChallengeCardParts.bar_row(str(it.label), "%s  ·  %d %%" % [it.value_text, it.pct], float(it.frac), ChallengeCardParts.bar_colour(float(it.frac))))
	if (d.chart as Array).size() >= 2:
		var sec := VBoxContainer.new()
		sec.add_theme_constant_override("separation", 8)
		left.add_child(sec)
		sec.add_child(HSeparator.new())
		_text(sec, "Your attempts on this challenge", 13, ScenicTheme.FAINT)
		sec.add_child(ChallengeCardParts.chart(d.chart))
	if bool(d.same_weather):
		_text(left, "Same wind and gusts every attempt.", 12, ScenicTheme.FAINT)
	right = VBoxContainer.new()
	(right as VBoxContainer).add_theme_constant_override("separation", 14)
	body.add_child(right)
	var title := HBoxContainer.new()
	right.add_child(title)
	var lb := LeaderboardRows.label("Leaderboard", 18, ScenicTheme.TEXT, "semibold")
	lb.size_flags_horizontal = SIZE_EXPAND_FILL
	title.add_child(lb)
	title.add_child(LeaderboardRows.label("%s  ·  best per pilot" % d.aircraft_name, 13, ScenicTheme.FAINT))
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 6)
	right.add_child(rows)
	for r in d.rows:
		rows.add_child(LeaderboardRows.row(r, "this run" if r.you else "", [], r.you, 20.0))
	if str(d.gap) != "":
		_text(right, str(d.gap), 13, ScenicTheme.DIM)
	var fill := Control.new()
	fill.size_flags_vertical = SIZE_EXPAND_FILL
	right.add_child(fill)
	_buttons(right, [["Try again", retry.emit, "primary"], ["Full leaderboard", leaderboard.emit, "outline"], ["Menu", to_menu.emit, "quiet"]])
	_finish()


## Landed, not a best.
func _landed(d: Dictionary) -> void:
	_frame(Color(1, 1, 1, 0.15), SMALL_CARD_W)
	body = VBoxContainer.new()
	body.add_theme_constant_override("separation", 14)
	_panel.add_child(body)
	_text(body, "LANDED, NOT A BEST", 12, ScenicTheme.FAINT)
	_text(body, str(d.title), 20, ScenicTheme.TEXT, "semibold")
	_text(body, str(d.sub), 13, ScenicTheme.FAINT)
	_score_row(body, d, 60, 26)
	_text(body, str(d.note), 14, ScenicTheme.DIM)
	if not (d.weakest as Dictionary).is_empty():
		body.add_child(ChallengeCardParts.track(float(d.weakest.frac), ScenicTheme.WARN))
	if str(d.standing_text) != "":
		_text(body, "Rank stays %s." % d.standing_text, 13, ScenicTheme.DIM)
	if bool(d.same_weather):
		_text(body, "Same wind and gusts every attempt.", 12, ScenicTheme.FAINT)
	_buttons(body, [["Try again", retry.emit, "primary"], ["Menu", to_menu.emit, "quiet"]])
	_finish()


# ---- not completed ----------------------------------------------------------------------------------

## `info`: TrainingLogic.abort() plus "time"; `title`: the challenge's.
func show_incomplete(title: String, info: Dictionary) -> void:
	state = "incomplete"
	_frame(Color(1, 1, 1, 0.15), SMALL_CARD_W)
	body = VBoxContainer.new()
	body.add_theme_constant_override("separation", 14)
	_panel.add_child(body)
	_text(body, "NOT COMPLETED", 12, ScenicTheme.WARN)
	_text(body, title, 20, ScenicTheme.TEXT, "semibold")
	_text(body, "No score", 44, ScenicTheme.DIM, "semibold")
	var steps := VBoxContainer.new()
	steps.add_theme_constant_override("separation", 6)
	body.add_child(steps)
	for st in info.get("steps", []):
		var col: Color = {"done": ScenicTheme.OK, "current": ScenicTheme.BAD}.get(str(st.get("state", "")), ScenicTheme.DIM)
		_text(steps, ChallengeReport.step_line(st), 14, col)
	_text(body, str(info.get("reason", "")), 14, ScenicTheme.DIM)
	var tip := str(info.get("tip", ""))
	var more := ("To improve: " + tip + "\n" if tip != "" else "") + str(info.get("hint", ""))
	if more.strip_edges() != "":
		_text(body, more, 13, ScenicTheme.FAINT)
	_text(body, "%s flown" % ChallengeReport.clock(float(info.get("time", 0.0))), 13, ScenicTheme.FAINT)
	_buttons(body, [["Try again", retry.emit, "primary"], ["Menu", to_menu.emit, "quiet"]])
	_finish()
