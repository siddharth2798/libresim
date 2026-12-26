extends Node
## The first launch (ui/menu/welcome_flow.gd): the opening story (opening_story.gd) before "Who's flying?", the tour of the start
## screen (welcome_tour.gd) for a new pilot once, who does not get them, that the internet question and the Captain Pack offer
## wait, and where the tour ends. The start screen runs with dry_run over a scratch pilot list.

const ROOT := "user://_test_welcome/"
const LEGACY := "user://_test_welcome_old/"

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
		UserOptions.set_v("internet", _keep.internet)
		_keep = {}
	for d in [ROOT, LEGACY]:
		PilotLegacy._remove(d.trim_suffix("/"))


## The start screen of a launch with these pilots; `old`: the folder where files from before pilots would be.
func _open(names: Array = [], old := ROOT, toured := false) -> void:
	if _keep.is_empty():
		_keep = {"setup": Session.setup.duplicate(true), "skip": Session.skip_menu, "override": Session.interactive_override, "save": Session.save_path,
			"internet": UserOptions.get_v("internet")}
		PilotLegacy._remove(ROOT.trim_suffix("/"))
	var st := PilotStore.new(ROOT, old)
	for n in names:
		var id: String = st.create(n, "blue").id
		if toured:
			st.mark_toured(id)
	Pilots.use_store(st)
	Pilots.ask_override = 1
	Session.skip_menu = false
	Session.interactive_override = 0
	Session.save_path = ""
	WelcomeFlow.force = 1
	_screen = load("res://ui/menu/start_screen.tscn").instantiate()
	add_child(_screen)
	_screen.dry_run = true


func _flow() -> WelcomeFlow:
	return _screen.pilot_flow.welcome


func _esc(c: Control) -> void:
	var e := InputEventKey.new()
	e.keycode = KEY_ESCAPE
	e.pressed = true
	c._input(e)


func test_first_launch_tells_the_story_then_asks_the_name() -> String:
	_open()
	var s := _flow().story
	if s == null or _screen.pilot_flow.sheet != null or not _screen.modal_open():
		return "no pilot yet: the story first, alone"
	for i in OpeningStory.SCENES.size():
		if s.at != i or s.title.text != OpeningStory.SCENES[i][1] or s._pic.texture == null:
			return "scene %d: '%s', picture %s" % [i, s.title.text, s._pic.texture]
		s.next_btn.pressed.emit()
	if _flow().story != null or _screen.pilot_flow.sheet == null or _screen.pilot_flow.sheet.can_cancel:
		return "after the last scene: the first pilot's sheet"
	return ""


func test_esc_and_skip_end_the_story_once() -> String:
	_open()
	var s := _flow().story
	_esc(s)
	var sheet: PilotSheet = _screen.pilot_flow.sheet
	s.skip_btn.pressed.emit()  # a second press while it goes
	return "" if _flow().story == null and sheet != null and _screen.pilot_flow.sheet == sheet else "Esc goes to the name at once, and only once"


func test_the_text_never_covers_the_picture() -> String:
	_open()
	var s := _flow().story
	s.next_btn.custom_minimum_size.y = 120.0  # a taller text panel
	s._panel.size = s._panel.get_combined_minimum_size()
	s._fit_picture()
	if s._panel.size.y < 120.0 or not is_equal_approx(s._view.offset_bottom, -s._panel.size.y) or not s._view.clip_contents:
		return "the picture ends where the text begins: %.0f, panel %.0f" % [s._view.offset_bottom, s._panel.size.y]
	return ""


