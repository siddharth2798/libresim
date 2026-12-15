extends Node
## Training and Challenges on the region map (ui/menu/lesson_map_page.gd, UI plan C 4.3): the map behind with a pin per
## airport, the list and detail in the side panel, the start bar with the one filled button; choosing an item frames its
## start in the part of the map the panel leaves free; a click on a pinned airport chooses the first item there; a focused
## card is the chosen one and Enter on it starts; a narrow screen gives the panel the width. Scratch progress files only.

const STARS := "user://_lesson_map_page_stars.json"
const BESTS := "user://_lesson_map_page_bests.json"

var _keep := {}
var _nodes: Array[Node] = []


func _begin() -> void:
	if _keep.is_empty():
		_keep = {"setup": Session.setup, "stars": TrainingLogic.save_path, "bests": ChallengeScore.save_path}
	Session.setup = Session.DEFAULT.duplicate(true)
	TrainingLogic.save_path = STARS
	ChallengeScore.save_path = BESTS


func teardown() -> void:
	for n in _nodes:
		if is_instance_valid(n):
			n.free()
	_nodes.clear()
	if not _keep.is_empty():
		Session.end_lesson()
		Session.setup = _keep.setup
		TrainingLogic.save_path = _keep.stars
		ChallengeScore.save_path = _keep.bests
		_keep = {}
	for p in [STARS, BESTS]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)


func _screen(kind: String, size := Vector2(1600, 900)) -> LessonMapPage:
	_begin()
	var path := "res://ui/menu/%s_page.gd" % kind
	var lm := LessonMapPage.new(path, kind.capitalize(), "")
	add_child(lm)
	_nodes.append(lm)
	lm.size = size
	lm._layout()
	lm.enter()
	return lm


func _has_data() -> bool:
	return not LessonMap.airport("VAPO").is_empty()  # lessons fly at Pune; without data/processed there is nothing to frame


func test_training_screen_has_map_panel_and_start_bar() -> String:
	var lm := _screen("training")
	if not (lm.page.get_script() as Script).resource_path.ends_with("training_page.gd") or lm.pages != [lm.page]:
		return "the panel holds the Training page"
	if not lm.map.visible or not lm.panel.visible or lm.primary_btn.text != "Start lesson  ▶" or not ScenicTheme.is_filled(lm.primary_btn):
		return "map, panel and a filled Start lesson button: '%s'" % lm.primary_btn.text
	if not lm.summary.text.begins_with("The controls"):
		return "the start bar names the chosen lesson: '%s'" % lm.summary.text
	if lm.panel.position.x + lm.panel.size.x > lm.size.x or lm.bar.position.x + lm.bar.size.x > lm.panel.position.x:
		return "panel on the right, start bar left of it"
	if lm.map.pins.is_empty() or int(lm.map.pins.values().reduce(func(a, b): return a + b, 0)) != lm.page.items().size():
		return "a pin per airport, counting every lesson: %s" % [lm.map.pins]
	var started := [false]
	lm.primary_pressed.connect(func(): started[0] = true)
	lm.primary_btn.pressed.emit()
	return "" if started[0] else "the button asks to start"


func test_choosing_a_lesson_frames_its_start_in_the_free_part_of_the_map() -> String:
	if not _has_data():
		return ""
	var lm := _screen("training")
	var free_w := lm.visible_map_width()
	if free_w >= lm.size.x or free_w < lm.size.x * 0.5:
		return "the panel covers the right of the map: free width %.0f of %.0f" % [free_w, lm.size.x]
	var at := func(id: String) -> int: return lm.page.items().find_custom(func(l): return l.id == id)
	var t: int = at.call("takeoff")  # on the runway
	lm.page._cards[t].pressed.emit()
	var runway: Dictionary = lm.map.start
	if runway.is_empty() or runway.from != Vector2.INF or lm.map.selected != "VAPO" or not SetupMapAirport.close(lm.map.view):
		return "takeoff: a runway start, close in on Pune: %s, %.1f nm" % [runway, lm.map.view.across_nm()]
	for end in LessonMap._runway_of(LessonMap.spec(lm.page.items()[t])):  # screenshot review: the runway ran off the left
		var px := lm.map.view.to_px(end)
		if px.x < 0.0 or px.x > free_w:
			return "takeoff: the whole runway is seen; an end is at x %.0f of 0..%.0f" % [px.x, free_w]
	var k: int = at.call("cruise")  # in the air
	lm.page._cards[k].pressed.emit()
	var st: Dictionary = lm.map.start
	if st.is_empty() or st.from == Vector2.INF:
		return "cruise: an air start with its track"
	for w in [st.pos, st.from]:
		var px := lm.map.view.to_px(w)
		if px.x < 0.0 or px.x > free_w or px.y < 0.0 or px.y > lm.size.y:
			return "%s is drawn at %s, outside the free part of the map (0..%.0f)" % [w, px, free_w]
	if lm.summary.text.find("Cruise") < 0:
		return "the start bar follows: " + lm.summary.text
	return ""


