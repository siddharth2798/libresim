extends Node
## "Who's flying?" on the start screen (ui/menu/pilots_page.gd, pilot_sheet.gd, pilot_flow.gd, pilot_chip.gd): the tiles for N
## pilots, which one has the focus, Enter flies as the focused pilot, the chip on Home, and that another pilot's files replace the
## first's. The sheet, manage mode and delete are in test_pilot_sheet.gd.
## The start screen runs with dry_run; the pilot list is a scratch store (Pilots.use_store), nothing of the player's is touched.

const ROOT := "user://_test_pilots_page/"

var _keep := {}
var _screen: Control


func teardown() -> void:
	if _screen != null and is_instance_valid(_screen):
		_screen.free()
	_screen = null
	Pilots.reset_store()
	if not _keep.is_empty():
		Session.setup = _keep.setup
		Session.skip_menu = _keep.skip
		Session.interactive_override = _keep.override
		Session.save_path = _keep.save
		_keep = {}
	PilotLegacy._remove(ROOT.trim_suffix("/"))


## A start screen over a scratch store holding `names` (colours in swatch order). ask: the launch asks who is flying.
func _open(names: Array = ["Asha", "Rohan", "Meera"], ask := true, files := {}) -> Control:
	_keep = {"setup": Session.setup, "skip": Session.skip_menu, "override": Session.interactive_override, "save": Session.save_path}
	PilotLegacy._remove(ROOT.trim_suffix("/"))
	var st := PilotStore.new(ROOT)
	for i in names.size():
		var id: String = st.create(names[i], PilotStore.COLORS[i][0]).id
		for f in files.get(names[i], {}):
			var fa := FileAccess.open(st.path_of(id, f), FileAccess.WRITE)
			fa.store_string(files[names[i]][f])
			fa.close()
	Pilots.use_store(st)
	Pilots.ask_override = 1 if ask else 0
	Session.skip_menu = false
	Session.interactive_override = 0
	Session.save_path = ""
	_screen = load("res://ui/menu/start_screen.tscn").instantiate()
	add_child(_screen)
	_screen.dry_run = true
	return _screen


func _page() -> PilotsPage:
	return _screen.screen("pilots")


