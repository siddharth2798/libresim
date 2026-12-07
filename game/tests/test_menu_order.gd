extends Node
## Free flight's tabs (ui/menu/scenic_flow.gd, UI plan C): Where opens first, then Aircraft, Conditions, Extras, in any
## order. The airport page (air-start height and distance, runways long enough, stands that suit it) shows what the
## aircraft chosen on the Aircraft tab needs whenever Where is opened again.

var _was_skip := false
var _keep := {}


func _open(aircraft := "c172") -> Control:
	_was_skip = Session.skip_menu
	_keep = Session.setup.duplicate(true)
	Session.skip_menu = false
	Session.setup = Session.DEFAULT.duplicate(true)
	Session.setup.aircraft = aircraft
	var s: Control = load("res://ui/menu/start_screen.tscn").instantiate()
	add_child(s)
	s.go("flight")
	return s


func _close(s: Control) -> void:
	s.free()
	Session.skip_menu = _was_skip
	Session.end_lesson()
	Session.setup = _keep


## Click this aircraft's chip on the aircraft page.
func _pick(page: Control, id: String) -> bool:
	return page.choose_id(id)


func test_menu_order_where_then_aircraft_then_conditions_then_extras() -> String:
	var s := _open()
	var f: Control = s.screen("flight")
	f.enter()
	var tabs: Array = f.panel.TABS.map(func(t): return t[0])
	var err := ""
	if tabs != ["where", "aircraft", "conditions", "extras"]:
		err = "tab order: %s" % [tabs]
	elif f.panel.cur != "where" or not f.pages.airport.is_visible_in_tree():
		err = "Free flight should open on Where, with the airport (at %s)" % f.panel.cur
	else:
		var want := {"aircraft": "aircraft", "airport": "where", "route": "where", "weather": "conditions", "failures": "extras", "recording": "extras"}
		for k in want:
			if not f.panel.bodies[want[k]].is_ancestor_of(f.pages[k]):
				err = "the %s page should sit in the %s tab" % [k, want[k]]
				break
		if err == "" and f.pages.aircraft.get_script().resource_path != "res://ui/menu/aircraft_page.gd":
			err = "the Aircraft tab holds the aircraft page"
		elif err == "" and not f.sheet.is_ancestor_of(f.pages.livery):
			err = "the livery page sits in the Paint sheet"
	_close(s)
	return err


func test_menu_order_aircraft_is_chosen_when_the_airport_page_shows() -> String:
	var s := _open("no_such_aircraft")  # a remembered aircraft that is gone
	var f: Control = s.screen("flight")
	var chosen: String = str(Session.setup.aircraft)
	var err := ""
	if not AircraftDef.list_ids().has(chosen):
		err = "an unknown aircraft must be replaced by a listed one, setup has '%s'" % chosen
	elif f.pages.aircraft.selected_id() != chosen:
		err = "the aircraft page should show the setup's aircraft '%s' selected" % chosen
	_close(s)
	return err


func test_menu_order_airport_page_follows_the_aircraft_chosen_on_the_aircraft_tab() -> String:
	var s := _open()
	var f: Control = s.screen("flight")
	var air: Control = f.pages.airport
	var err := ""
	f.show_tab("aircraft")
	if not _pick(f.pages.aircraft, "a320"):
		err = "no a320 in the aircraft list"
	else:
		f.show_tab("where")  # the airport page reads the aircraft chosen on the Aircraft tab
		if not air.is_visible_in_tree():
			err = "Where should show the airport page"
		elif [air._alt.value, air._dist.value] != [2200.0, 7.0] or not air._air_note.text.contains("2,200 ft"):
			err = "A320 air start: %s ft, %s nm, note '%s'" % [air._alt.value, air._dist.value, air._air_note.text]
	if err == "":
		f.show_tab("aircraft")
		_pick(f.pages.aircraft, "c172")
		f.show_tab("where")
		if [air._alt.value, air._dist.value] != [900.0, 3.0] or not air._air_note.text.contains("900 ft"):
			err = "C172 air start after switching back: %s ft, %s nm, note '%s'" % [air._alt.value, air._dist.value, air._air_note.text]
	_close(s)
	return err


func test_aircraft_page_has_a_chip_and_a_picture_for_every_aircraft() -> String:
	var s := _open()
	var page: Control = s.screen("flight").pages.aircraft
	var err := ""
	for id in AircraftDef.list_ids():
		if not page._chips.has(id):
			err = "no chip for '%s'" % id
		elif AircraftDef.load_def(id).preview() == null:
			err = "'%s' has no preview.jpg (tests/render_aircraft_previews.gd renders it)" % id
		elif not page.choose_id(id) or page.selected_id() != id or not page._chips[id].button_pressed:
			err = "choosing '%s' did not select its chip" % id
		if err != "":
			break
	_close(s)
	return err


## The airport page is built once; after the aircraft page changes the aircraft, showing it again must re-mark the runways
## that are too short for the new aircraft and re-filter the stands.
func test_airport_page_refreshes_its_lists_for_a_new_aircraft() -> String:
	var keep := Session.setup.duplicate(true)
	Session.setup = Session.DEFAULT.duplicate(true)
	Session.setup.start = "runway"
	Session.setup.aircraft = "c172"
	var page: Control = load("res://ui/menu/airport_page.gd").new()
	add_child(page)
	var short_m := float(GroundParams.ground(AircraftDef.load_def("a320")).min_runway_m)
	var apt := {}
	for a in page._airports:
		for r in a.runways:
			if float(r.length) < short_m:
				apt = a
		if not apt.is_empty():
			break
	var err := ""
	if apt.is_empty():
		err = "no airport with a runway shorter than the A320's %d m in the data" % int(short_m)
	else:
		page._select(apt)
		var marked := func() -> int:  # the runway ends the page flags "short" (U5: chips replaced the drop-down)
			return page.short_runway_count()
		if marked.call() != 0:
			err = "the C172 should find no runway too short at %s" % apt.icao
		Session.setup.aircraft = "a320"  # what the aircraft page does
		page.hide()
		page.show()
		if err == "" and marked.call() == 0:
			err = "after switching to the A320 the runways of %s that are too short are not marked" % apt.icao
	page.free()
	Session.setup = keep
	return err
