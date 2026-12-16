extends VBoxContainer
## Challenges (UI plan C, 4.3; the home screen's third mode): the side panel of the Challenges screen
## (lesson_map_page.gd), one narrow column. Pick a challenge (cards with your best stars); under them the chosen one as a
## briefing at a glance: the title with its minutes and a sub line (ChallengeBrief), the aircraft switch, the wind card
## (challenge_wind_card.gd), Sky / Time / Start tiles, "To score well" (challenge_score_list.gd) and your best as a chip.
## Where you start is on the map behind (LessonMap); the challenge's summary paragraph is not shown (the cards and the wind
## card say it).
## Challenges are flown with no coaching and scored out of 1000 (training/challenges.json, challenge_catalog.gd,
## challenge_score.gd; bests in user://challenges.json, one per aircraft). Start challenge is the screen's start bar (it
## calls start()); summary() is the text beside it, items() and selected() feed the map.
## A challenge written for several aircraft shows a row to choose one (challenge_aircraft_row.gd); an aircraft whose runway
## is too short, or that the challenge is not written for, is greyed with the reason (challenge_fit.gd).

signal changed
signal start_requested
signal leaderboard_requested(challenge_id: String, aircraft: String)  # the Leaderboard button (start_screen.gd opens the sheet)

const PRIMARY := "Start challenge  ▶"

var leaderboard_btn: Button
var store: PilotStore  # tests: a scratch pilot list; null = the game's (Pilots.store)
var _boards: Array = []  # every pilot's scores, read when the page is shown (core/leaderboard.gd)
var _list: Array = []
var _sel := 0
var _cards: Array[LessonCard] = []
var _title: Label
var _minutes: Label  # the label of the minutes chip
var _sub: Label
var _badge: Label
var _wind: ChallengeWindCard
var _tiles: Array[Label] = []  # the values of the Sky, Time and Start tiles
var _score: ChallengeScoreList
var _best: Label  # the label of the best chip
var _aircraft: ChallengeAircraftRow
var _picks := {}  # challenge id -> the aircraft the player lit (kept while the page is open)


func _ready() -> void:
	add_theme_constant_override("separation", 10)
	_list = ChallengeCatalog.load_all()  # every challenge; each one's aircraft row says which aircraft may fly it (ChallengeFit)
	_build_list()
	_build_detail()
	visibility_changed.connect(_when_shown)
	Scenery.changed.connect(_refresh_bests)  # a region came in: its challenges lose the "Needs …" chip
	if not _list.is_empty():
		_select(0)


func _when_shown() -> void:
	if is_visible_in_tree():
		_boards = Leaderboard.load_all(store if store != null else Pilots.store)  # the scores may have changed since the page was built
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
	var head := HBoxContainer.new()
	add_child(head)
	var h := LessonMapPage.heading("Challenges")
	h.size_flags_horizontal = SIZE_EXPAND_FILL
	h.size_flags_vertical = SIZE_SHRINK_CENTER
	head.add_child(h)
	leaderboard_btn = Button.new()
	leaderboard_btn.text = "Leaderboard"
	leaderboard_btn.custom_minimum_size = Vector2(0, 40)
	leaderboard_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	ScenicTheme.style_pill(leaderboard_btn, false, ScenicTheme.ACCENT)
	leaderboard_btn.pressed.connect(open_leaderboard)
	head.add_child(leaderboard_btn)
	var group := ButtonGroup.new()
	_boards = Leaderboard.load_all(store if store != null else Pilots.store)
	for i in _list.size():
		var c := LessonCard.new().setup(i, _list[i], 0)
		c.button_group = group
		c.pressed.connect(_select.bind(i))
		add_child(c)
		_cards.append(c)
	add_child(LessonMapPage.note("No hints, gauges or markers: fly it, then beat your best score."))