func _key(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = true
	return e


func _id(pilot_name: String) -> String:
	for p in Pilots.store.pilots:
		if p.name == pilot_name:
			return p.id
	return ""


# ---- the tiles ----------------------------------------------------------------------------------

func test_a_launch_with_pilots_opens_on_the_tiles_with_one_tile_each() -> String:
	_open()
	var p := _page()
	if _screen.cur != "pilots" or p == null or not p.visible:
		return "a launch with pilots opens on Who's flying? (cur=%s)" % _screen.cur
	if p.tiles.size() != 3 or p.tiles.map(func(t): return t.name_label.text) != ["Asha", "Rohan", "Meera"]:
		return "one tile per pilot, in order: %s" % [p.tiles.map(func(t): return t.name_label.text)]
	if p.tiles[1].face.letter != "R" or p.tiles[1].face.fill != PilotStore.color_of("green") or p.tiles[0].sub_label.text != "New pilot":
		return "tile look: %s / %s / %s" % [p.tiles[1].face.letter, p.tiles[1].face.fill, p.tiles[0].sub_label.text]
	if p.title.text != "Who's flying?" or not p.add_btn.visible or p.add_btn.name_label.text != "Add pilot":
		return "heading '%s', Add tile visible %s" % [p.title.text, p.add_btn.visible]
	return ""


func test_the_pilot_who_flew_last_has_the_focus_and_the_pill_names_them() -> String:
	_open(["Asha", "Rohan", "Meera"], false)
	Pilots.store.switch_to(_id("Rohan"))
	_screen.free()
	_screen = null
	_open_again()
	var p := _page()
	if get_viewport().gui_get_focus_owner() != p.tiles[1]:
		return "Rohan flew last: his tile should have the focus (got %s)" % get_viewport().gui_get_focus_owner()
	return "" if p.fly_btn.text == "Fly as Rohan  ▶" else "pill says '%s'" % p.fly_btn.text


func _open_again() -> void:
	Pilots.picked = false
	Pilots.ask_override = 1
	_screen = load("res://ui/menu/start_screen.tscn").instantiate()
	add_child(_screen)
	_screen.dry_run = true


func test_moving_the_focus_changes_who_the_pill_flies_as() -> String:
	_open()
	var p := _page()
	p.tiles[2].grab_focus()
	if p.fly_btn.text != "Fly as Meera  ▶":
		return "pill should follow the focus: '%s'" % p.fly_btn.text
	p.add_btn.grab_focus()
	return "" if p.fly_btn.text == "Fly as Meera  ▶" else "the Add tile keeps the last pilot on the pill: '%s'" % p.fly_btn.text


func test_five_pilots_leave_no_room_for_the_add_tile() -> String:
	_open(["A", "B", "C", "D", "E"])
	var p := _page()
	return "" if p.tiles.size() == 5 and not p.add_btn.visible else "five pilots: %d tiles, Add visible %s" % [p.tiles.size(), p.add_btn.visible]


func test_the_row_fits_the_window_at_every_ui_scale() -> String:
	for units in [Vector2(1280, 720), Vector2(1024, 576), Vector2(853, 480), Vector2(640, 360), Vector2(1920, 1080), Vector2(1100, 720)]:
		var k := PilotsPage.scale_for(units)
		var row := PilotsPage.ROW_UNITS * k
		if row > units.x - 2.0 * PilotsPage.MARGIN_X + 0.5:
			return "%s: five tiles are %d units wide at scale %.2f, the window leaves %d" % [units, row, k, units.x - 2.0 * PilotsPage.MARGIN_X]
		if (168.0 + 52.0 + 200.0) * k > units.y:
			return "%s: the tiles and the pill need more height than the window has at scale %.2f" % [units, k]
	return "" if is_equal_approx(PilotsPage.scale_for(Vector2(1280, 720)), 1.0) else "100 % UI scale at 1280 x 720 is the design size"


# ---- flying ---------------------------------------------------------------------------------------

func test_enter_on_a_tile_flies_as_that_pilot_and_reads_their_files() -> String:
	_open(["Asha", "Rohan"], true, {"Asha": {"last_flight.json": '{"airport":"VABB"}'}, "Rohan": {"last_flight.json": '{"airport":"VOMM"}'}})
	var p := _page()
	p.tiles[1].grab_focus()
	p.tiles[1].pressed.emit()  # Enter on a focused button
	if Pilots.current_id() != _id("Rohan") or _screen.cur != "home" or not Pilots.picked:
		return "Rohan should be the pilot, on Home (current %s, screen %s)" % [Pilots.current().get("name"), _screen.cur]
	if str(Session.setup.airport) != "VOMM":
		return "Rohan's own last flight should be loaded (airport %s)" % Session.setup.airport
	if _screen.top_bar.pilot_chip.text != "Rohan" or not _screen.top_bar.pilot_chip.visible:
		return "the chip on Home names the pilot: '%s'" % _screen.top_bar.pilot_chip.text
	return "" if PilotStore.new(ROOT).current_id() == _id("Rohan") else "the choice is remembered for next time"


func test_the_pill_flies_as_the_focused_pilot() -> String:
	_open()
	var p := _page()
	p.tiles[2].grab_focus()
	p.fly_btn.pressed.emit()
	return "" if Pilots.current().get("name") == "Meera" and _screen.cur == "home" else "the pill flies as %s" % Pilots.current().get("name")


func test_a_launch_that_does_not_ask_goes_straight_to_home() -> String:
	_open(["Asha", "Rohan"], false)
	return "" if _screen.cur == "home" else "tests, probes and command-line flights never see the tiles (cur=%s)" % _screen.cur


func test_the_chip_is_on_home_only_and_leads_back_to_the_tiles() -> String:
	_open()
	_page().tiles[0].pressed.emit()
	var chip: PilotChip = _screen.top_bar.pilot_chip
	if _screen.cur != "home" or not chip.visible:
		return "the chip shows on Home"
	chip.pressed.emit()
	if _screen.cur != "pilots" or chip.visible:
		return "the chip leads back to the tiles and is not shown there (cur=%s)" % _screen.cur
	var e := _key(KEY_ESCAPE)
	_screen._unhandled_key_input(e)
	return "" if _screen.cur == "home" else "Esc on the tiles returns to Home once a pilot was chosen (cur=%s)" % _screen.cur


func test_the_chip_is_part_of_homes_tab_ring() -> String:
	_open(["Asha"], false)
	var home: Control = _screen.screen("home")
	var chip: Control = _screen.top_bar.pilot_chip
	return "" if chip in home.outer else "Tab from the last link should reach the pilot chip"


func test_another_pilots_files_replace_what_the_first_pilots_screens_cached() -> String:
	_open(["Asha", "Rohan"], false)
	var keys := KeyBindings.defaults()
	keys.mixture_rich = [KeyBindings.spec(KEY_Q)]
	KeyBindings.save_to(keys, Pilots.path("key_bindings.json"))
	_screen.go("controls")
	var first: int = _screen.screen("controls").get_instance_id()
	_screen.pilot_flow.pick(_id("Rohan"))
	if _screen.screen("controls") != null or _screen.cur != "home":
		return "screens built for Asha must be dropped when Rohan is picked (controls still there: %s)" % [_screen.screen("controls")]
	_screen.go("controls")
	if _screen.screen("controls").get_instance_id() == first or KeyBindings.load_from().mixture_rich[0].key == KEY_Q:
		return "the Controls page should be built again from Rohan's bindings"
	return ""

