extends Node
## "Have you flown before?" (core/pilot_flown.gd, ui/menu/flown_question.gd): asked on the New pilot sheet, kept with the pilot,
## edited later, and what each answer sets: Home's starting word and card, the lessons' help level and the tour's words.
## Pilots from before the question, tests and command-line flights keep the defaults. The start screen runs with dry_run.

const ROOT := "user://_test_flown/"
const STARS := "user://_test_flown_stars.json"

var _keep := {}
var _screen: Control


func teardown() -> void:
	if _screen != null and is_instance_valid(_screen):
		_screen.free()
	_screen = null
	WelcomeFlow.force = -1
	Pilots.reset_store()
	if not _keep.is_empty():
		Session.end_lesson()
		Session.setup = _keep.setup
		Session.skip_menu = _keep.skip
		Session.interactive_override = _keep.override
		Session.save_path = _keep.save
		TrainingLogic.save_path = _keep.stars
		UserOptions._v["start_mode"] = _keep.mode
		_keep = {}
	PilotLegacy._remove(ROOT.trim_suffix("/"))
	if FileAccess.file_exists(STARS):
		DirAccess.remove_absolute(STARS)


## The start screen with these pilots: [[name, answer], ...].
func _open(pilots: Array) -> void:
	_keep = {"setup": Session.setup.duplicate(true), "skip": Session.skip_menu, "override": Session.interactive_override, "save": Session.save_path,
		"stars": TrainingLogic.save_path, "mode": UserOptions.get_v("start_mode")}
	PilotLegacy._remove(ROOT.trim_suffix("/"))
	var st := PilotStore.new(ROOT)
	for p in pilots:
		st.create(p[0], "blue", p[1])
	Pilots.use_store(st)
	Pilots.ask_override = 1
	Session.skip_menu = false
	Session.interactive_override = 0
	Session.save_path = ""
	TrainingLogic.save_path = STARS
	UserOptions._v["start_mode"] = "flight"
	_screen = load("res://ui/menu/start_screen.tscn").instantiate()
	add_child(_screen)
	_screen.dry_run = true


func _fly_as(pilot_name: String) -> Control:
	for p in Pilots.store.pilots:
		if p.name == pilot_name:
			_screen.pilot_flow.pick(p.id)
	return _screen.screen("home")


func _sheet() -> PilotSheet:
	return _screen.pilot_flow.sheet


func test_a_new_pilot_is_asked_and_the_answer_is_kept() -> String:
	_open([])
	var q := _sheet().flown
	if q.buttons.map(func(b): return b.text) != ["New to flying", "Other simulators", "Real aircraft"]:
		return "three answers: %s" % [q.buttons.map(func(b): return b.text)]
	if q.value != "new" or not q.buttons[0].button_pressed or not q.note.text.contains("lesson 1"):
		return "a new pilot starts on New to flying, and it says what that does: %s '%s'" % [q.value, q.note.text]
	q.buttons[2].pressed.emit()
	if q.buttons.map(func(b): return b.button_pressed) != [false, false, true] or not q.note.text.contains("hints only"):
		return "one answer at a time, with its own note"
	_sheet().name_edit.text = "Asha"
	_sheet().confirm()
	return "" if PilotStore.new(ROOT).current().get("flown") == "real" and Pilots.flown() == "real" else "kept with the pilot: %s" % [PilotStore.new(ROOT).current()]


func test_the_answers_are_in_the_sheets_tab_ring() -> String:
	_open([])
	var s := _sheet()
	var c: Control = s.name_edit
	var seen: Array[Control] = []
	for i in 30:
		c = c.get_node(c.focus_next)
		if c == s.name_edit:
			break
		seen.append(c)
	return "" if s.flown.buttons.all(func(b): return b in seen) and seen[-1] == s.create_btn else "Tab reaches all three answers, then Create pilot"


func test_the_answer_can_be_changed_later() -> String:
	_open([["Asha", ""], ["Rohan", "new"]])
	var page: PilotsPage = _screen.screen("pilots")
	page.set_managing(true)
	page.tiles[0].pressed.emit()
	if _sheet().flown.value != "sim":
		return "a pilot from before the question counts as Other simulators: '%s'" % _sheet().flown.value
	_screen.pilot_flow.close_sheet()
	page.tiles[1].pressed.emit()
	if _sheet().flown.value != "new":
		return "the sheet opens on the pilot's own answer"
	_sheet().flown.buttons[1].pressed.emit()
	_sheet().confirm()
	return "" if PilotStore.new(ROOT).pilots[1].flown == "sim" else "Save keeps the new answer"


