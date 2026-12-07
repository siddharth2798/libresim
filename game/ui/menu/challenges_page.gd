extends HBoxContainer
## Start screen: Challenges (the home screen's third mode). Pick a challenge (cards with your best stars); the right side
## shows the chosen one: its goal, the conditions, what is scored, where you start (text and the start on a small airport
## diagram, LessonMap) and your best score. Challenges are flown with no coaching and scored out of 1000
## (training/challenges.json, challenge_catalog.gd, challenge_score.gd; bests in user://challenges.json, one per aircraft).
## A challenge written for several aircraft shows a row to choose one (challenge_aircraft_row.gd); an aircraft whose runway
## is too short, or that the challenge is not written for, is greyed with the reason (challenge_fit.gd). The START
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
var _aircraft: ChallengeAircraftRow
var _picks := {}  # challenge id -> the aircraft the player lit (kept while the page is open)


func _ready() -> void:
	add_theme_constant_override("separation", 28)
	_list = ChallengeCatalog.load_all()  # every challenge; each one's aircraft row says which aircraft may fly it (ChallengeFit)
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
		var c := LessonCard.new().setup(i, _list[i], int(ChallengeScore.entry(bests, str(_list[i].id), pick_of(_list[i])).get("stars", 0)))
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
	_aircraft = ChallengeAircraftRow.new()
	_aircraft.picked.connect(_pick)
	right.add_child(_aircraft)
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


## The aircraft this challenge would be flown in: the one the player lit, else the Free-flight aircraft when it is eligible, else the
## first eligible one (ChallengeFit.choices).
func pick_of(c: Dictionary) -> String:
	var want := str(_picks.get(str(c.id), ""))
	var ch := ChallengeFit.choices(c, str(Session.setup.get("aircraft", AircraftDef.DEFAULT_ID)))
	if want != "" and ch.options.any(func(o): return o.id == want and o.ok):
		return want
	return str(ch.default)


## The player lit an aircraft of the chosen challenge.
func _pick(id: String) -> void:
	_picks[str(_list[_sel].id)] = id
	_select(_sel)


## The challenge as the chosen aircraft flies it: its own weather, texts and bands (per_aircraft), else the listed one.
func shown(c: Dictionary) -> Dictionary:
	var v := ChallengeCatalog.find(str(c.id), pick_of(c))
	return v if not v.is_empty() else c


func _select(i: int) -> void:
	_sel = i
	var base: Dictionary = _list[i]
	var c := shown(base)
	_title.text = str(c.title)
	var many := ChallengeFit.candidates(base).size() > 1
	_aircraft.show_choices(ChallengeFit.choices(base, "").options, pick_of(base), many)
	_badge.visible = not many  # one aircraft: a plain badge; several: the row names them
	_badge.text = LessonInfo.aircraft_name(base).to_upper()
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
		_cards[i].set_stars(int(ChallengeScore.entry(bests, str(_list[i].id), pick_of(_list[i])).get("stars", 0)), int(_list[i].get("minutes", 5)))
	if _list.is_empty():
		return
	var e := ChallengeScore.entry(bests, str(_list[_sel].id), pick_of(_list[_sel]))  # the chosen aircraft's own best
	_best.text = "Your best: %d / 1000  (%d attempt%s)" % [int(e.best), int(e.attempts), "" if int(e.attempts) == 1 else "s"] if not e.is_empty() else "Not flown yet"


## One line for the start screen's bar: the chosen challenge and its conditions.
func summary() -> String:
	if _list.is_empty():
		return "No challenges found."
	var c := shown(_list[_sel])
	var who := ""
	if ChallengeFit.candidates(c).size() > 1:
		who = "  ·  " + ChallengeFit.short_name(AircraftDef.load_def(pick_of(c)))
	return "%s%s  ·  %s" % [c.title, who, LessonInfo.conditions(c.get("setup", {}))]


## START CHALLENGE: write the challenge into Session.setup (with the chosen aircraft, for this challenge only) and ask the start
## screen to fly it.
func start() -> void:
	if _list.is_empty():
		return
	ChallengeCatalog.begin(_list[_sel], pick_of(_list[_sel]))
	start_requested.emit()