func _build_detail() -> void:
	add_child(LessonMapPage.rule())
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	add_child(head)
	var names := VBoxContainer.new()
	names.size_flags_horizontal = SIZE_EXPAND_FILL
	names.add_theme_constant_override("separation", 2)
	head.add_child(names)
	_title = Label.new()
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title.custom_minimum_size = Vector2(120, 0)
	ScenicTheme.use_font(_title, "semibold", 24)
	names.add_child(_title)
	_sub = LessonMapPage.note("")
	names.add_child(_sub)
	var mins := LessonMapPage.chip("")
	mins.size_flags_vertical = SIZE_SHRINK_BEGIN
	head.add_child(mins)
	_minutes = mins.get_child(0)
	_badge = LessonMapPage.heading("")  # one aircraft: its name; several: the switch below names them
	add_child(_badge)
	_aircraft = ChallengeAircraftRow.new()
	_aircraft.picked.connect(_pick)
	add_child(_aircraft)
	_wind = ChallengeWindCard.new()
	add_child(_wind)
	_build_tiles()
	_score = ChallengeScoreList.new()
	add_child(_score)
	var best := LessonMapPage.chip("")
	best.size_flags_horizontal = SIZE_SHRINK_BEGIN
	add_child(best)
	_best = best.get_child(0)
	ScenicTheme.use_font(_best, "medium", ScenicTheme.SIZE_HINT)
	add_child(LessonMapPage.note("Your free-flight setup is not changed."))


## Sky, Time and Start: three small tiles in a row.
func _build_tiles() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	add_child(row)
	for cap in ["Sky", "Time", "Start"]:
		var tile := PanelContainer.new()
		tile.size_flags_horizontal = SIZE_EXPAND_FILL
		var sb := ScenicTheme.glass(true, 12, 10.0)
		sb.bg_color = Color(1, 1, 1, 0.05)
		tile.add_theme_stylebox_override("panel", sb)
		row.add_child(tile)
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 2)
		tile.add_child(col)
		var c := LessonMapPage.note(cap)
		c.custom_minimum_size = Vector2.ZERO
		col.add_child(c)
		var v := Label.new()
		v.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.custom_minimum_size = Vector2(60, 0)
		ScenicTheme.use_font(v, "semibold", 15)
		col.add_child(v)
		_tiles.append(v)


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
	var f := ChallengeBrief.facts(c)
	_sub.text = ChallengeBrief.sub_line(c, f)
	_minutes.text = "%d min" % int(c.get("minutes", 5))
	var ac := AircraftDef.load_def(pick_of(base))
	_wind.show_wind(f, ChallengeWindCard.limit_of(ac), ChallengeFit.short_name(ac) if ac != null else "")
	var tiles := ChallengeBrief.tiles(c, pick_of(base))
	for k in _tiles.size():
		_tiles[k].text = str(tiles[k][1])
	_score.show_items(ChallengeBrief.goal_line(c), ChallengeBrief.score_items(c))
	_refresh_bests()
	changed.emit()


## The name of the scenery region a challenge starts in when it is not installed, else "".
static func needs_of(c: Dictionary) -> String:
	var r := RegionMark.lacks(str((c.get("setup", {}) as Dictionary).get("airport", "")))
	return SceneryRegions.label(r) if r != "" else ""


## The cards' best, stars and rank chip, and the chosen challenge's best line, from the boards read when the page was shown.
func _refresh_bests() -> void:
	var me := (store if store != null else Pilots.store).current_id()
	for i in _cards.size():
		var id := str(_list[i].id)
		var ac := pick_of(_list[i])
		var rows := Leaderboard.best_rows(_boards, id, ac, me)
		_cards[i].set_standing(Leaderboard.tile(_boards, id, ac, me), rows.size(), int(_list[i].get("minutes", 5)), needs_of(_list[i]))
	if _list.is_empty():
		return
	var e := _entry_of(_boards, me, str(_list[_sel].id), pick_of(_list[_sel]))  # the chosen aircraft's own best
	_best.text = ChallengeBrief.best_text(e)  # a neutral chip: not flown yet is no warning


## The viewer's saved entry of a challenge in an aircraft ({} when not flown).
static func _entry_of(boards: Array, pilot: String, id: String, aircraft: String) -> Dictionary:
	for b in boards:
		if b.id == pilot:
			return ChallengeScore.entry(b.bests, id, aircraft)
	return {}


## The Leaderboard button: the sheet, on the chosen challenge and aircraft.
func open_leaderboard() -> void:
	if not _list.is_empty():
		leaderboard_requested.emit(str(_list[_sel].id), pick_of(_list[_sel]))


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
