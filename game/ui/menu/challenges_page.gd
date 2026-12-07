extends VBoxContainer
## Challenges (UI plan C, 4.3; the home screen's third mode): the side panel of the Challenges screen
## (lesson_map_page.gd), one narrow column. Pick a challenge (cards with your best stars); under them the chosen one: its
## goal, the conditions, what is scored, where you start (text; the map behind shows it, LessonMap) and your best score.
## Challenges are flown with no coaching and scored out of 1000 (training/challenges.json, challenge_catalog.gd,
## challenge_score.gd; bests in user://challenges.json, one per aircraft). Start challenge is the screen's start bar (it
## calls start()); summary() is the text beside it, items() and selected() feed the map.
## A challenge written for several aircraft shows a row to choose one (challenge_aircraft_row.gd); an aircraft whose runway
## is too short, or that the challenge is not written for, is greyed with the reason (challenge_fit.gd).

signal changed
signal start_requested

const PRIMARY := "Start challenge  ▶"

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
var _best: Label
var _aircraft: ChallengeAircraftRow
var _picks := {}  # challenge id -> the aircraft the player lit (kept while the page is open)


func _ready() -> void:
	add_theme_constant_override("separation", 10)
	_list = ChallengeCatalog.load_all()  # every challenge; each one's aircraft row says which aircraft may fly it (ChallengeFit)
	_build_list()
	_build_detail()
	visibility_changed.connect(_when_shown)
	if not _list.is_empty():
		_select(0)


func _when_shown() -> void:
	if is_visible_in_tree():
		_refresh_bests()


func primary_text() -> String:
	return PRIMARY


func items() -> Array:
	return _list


func selected() -> int:
	return _sel


func cards() -> Array[LessonCard]:
	return _cards


func _build_list() -> void:
	add_child(LessonMapPage.heading("Challenges"))
	var group := ButtonGroup.new()
	var bests := ChallengeScore.load_bests()
	for i in _list.size():
		var c := LessonCard.new().setup(i, _list[i], int(ChallengeScore.entry(bests, str(_list[i].id), pick_of(_list[i])).get("stars", 0)))
		c.button_group = group
		c.pressed.connect(_select.bind(i))
		add_child(c)
		_cards.append(c)
	add_child(LessonMapPage.note("No hints, gauges or markers: fly it, then beat your best score."))


func _build_detail() -> void:
	add_child(LessonMapPage.rule())
	var head := HBoxContainer.new()
	add_child(head)
	_title = Label.new()
	_title.size_flags_horizontal = SIZE_EXPAND_FILL
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ScenicTheme.use_font(_title, "semibold", ScenicTheme.SIZE_PANEL_TITLE)
	head.add_child(_title)
	_badge = LessonMapPage.heading("")
	_badge.size_flags_vertical = SIZE_SHRINK_CENTER
	head.add_child(_badge)
	_conditions = LessonMapPage.note("")
	add_child(_conditions)
	_aircraft = ChallengeAircraftRow.new()
	_aircraft.picked.connect(_pick)
	add_child(_aircraft)
	_summary = LessonMapPage.wrapped(self, "")
	_best = Label.new()
	_best.add_theme_color_override("font_color", ScenicTheme.WARN)
	add_child(_best)
	add_child(LessonMapPage.heading("Goal"))
	_goal = LessonMapPage.wrapped(self, "")
	add_child(LessonMapPage.heading("Where you start"))
	_where = LessonMapPage.wrapped(self, "")
	add_child(LessonMapPage.heading("Scored on"))
	_scored = VBoxContainer.new()
	_scored.add_theme_constant_override("separation", 3)
	add_child(_scored)
	add_child(LessonMapPage.note("Your free-flight setup is not changed."))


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
	if i < _cards.size() and not _cards[i].button_pressed:
		_cards[i].button_pressed = true  # through the setter, so the group lets go of the old card (it emits toggled, not pressed)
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
		LessonMapPage.wrapped(_scored, "•  " + str(g.label))
	_where.text = LessonInfo.where(c)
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


## One line for the start bar: the chosen challenge and its conditions.
func summary() -> String:
	if _list.is_empty():
		return "No challenges found."
	var c := shown(_list[_sel])
	var who := ""
	if ChallengeFit.candidates(c).size() > 1:
		who = "  ·  " + ChallengeFit.short_name(AircraftDef.load_def(pick_of(c)))
	return "%s%s  ·  %s" % [c.title, who, LessonInfo.conditions(c.get("setup", {}))]


## Start challenge: write the challenge into Session.setup (with the chosen aircraft, for this challenge only) and ask the start
## screen to fly it.
func start() -> void:
	if _list.is_empty():
		return
	ChallengeCatalog.begin(_list[_sel], pick_of(_list[_sel]))
	start_requested.emit()
