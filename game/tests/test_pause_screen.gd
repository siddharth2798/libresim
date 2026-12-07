extends Node
## Full-screen pause (ui/pause_menu.gd, UI plan C 4.7): open / close state, Esc levels, key swallowing, the menu groups,
## pages as sheets, the shared confirm card for Restart / Main menu / Quit, the page list and that the embedded panels
## build in embedded mode.
## Built headless without frames, so layout is checked by screenshots (tests/showcase_scenes.gd
## "pause_*"), not here.

const Pause := preload("res://ui/pause_menu.gd")
const Pages := preload("res://ui/pause_pages.gd")
const Summary := preload("res://ui/pause_summary.gd")


class StubFdm extends Node:
	var paused := false
	var replaying := false


class StubFlight extends Node:
	var fdm_node := StubFdm.new()
	var _apt := "VAJJ"
	var resets := 0

	func _reset() -> void:
		resets += 1


func _make() -> Control:
	var f := StubFlight.new()
	f.add_child(f.fdm_node)
	add_child(f)
	var p := Control.new()
	p.set_script(Pause)
	p.set("flight", f)
	f.add_child(p)
	return p


func _free(p: Control) -> void:
	p.get_parent().free()


func _key(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = true
	return e


func teardown() -> void:
	AudioSettings.hold_game(false)


func _quiet(bus: String) -> bool:
	return AudioSettings.muted(bus) or AudioSettings.volume(bus) <= 0.0


func test_pause_silences_the_flight_until_resume() -> String:
	var saved := AudioSettings.muted("Engine")
	var p := _make()
	p.open()
	var err := ""
	for bus in ["Engine", "Environment", "Cockpit", "Radio"]:
		var i := AudioServer.get_bus_index(bus)
		if i < 0 or not AudioServer.is_bus_mute(i):
			err = "%s should be silent on the pause screen" % bus
			break
	var ui := AudioServer.get_bus_index("UI")
	if err == "" and (ui < 0 or AudioServer.is_bus_mute(ui) != _quiet("UI")):
		err = "menu audio should stay as it was set"
	elif err == "" and AudioSettings.muted("Engine") != saved:
		err = "the pause mute must not be saved"
	p.close()
	var eng := AudioServer.get_bus_index("Engine")
	if err == "" and (eng < 0 or AudioServer.is_bus_mute(eng) != _quiet("Engine")):
		err = "resume should bring the engine back"
	_free(p)
	return err


func test_open_pauses_and_close_resumes() -> String:
	var p := _make()
	var f: Node = p.get("flight")
	var err := ""
	p.open()
	if not p.visible or not f.fdm_node.paused or not Props.get_b("ui/pause_open"):
		err = "open should show the screen, pause the flight and set ui/pause_open"
	elif p.cur != "home" or get_viewport().gui_get_focus_owner() != p._nav["resume"]:
		err = "it should open on the home page with Resume focused"
	p.close()
	if err == "" and (p.visible or f.fdm_node.paused or Props.get_b("ui/pause_open")):
		err = "close should hide it, resume the flight and clear ui/pause_open"
	_free(p)
	return err


func test_esc_backs_out_one_level_then_resumes() -> String:
	var p := _make()
	var err := ""
	p.open()
	p.show_page("options")
	p._input(_key(KEY_ESCAPE))
	if not p.visible or p.cur != "home":
		err = "Esc on a page should return to the home page, still paused (cur=%s, visible=%s)" % [p.cur, p.visible]
	p._input(_key(KEY_ESCAPE))
	if err == "" and p.visible:
		err = "Esc on the home page should resume"
	_free(p)
	return err


func test_esc_cancels_a_pending_confirm_first() -> String:
	var p := _make()
	var err := ""
	p.open()
	p._act("quit")  # only asks; the game must still be running (this test is running)
	var q: ConfirmCard = p._confirm
	if q == null or q.get_parent() != p or q.action_text != "Quit game" or not p.modal_open():
		err = "Quit game should ask first, with the shared confirm card over the pause screen"
	p._input(_key(KEY_ESCAPE))
	if err == "" and (p._confirm != null or not p.visible or p.cur != "home"):
		err = "Esc should only answer the question with Go back"
	_free(p)
	return err


## UI plan C 4.7: Resume first, then the three groups in order; a page item opens a sheet (the menu and numbers go), Back
## returns to the menu with the item focused; moving the focus down the menu opens nothing.
func test_menu_groups_and_pages_open_as_sheets() -> String:
	var groups := Pages.ITEMS.filter(func(it): return it.has("group")).map(func(it): return it.group)
	if Pages.ITEMS[0].get("id", "") != "resume" or groups != ["This flight", "Game", "Leave"]:
		return "Resume, then This flight, Game, Leave: %s" % [groups]
	var p := _make()
	var err := ""
	p.open()
	p._on_nav_focus("options")
	if p.cur != "home" or p._sheet.visible:
		err = "focusing an item must not open its page (no preview)"
	p._on_nav("options")
	if err == "" and (p.cur != "options" or not p._sheet.visible or p._menu.visible or p._stats.visible or p._title.text != "Options"):
		err = "Options opens as a sheet: the menu and the numbers hide"
	p.back()
	if err == "" and (p.cur != "home" or not p._menu.visible or p._sheet.visible or get_viewport().gui_get_focus_owner() != p._nav["options"]):
		err = "Back returns to the menu with Options focused"
	_free(p)
	return err


func test_restart_asks_and_restarts_only_on_yes() -> String:
	var p := _make()
	var f: Node = p.get("flight")
	var err := ""
	p.open()
	p._act("restart")
	if p._confirm == null or f.resets != 0:
		err = "Restart asks first"
	else:
		p._confirm.go_back_btn.pressed.emit()
		if p._confirm != null or f.resets != 0 or not p.visible:
			err = "Go back keeps the flight paused and does not restart"
	if err == "":
		p._act("restart")
		p._confirm.action_btn.pressed.emit()
		if f.resets != 1 or p.visible or p._confirm != null:
			err = "Restart on the card restarts the flight and closes the pause screen (resets %d)" % f.resets
	_free(p)
	return err


## Screenshot review: at 1280 x 720 (100 %) the menu scrolled and hid Quit game. The whole menu must fit what is left
## between the header and the footer (720 less margins 48, header about 70, footer about 55, gaps 36: about 510 units).
func test_menu_fits_720_without_scrolling() -> String:
	var Layout := load("res://ui/pause_layout.gd")
	var m: Dictionary = Layout.menu(Pages.ITEMS, func(_id): pass, func(_id): pass)
	add_child(m.root)
	var need: float = m.root.get_combined_minimum_size().y
	m.root.free()
	return "" if need <= 500.0 else "the pause menu needs %.0f units; 1280 x 720 leaves about 510" % need


func test_fuel_left_reads_the_aircrafts_unit() -> String:
	var gal := Summary.fuel_text(2.72 * 31.0, {"fuel_kg_per_gal": 2.72})
	var kg := Summary.fuel_text(6420.0, {"fuel_unit": "kg", "fuel_kg_per_gal": 1.0})
	return "" if gal == "31 gal" and kg == "6,420 kg" else "fuel: '%s' / '%s'" % [gal, kg]


func test_other_keys_are_swallowed_but_navigation_keys_pass() -> String:
	var p := _make()
	var err := ""
	p.open()
	for code in [KEY_C, KEY_F9, KEY_F10, KEY_J, KEY_QUOTELEFT, KEY_N]:
		get_viewport().push_input(_key(KEY_SHIFT))  # clears the handled flag
		p._input(_key(code))
		if not get_viewport().is_input_handled():
			err = "key %s should be swallowed while paused" % OS.get_keycode_string(code)
	for code in [KEY_DOWN, KEY_UP, KEY_ENTER, KEY_LEFT, KEY_RIGHT, KEY_TAB]:
		get_viewport().push_input(_key(KEY_SHIFT))  # clears the handled flag
		p._input(_key(code))
		if get_viewport().is_input_handled():
			err = "navigation key %s must reach the menu" % OS.get_keycode_string(code)
	p.close()
	p._input(_key(KEY_C))  # closed: nothing is swallowed
	_free(p)
	return err


func test_held_keys_do_not_fly_the_aircraft_while_paused() -> String:
	var k := KeyboardControls.new()
	add_child(k)
	Props.set_v("ui/pause_open", true)
	var held := k._k("pitch_up")
	Props.set_v("ui/pause_open", false)
	k.free()
	return "" if not held else "held keys must count for nothing while the pause screen is open"


func test_every_item_is_well_formed() -> String:
	var ids := {}
	for it in Pages.ITEMS:
		if it.has("group"):
			continue
		var q: Array = it.get("confirm", [])
		if not q.is_empty() and (q.size() != 3 or str(q[1]).length() < 10):
			return "%s: a question needs a title, one sentence of reason and the action" % it.id
		if ids.has(it.id):
			return "duplicate item " + it.id
		ids[it.id] = true
		if it.kind == "page" and (not it.has("title") or not it.has("sub")):
			return "page item %s needs a title and a sub-title" % it.id
		if it.kind == "page" and not ["failures", "saves"].has(it.id):  # those two need the flight scene
			var n := Pages.build(it.id, null, null)
			if n == null:
				return "page %s does not build" % it.id
			n.free()
	return "" if ids.has("resume") and ids.has("quit") and ids.has("menu") else "Resume, Quit to menu and Quit game must be there"


func test_pages_are_built_once_and_only_the_current_one_shows() -> String:
	var p := _make()
	var err := ""
	p.open()
	p.show_page("options")
	p.show_page("controls")
	p.show_page("options")
	if p._pages.size() != 3:  # home, options, controls
		err = "expected 3 built pages, got %s" % [p._pages.keys()]
	else:
		for k in p._pages:
			var shown: bool = p._stats.visible if k == "home" else p._pages[k].visible  # home sits in the numbers column
			if shown != (k == "options"):
				err = "page %s visibility is wrong" % k
	p.close()
	_free(p)
	return err


func test_embedded_panels_have_no_hotkeys_and_stay_shown() -> String:
	for path in ["res://ui/settings_menu.gd", "res://ui/failures_panel.gd"]:
		var c := PanelContainer.new()
		c.set_script(load(path))
		c.set("embedded", true)
		add_child(c)
		var shown: bool = c.visible
		var e := InputEventKey.new()
		e.keycode = KEY_F10 if path.contains("settings") else KEY_F9
		e.pressed = true
		c._unhandled_key_input(e)
		var still: bool = c.visible
		c.free()
		if not shown or not still:
			return "%s: an embedded panel must stay visible and ignore its hotkey" % path
	return ""


func test_context_line_names_aircraft_airport_and_time() -> String:
	var p := _make()
	var s: String = load("res://ui/pause_summary.gd").context(p.get("flight"))
	_free(p)
	for need in ["Cessna 172", "VAJJ", "IST"]:
		if not s.contains(need):
			return "context line '%s' lacks '%s'" % [s, need]
	return ""
