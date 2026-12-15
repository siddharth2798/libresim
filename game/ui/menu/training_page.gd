extends VBoxContainer
## Training (UI plan C, 4.3): the side panel of the Training screen (lesson_map_page.gd), one narrow column. Pick a
## lesson (cards with your best stars), choose how much help you want; under them the chosen lesson: goal, what you will
## learn, the steps, where you start (text; the map behind shows it, LessonMap) and the help level's note
## (texts: lesson_info.gd). Each lesson is a short guided exercise with a step-by-step card, live target gauges, 3D
## markers and coach messages, graded with 1-3 stars (best stars in user://training.json, TrainingLogic.save_path).
## Lessons live in training/lessons.json. Start lesson is the screen's start bar (it calls start()); summary() is the
## text beside it, items() and selected() feed the map.

signal changed
signal start_requested

const ASSISTS := [
	["full", "Full guidance", "Step card, hints, live gauges, 3D markers (runway line, glide-path rings) and callouts."],
	["light", "Hints only", "Step card, hints and callouts. No gauges or markers."],
	["off", "Minimal", "Just the step list, graded at the end. Like a check ride."],
]
const PRIMARY := "Start lesson  ▶"

var _lessons: Array = []
var _sel := 0
var _cards: Array[LessonCard] = []
var _help: Array[Button] = []
var _title: Label
var _badge: Label
var _chips: HFlowContainer
var _summary: Label
var _learn: VBoxContainer
var _steps: VBoxContainer
var _where: Label
var _markers: Label
var _assist_note: Label
var _assist := "full"
var _flown := ""  # the pilot's answer the help level started from (PilotFlown)


func _ready() -> void:
	add_theme_constant_override("separation", 10)
	# the lessons written for the chosen aircraft; if it has none (a new aircraft), all of them, and
	# starting one switches to the aircraft it is written for
	var mine := TrainingLogic.lessons_for(str(Session.setup.get("aircraft", AircraftDef.DEFAULT_ID)))
	_lessons = mine if not mine.is_empty() else TrainingLogic.load_lessons()
	_flown = Pilots.flown()
	_assist = PilotFlown.help(_flown)
	_build_list()
	_build_detail()
	visibility_changed.connect(_when_shown)
	if not _lessons.is_empty():
		_select(0)


func _when_shown() -> void:
	if is_visible_in_tree():
		_refresh_stars()
		if Pilots.flown() != _flown:  # the answer was edited since: its help level
			_flown = Pilots.flown()
			_set_help(PilotFlown.help(_flown))


func primary_text() -> String:
	return PRIMARY


func items() -> Array:
	return _lessons


func selected() -> int:
	return _sel


func cards() -> Array[LessonCard]:
	return _cards


func _set_help(level: String) -> void:
	_assist = level
	for i in ASSISTS.size():
		_help[i].button_pressed = ASSISTS[i][0] == level
	_assist_note.text = _level()[2]
	changed.emit()


## The chosen row of ASSISTS.
func _level() -> Array:
	return ASSISTS.filter(func(a): return a[0] == _assist)[0]


func _build_list() -> void:
	add_child(LessonMapPage.heading("Lessons"))
	var group := ButtonGroup.new()
	var stars := TrainingLogic.load_stars()
	for i in _lessons.size():
		var l: Dictionary = _lessons[i]
		var c := LessonCard.new().setup(i, l, int(stars.get(l.id, 0)))
		c.button_group = group
		c.pressed.connect(_select.bind(i))
		add_child(c)
		_cards.append(c)
	add_child(LessonMapPage.note("Fly them in order, or pick the one you want to practise."))
	add_child(LessonMapPage.heading("How much help?"))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	add_child(row)
	var ag := ButtonGroup.new()
	for a in ASSISTS:
		var b := Button.new()
		b.text = a[1]
		b.toggle_mode = true
		b.button_group = ag
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		PageStyles.list_item(b, 10.0, 7.0)
		b.button_pressed = a[0] == _assist
		b.pressed.connect(_set_help.bind(a[0]))
		row.add_child(b)
		_help.append(b)
	_assist_note = LessonMapPage.note(_level()[2])
	add_child(_assist_note)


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
	_chips = HFlowContainer.new()
	_chips.add_theme_constant_override("h_separation", 6)
	_chips.add_theme_constant_override("v_separation", 6)
	add_child(_chips)
	_summary = LessonMapPage.wrapped(self, "")
	add_child(LessonMapPage.heading("Where you start"))
	_where = LessonMapPage.wrapped(self, "")
	_markers = LessonMapPage.note("")
	add_child(_markers)
	add_child(LessonMapPage.heading("You will learn"))
	_learn = _list_box()
	add_child(LessonMapPage.heading("Steps"))
	_steps = _list_box()
	add_child(LessonMapPage.note("Lessons start in calm, clear weather. Your free-flight setup is not changed."))


func _list_box() -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	add_child(v)
	return v


func _select(i: int) -> void:
	_sel = i
	if i < _cards.size() and not _cards[i].button_pressed:
		_cards[i].button_pressed = true  # through the setter, so the group lets go of the old card (it emits toggled, not pressed)
	var l: Dictionary = _lessons[i]
	_title.text = l.title
	_badge.text = LessonInfo.aircraft_name(l).to_upper()
	for c in _chips.get_children():
		_chips.remove_child(c)
		c.queue_free()
	for t in LessonInfo.chips(l):
		_chips.add_child(LessonMapPage.chip(t))
	_summary.text = str(l.summary)
	_fill(_learn, LessonInfo.learn(l), false)
	_fill(_steps, LessonInfo.step_titles(l), true)
	_where.text = LessonInfo.where(l)
	_markers.text = LessonInfo.markers(l)
	_markers.visible = _markers.text != ""
	changed.emit()


## Bullets (or "1. title" lines) of a lesson's list.
func _fill(box: VBoxContainer, list: Array, numbered: bool) -> void:
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free()
	for k in list.size():
		LessonMapPage.wrapped(box, ("%d.  %s" % [k + 1, list[k]]) if numbered else "•  " + str(list[k]))


func _refresh_stars() -> void:
	var stars := TrainingLogic.load_stars()
	for i in _cards.size():
		_cards[i].set_stars(int(stars.get(_lessons[i].id, 0)), int(_lessons[i].get("minutes", 5)))


## One line for the start bar: the chosen lesson and help level.
func summary() -> String:
	if _lessons.is_empty():
		return "No lessons found."
	return "%s  ·  %s" % [_lessons[_sel].title, _level()[1]]


## Start lesson: write the lesson into Session.setup and ask the start screen to fly it.
func start() -> void:
	if _lessons.is_empty():
		return
	var l: Dictionary = _lessons[_sel]
	TrainingLogic.begin(l, _assist)
	start_requested.emit()
