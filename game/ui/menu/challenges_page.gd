extends HBoxContainer
## Start screen: Challenges (the home screen's third mode). Pick a challenge (cards with your best stars); the right side
## shows the chosen one: its goal, the conditions, what is scored, where you start (text and the start on a small airport
## diagram, LessonMap) and your best score. Challenges are flown with no coaching and scored out of 1000
## (training/challenges.json, challenge_catalog.gd, challenge_score.gd; bests in user://challenges.json). The START
## CHALLENGE button is the start screen's bottom bar (it calls start()); summary() is the text next to it.

signal changed
signal start_requested

const PRIMARY := "START CHALLENGE  ▶"

var _list: Array = []
var _sel := 0
var _cards: Array[LessonCard] = []
var _title: Label
var _badge: Label
var _conditions: Label
var _summary: Label
var _goal: Label
var _scored: VBoxContainer
var _where: Label
var _diagram: AirportDiagram
var _best: Label


func _ready() -> void:
	add_theme_constant_override("separation", 28)
	_list = ChallengeCatalog.for_aircraft(str(Session.setup.get("aircraft", AircraftDef.DEFAULT_ID)))
	_build_left()
	_build_right()
	visibility_changed.connect(_when_shown)
	if not _list.is_empty():
		_cards[0].button_pressed = true
		_select(0)


func _when_shown() -> void:
	if is_visible_in_tree():
		_refresh_bests()


func primary_text() -> String:
	return PRIMARY


func _build_left() -> void:
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(290, 0)
	left.add_theme_constant_override("separation", 8)
	add_child(left)
	left.add_child(MenuTheme.heading("Challenges"))
	var group := ButtonGroup.new()
	var bests := ChallengeScore.load_bests()
	for i in _list.size():
		var c := LessonCard.new().setup(i, _list[i], int((bests.get(_list[i].id, {}) as Dictionary).get("stars", 0)))
		c.button_group = group
		c.pressed.connect(_select.bind(i))
		left.add_child(c)
		_cards.append(c)
	left.add_child(MenuTheme.note("No hints, gauges or markers: fly it, then beat your best score."))


func _build_right() -> void:
	var right := VBoxContainer.new()
	right.size_flags_horizontal = SIZE_EXPAND_FILL
	right.custom_minimum_size = Vector2(420, 0)
	right.add_theme_constant_override("separation", 12)
	add_child(right)
	var head := HBoxContainer.new()
	right.add_child(head)
	_title = Label.new()
	_title.size_flags_horizontal = SIZE_EXPAND_FILL
	MenuTheme.use_font(_title, "semibold", MenuTheme.SIZE_TITLE)
	head.add_child(_title)
	_badge = MenuTheme.heading("", 13)
	_badge.size_flags_vertical = SIZE_SHRINK_CENTER
	head.add_child(_badge)
	_conditions = MenuTheme.note("")
	right.add_child(_conditions)
	_summary = _wrapped(right, "")
	_summary.add_theme_font_size_override("font_size", 17)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 28)
	right.add_child(cols)
	var a := VBoxContainer.new()
	a.size_flags_horizontal = SIZE_EXPAND_FILL
	a.add_theme_constant_override("separation", 6)
	cols.add_child(a)
	a.add_child(MenuTheme.heading("Goal"))
	_goal = _wrapped(a, "")
	a.add_child(MenuTheme.heading("Scored on"))
	_scored = VBoxContainer.new()
	_scored.add_theme_constant_override("separation", 3)
	a.add_child(_scored)
	_best = Label.new()
	_best.add_theme_color_override("font_color", MenuTheme.WARN)
	a.add_child(_best)
	var b := VBoxContainer.new()
	b.size_flags_horizontal = SIZE_EXPAND_FILL
	b.custom_minimum_size = Vector2(230, 0)
	b.add_theme_constant_override("separation", 8)
	cols.add_child(b)
	b.add_child(MenuTheme.heading("Where you start"))
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", PageStyles.inset())
	b.add_child(card)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 6)
	card.add_child(cv)
	_diagram = AirportDiagram.new()
	_diagram.read_only = true
	_diagram.custom_minimum_size = Vector2(0, 120)
	_diagram.size_flags_horizontal = SIZE_EXPAND_FILL
	cv.add_child(_diagram)
	_where = _wrapped(cv, "")
	b.add_child(MenuTheme.note("Your free-flight setup is not changed."))


func _wrapped(parent: Control, text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(180, 0)
	parent.add_child(l)
	return l


func _select(i: int) -> void:
	_sel = i
	var c: Dictionary = _list[i]
	_title.text = str(c.title)
	_badge.text = LessonInfo.aircraft_name(c).to_upper()
	_conditions.text = LessonInfo.conditions(c.get("setup", {}))
	_summary.text = str(c.get("summary", ""))
	_goal.text = str(c.get("goal", ""))
	for n in _scored.get_children():
		_scored.remove_child(n)
		n.queue_free()
	for g in c.get("grades", []):
		_wrapped(_scored, "•  " + str(g.label))
	_where.text = LessonInfo.where(c)
	LessonMap.apply(_diagram, LessonMap.spec(c))
	_refresh_bests()
	changed.emit()


func _refresh_bests() -> void:
	var bests := ChallengeScore.load_bests()
	for i in _cards.size():
		_cards[i].set_stars(int((bests.get(_list[i].id, {}) as Dictionary).get("stars", 0)), int(_list[i].get("minutes", 5)))
	if _list.is_empty():
		return
	var e: Dictionary = bests.get(_list[_sel].id, {})
	_best.text = "Your best: %d / 1000  (%d attempt%s)" % [int(e.best), int(e.attempts), "" if int(e.attempts) == 1 else "s"] if not e.is_empty() else "Not flown yet"


## One line for the start screen's bar: the chosen challenge and its conditions.
func summary() -> String:
	if _list.is_empty():
		return "No challenges found."
	return "%s  ·  %s" % [_list[_sel].title, LessonInfo.conditions(_list[_sel].get("setup", {}))]


## START CHALLENGE: write the challenge into Session.setup and ask the start screen to fly it.
func start() -> void:
	if _list.is_empty():
		return
	ChallengeCatalog.begin(_list[_sel])
	start_requested.emit()