func test_a_returning_player_is_not_taken_for_a_beginner() -> String:
	DirAccess.make_dir_recursive_absolute(ROOT)
	FileAccess.open(ROOT + "training.json", FileAccess.WRITE).store_string("{}")
	var first := PilotFlown.suggested(PilotStore.new(ROOT), "")
	DirAccess.remove_absolute(ROOT + "training.json")
	if first != "sim" or PilotFlown.suggested(PilotStore.new(ROOT), "") != "new":
		return "older files: Other simulators to begin with; none: New to flying (got %s)" % first
	var f := FileAccess.open(ROOT + "pilots.json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 1, "pilots": [{"id": "p0000000a", "name": "Old", "flown": "astronaut"}]}))
	f.close()
	return "" if PilotStore.new(ROOT).pilots[0].flown == "" else "an unknown answer in the file is no answer"


func test_home_points_a_beginner_at_lesson_1_until_they_have_flown() -> String:
	_open([["Asha", "new"]])
	var h := _fly_as("Asha")
	if not h.word("training").has_focus() or not h._card.visible or h._card._head.text != "START HERE" or h._card.next_btn.text != "Start lesson 1  (C)":
		return "Training has the focus and the card says Start here: '%s' '%s'" % [h._card._head.text, h._card.next_btn.text]
	h._on_continue()
	if Session.training != "controls" or Session.assist != "full":
		return "it starts the controls lesson with full guidance: '%s' %s" % [Session.training, Session.assist]
	Session.end_lesson()
	var f := FileAccess.open(STARS, FileAccess.WRITE)
	f.store_string("{\"controls\": 2}")
	f.close()
	_screen.go("home")
	if not h.word("flight").has_focus() or h._card._head.text != "CONTINUE" or h._card.next_btn.text != "Next lesson: The dials  (C)":
		return "once flown, Home is as for everybody: '%s' '%s'" % [h._card._head.text, h._card.next_btn.text]
	return ""


func test_home_is_unchanged_for_the_others() -> String:
	_open([["Old", ""], ["Sim", "sim"], ["Real", "real"]])
	for n in ["Old", "Sim", "Real"]:
		var h := _fly_as(n)
		if not h.word("flight").has_focus() or h._card.visible:
			return "%s: the last choice is focused and there is no card" % n
	return ""


func test_the_help_level_follows_the_answer_and_stays_the_pilots_choice() -> String:
	_open([["Sim", "sim"], ["Real", "real"]])
	_fly_as("Real")
	_screen.go("training")
	var t: Control = _screen.screen("training").page
	if t._assist != "light" or not t._help[1].button_pressed or t._help[0].button_pressed or not t.summary().ends_with("Hints only"):
		return "Real aircraft: hints only: %s '%s'" % [t._assist, t.summary()]
	t._help[0].button_pressed = true
	t._help[0].pressed.emit()
	_screen.go("home")
	_screen.go("training")
	if t._assist != "full":
		return "a level the pilot picks stays picked"
	_screen.go("home")
	Pilots.set_flown(Pilots.current_id(), "new")
	t._when_shown()
	_screen.go("training")
	Pilots.set_flown(Pilots.current_id(), "real")
	t._when_shown()
	if t._assist != "light":
		return "an edited answer sets its level"
	_fly_as("Sim")
	_screen.go("training")
	return "" if _screen.screen("training").page._assist == "full" else "Other simulators: full guidance, as always"


func test_the_tour_speaks_to_who_is_reading() -> String:
	WelcomeFlow.force = 1
	_open([["Asha", "new"], ["Kiran", "real"]])
	for who in [["Asha", true], ["Kiran", false]]:
		_fly_as(who[0])
		var t: WelcomeTour = _screen.pilot_flow.welcome.tour
		t.show_step(1)
		if t._words.text.contains("until you can land") != who[1]:
			return "%s: '%s'" % [who[0], t._words.text]
		t.ended.emit(false)
	for role in WelcomeTour.FLOWN:
		if not WelcomeTour.STEPS.any(func(s): return s[1] == role):
			return "words for a step that is not there: %s" % role
	return ""


func test_runs_without_a_player_keep_the_defaults() -> String:
	Pilots.reset_store()
	_keep = {"setup": Session.setup.duplicate(true), "skip": Session.skip_menu, "override": Session.interactive_override, "save": Session.save_path,
		"stars": TrainingLogic.save_path, "mode": UserOptions.get_v("start_mode")}
	Session.interactive_override = 0
	return "" if Pilots.flown() == "" and PilotFlown.help("") == "full" else "a test or command-line flight does not read the player's answer"