func test_help_level_keeps_the_pilots_pan() -> String:
	var lm := _screen("training")
	lm.map.view.pan_px(Vector2(120, 40))
	var c := lm.map.view.centre
	lm.page._help[1].pressed.emit()
	if not lm.map.view.centre.is_equal_approx(c):
		return "changing the help level must not move the map"
	return "" if lm.summary.text.ends_with("Hints only") else "the bar shows the help level"


func test_a_pinned_airport_chooses_its_first_item() -> String:
	var lm := _screen("challenges")
	var items: Array = lm.page.items()
	if lm.primary_btn.text != "Start challenge  ▶" or items.size() < 2:
		return "challenges: '%s', %d" % [lm.primary_btn.text, items.size()]
	var last: Dictionary = items[items.size() - 1]
	var icao := str(last.setup.airport)
	var want := LessonMap.first_at(items, icao)
	lm.map.airport_picked.emit(icao)
	if lm.page.selected() != want or not lm.page._cards[want].button_pressed:
		return "a click on %s should choose item %d, got %d" % [icao, want, lm.page.selected()]
	if lm.map.selected != icao:
		return "the map follows: %s" % lm.map.selected
	lm.map.airport_picked.emit("ZZZZ")  # nothing starts there: nothing changes
	return "" if lm.page.selected() == want else "an airport without items changes nothing"


func test_focused_card_is_chosen_and_enter_starts() -> String:
	var lm := _screen("challenges")
	var c: Button = lm.page._cards[1]
	c.grab_focus()
	if lm.page.selected() != 1 or not c.button_pressed:
		return "focusing a card chooses it (Up / Down walk the list): %d" % lm.page.selected()
	var started := [0]
	lm.primary_pressed.connect(func(): started[0] += 1)
	var e := InputEventKey.new()
	e.keycode = KEY_ENTER
	e.pressed = true
	c.gui_input.emit(e)
	return "" if started[0] == 1 else "Enter on a card starts it (%d)" % started[0]


func test_narrow_screen_gives_the_panel_the_width() -> String:
	var lm := _screen("training", Vector2(960, 540))
	if lm.map.visible or lm.panel.size.x < lm.size.x - 2.0 * LessonMapPage.MARGIN - 0.5:
		return "narrow: the map is hidden and the panel takes the width (%s)" % lm.panel.size
	if lm.panel.position.y + lm.panel.size.y > lm.bar.position.y or lm.back_btn.position.y + lm.back_btn.size.y > lm.panel.position.y + 0.5:
		return "narrow: Main menu above the panel, the start bar under it"
	lm.size = Vector2(1600, 900)
	lm._layout()
	if not lm.map.visible or lm.panel.size.x != LessonMapPage.PANEL_W or not lm.title.visible:
		return "wide again: the map is back"
	lm.size = Vector2(800, 340)  # 150% text in a 1280x720 window
	lm._layout()
	return "" if not lm.title.visible and not lm.prompt.visible else "a low window: the list gets the heading's room"


## Screenshot review: the start bar showed an empty box taller than the screen allowed (a wrapping label measured at no
## width), and choosing a lesson left the old card lit as well.
func test_start_bar_keeps_its_height_and_one_card_is_lit() -> String:
	var lm := _screen("challenges")
	if lm.bar.get_combined_minimum_size().y > LessonMapPage.BAR_H + 0.5:
		return "the start bar needs %.0f units, it has %.0f" % [lm.bar.get_combined_minimum_size().y, LessonMapPage.BAR_H]
	if lm.summary.text == "" or lm.bar.position.y + LessonMapPage.BAR_H > lm.size.y - LessonMapPage.BOTTOM + 0.5:
		return "the bar names the choice and ends above the attribution line"
	lm.page._select(2)
	var lit: Array = lm.page._cards.filter(func(c): return c.button_pressed)
	return "" if lit == [lm.page._cards[2]] else "only the chosen card is lit: %d lit" % lit.size()


## The page scripts are narrow columns now: nothing in them is wider than the panel.
func test_pages_fit_the_panel() -> String:
	for kind in ["training", "challenges"]:
		var lm := _screen(kind)
		var need := lm.page.get_combined_minimum_size().x
		if need > LessonMapPage.PANEL_W - 60.0:
			return "%s page needs %.0f units, the panel gives %.0f" % [kind, need, LessonMapPage.PANEL_W - 60.0]
		if not lm.page.find_children("*", "AirportDiagram", true, false).is_empty():
			return "%s: the small diagram is gone (the map shows the start)" % kind
	return ""