func test_players_from_before_see_neither() -> String:
	DirAccess.make_dir_recursive_absolute(LEGACY)
	FileAccess.open(LEGACY + "training.json", FileAccess.WRITE).store_string("{\"takeoff\": 2}")
	_open([], LEGACY)
	if _flow().story != null or _screen.pilot_flow.sheet == null:
		return "somebody played here before there were pilots: no story"
	var id: String = Pilots.create("Asha", "blue").id
	if str(Pilots.store.get_pilot(id).tour) != "" or str(Pilots.store.get_pilot(Pilots.create("Rohan", "green").id).tour) != "due":
		return "their first pilot is not new to the game, the next one is"
	_screen.pilot_flow.close_sheet()
	_screen.pilot_flow.pick(id)
	if _flow().tour != null:
		return "no tour for them"
	var f := FileAccess.open(ROOT + "pilots.json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 1, "last": "p0000000a", "legacy_migrated": true, "pilots": [{"id": "p0000000a", "name": "Old", "color": "blue"}]}))
	f.close()
	return "" if str(PilotStore.new(ROOT).get_pilot("p0000000a").tour) == "" else "a list saved before the tour existed: not due"


func test_tour_lights_each_thing_and_ends_at_the_first_lesson() -> String:
	_open(["Asha"])
	_screen.pilot_flow.pick(Pilots.current_id())
	var t := _flow().tour
	if t == null or _flow().story != null or t.title.text != "Welcome, Asha":
		return "a new pilot gets the tour on Home"
	for i in WelcomeTour.STEPS.size():
		var st: Array = WelcomeTour.STEPS[i]
		if t.at != i or _screen.cur != st[0]:
			return "step %d is on '%s', got '%s'" % [i, st[0], _screen.cur]
		if WelcomeTour.targets(_screen, st[1]).is_empty() or not WelcomeTour.targets(_screen, st[1]).all(func(c): return c.is_visible_in_tree()):
			return "%s: nothing to light on the real screen" % st[1]
		for w in _screen.screen("home")._words:
			if w.marked != (w.id == st[1] and st[0] == "home") or w.word_rect().size.x > w._title.size.x + 60.0:
				return "%s: only the word is lit, and only this step's: %s" % [st[1], w.id]
		if i + 1 < WelcomeTour.STEPS.size():
			t.next_btn.pressed.emit()
	if _screen.screen("training").page.items()[0].id != "controls":
		return "the last step lights the controls lesson"
	var started := [false]
	for c in _screen.screen("training").page.start_requested.get_connections():  # the real handler would load the flight scene
		_screen.screen("training").page.start_requested.disconnect(c.callable)
	_screen.screen("training").page.start_requested.connect(func(): started[0] = true)
	t.next_btn.pressed.emit()
	if not started[0] or Session.training != "controls" or _flow().busy():
		return "Start lesson 1 starts it and the tour is over: %s '%s'" % [started[0], Session.training]
	return "" if str(PilotStore.new(ROOT).current().tour) == "done" else "kept: the tour does not come back"


func test_tour_comes_once_and_can_be_skipped_or_replayed() -> String:
	_open(["Asha", "Meera"])
	var asha: String = Pilots.store.pilots[0].id
	_screen.pilot_flow.pick(asha)
	_esc(_flow().tour)
	if _flow().tour != null or _screen.cur != "home" or get_viewport().gui_get_focus_owner() == null:
		return "Esc skips: Home, with the focus on it"
	_screen.pilot_flow.pick(asha)
	if _flow().tour != null:
		return "not again for the same pilot"
	_screen.pilot_flow.pick(Pilots.store.pilots[1].id)
	if _flow().tour == null:
		return "another new pilot gets their own"
	_flow().tour.skip_btn.pressed.emit()
	_screen.go("options")
	var again: Array = _screen.screen("options").find_children("*", "Button", true, false).filter(func(b): return b.text.begins_with("Play the opening story"))
	if again.size() != 1:
		return "Options > Training aids offers it again"
	again[0].pressed.emit()
	_flow().story.finish()
	return "" if _flow().tour != null and _screen.cur == "home" else "replayed: the story, then the tour on Home"


func test_other_first_launch_questions_wait() -> String:
	_open(["Asha"])
	UserOptions.set_v("internet", "")
	_screen.pilot_flow.pick(Pilots.current_id())
	if not _screen.modal_open() or _screen.update_ui.ask() or _screen.captain_watch.check():
		return "while the tour is up nothing else opens"
	_flow().tour.skip_btn.pressed.emit()
	return "" if not _screen.modal_open() else "after it they may"


func test_story_and_tour_text_is_complete() -> String:
	for s in OpeningStory.SCENES:
		if not ResourceLoader.exists(OpeningStory.DIR + s[0]) or s[1] == "" or s[2].length() > 130:
			return "scene '%s': its picture, a title, at most two short sentences" % s[1]
		if not FileAccess.get_file_as_string(OpeningStory.DIR + s[0] + ".import").contains("compress/mode=1"):
			return "%s is stored compressed, not lossless" % s[0]
	return ""


func test_card_sits_beside_the_light_and_inside_every_window() -> String:
	var box := Vector2(380, 220)
	if WelcomeTour.beside(Vector2(1280, 720), Rect2(80, 200, 260, 70), box).x != 340.0 + WelcomeTour.GAP:
		return "room on the right: beside it"
	if WelcomeTour.beside(Vector2(1280, 720), Rect2(800, 200, 440, 60), box).x != 800.0 - WelcomeTour.GAP - 380.0:
		return "no room on the right: on the left"
	for vs: Vector2 in [Vector2(853, 480), Vector2(640, 480), Vector2(1280, 720), Vector2(2560, 1080)]:
		for light: Rect2 in [Rect2(20, 60, vs.x * 0.9, 60), Rect2(vs.x - 120, vs.y - 90, 100, 60), Rect2(30, vs.y * 0.45, 200, 60)]:
			var p := WelcomeTour.beside(vs, light, box)
			if not Rect2(Vector2.ZERO, vs - Vector2(0, ScenicTheme.ATTRIBUTION_BAND)).encloses(Rect2(p, box)):
				return "%s, light %s: the card leaves the window or covers the credit line: %s" % [vs, light, p]
	var low := Vector2(853, 480)
	var list := Rect2(64, 172, 704, 71)  # the first lesson at 150% text
	if WelcomeTour.card_width(low, list) != WelcomeTour.FLAT_W or WelcomeTour.card_width(low, Rect2(72, 160, 180, 60)) != WelcomeTour.CARD_W:
		return "a wide, flat card only for something wide in a low window"
	if Rect2(WelcomeTour.beside(low, list, Vector2(WelcomeTour.FLAT_W, 191)), Vector2(WelcomeTour.FLAT_W, 191)).intersects(list):
		return "the flat card leaves the lesson in view"
	return ""


## The scenery grows region by region, so the start screen names no stretch of it ("Mumbai to Kochi", until December 2026).
func test_the_start_screen_names_no_region() -> String:
	var said: Array[String] = []
	for m in preload("res://ui/menu/home_screen.gd").MODES:
		said.append(m[2])
	for st in WelcomeTour.STEPS:
		said.append(st[3])
	for role in WelcomeTour.FLOWN:
		said.append(WelcomeTour.FLOWN[role][1])
	var bar: Control = preload("res://ui/menu/start_top_bar.gd").new()
	for l in bar.brand.find_children("*", "Label", true, false):
		said.append(l.text)
	bar.free()
	for t in said:
		for place in ["Mumbai", "Kochi", "Western Ghats"]:
			if place in t:
				return "the start screen still names %s: %s" % [place, t]
	return ""
