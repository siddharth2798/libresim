extends Node
## The map-and-steps Free-flight setup (scenic_flow.gd, setup_panel.gd, ready_pill.gd, fly_bar.gd, airport_page.gd map mode),
## built in the start screen, dry run: map picks change the setup like the panel, links jump to tabs, Back / Next walk the
## steps, Fly turns amber and still flies, Esc and Main menu go home. Session.setup is restored after every test.

var _keep := {}
var _nodes: Array[Node] = []


func _open() -> Control:
	_keep = {"setup": Session.setup.duplicate(true), "skip": Session.skip_menu, "override": Session.interactive_override}
	Session.skip_menu = false
	Session.interactive_override = 0
	Session.setup = Session.DEFAULT.duplicate(true)
	var s: Control = load("res://ui/menu/start_screen.tscn").instantiate()
	add_child(s)
	s.dry_run = true
	_nodes.append(s)
	s.go("flight")
	var f: Control = s.screen("flight")
	f.size = Vector2(1600, 800)
	f._layout()
	return s


func teardown() -> void:
	for n in _nodes:
		if is_instance_valid(n):
			n.free()
	_nodes.clear()
	if not _keep.is_empty():
		Session.setup = _keep.setup
		Session.skip_menu = _keep.skip
		Session.interactive_override = _keep.override
		_keep = {}


func test_opens_on_where_with_the_map_on_the_departure() -> String:
	var s := _open()
	var f: Control = s.screen("flight")
	if f.get_script().resource_path != "res://ui/menu/scenic_flow.gd" or f.get("map") == null:
		return "Free flight should be the map-and-tabs setup (scenic_flow.gd)"
	if f.panel.cur != "where" or not f.pages.airport.map_mode:
		return "Where first, with the airport page in map mode"
	if f.map.selected != str(Session.setup.airport):
		return "the map should select the departure %s, has '%s'" % [Session.setup.airport, f.map.selected]
	if f.pages.size() != 7:
		return "every setup page has a home in a tab: %d" % f.pages.size()
	return ""


func test_map_picks_change_the_setup_like_the_panel() -> String:
	var s := _open()
	var f: Control = s.screen("flight")
	f.map.airport_picked.emit("VAPO")
	if Session.setup.airport != "VAPO":
		return "a map pick should set the departure: %s" % Session.setup.airport
	f.refresh_chrome()
	if f.map.selected != "VAPO":
		return "the map follows the new departure"
	var rows: Array = f.pages.airport.stand_rows()
	if rows.is_empty():
		return "VAPO offers no stand to test with"
	f.map.stand_picked.emit(rows[0].stand)
	if Session.setup.start != "stand" or Session.setup.stand != rows[0].name:
		return "a stand picked on the map is a stand start: %s %s" % [Session.setup.start, Session.setup.stand]
	f.refresh_chrome()
	if f.map.sel.get("stand", "") != rows[0].name or f.map.stands.size() != rows.size():
		return "the map shows the stands on offer and the chosen one"
	f.map.runway_picked.emit(str(f.pages.airport.current_airport().runways[0].ends[0].ident))
	return "" if Session.setup.start == "runway" else "a runway picked on the map from a stand is a runway start"


func test_tabs_keys_and_links() -> String:
	var s := _open()
	var f: Control = s.screen("flight")
	var want := {KEY_2: "aircraft", KEY_3: "conditions", KEY_4: "extras", KEY_1: "where"}
	for k in want:
		var e := InputEventKey.new()
		e.keycode = k
		e.pressed = true
		f._unhandled_key_input(e)
		if f.panel.cur != want[k]:
			return "key %s should open %s, at %s" % [OS.get_keycode_string(k), want[k], f.panel.cur]
	f.fly_bar.link.emit("conditions")
	if f.panel.cur != "conditions":
		return "a sentence link opens its tab"
	f.pill.jump.emit("aircraft")
	if f.panel.cur != "aircraft":
		return "a pill reason opens its tab"
	f.panel.next_tab(1)
	return "" if f.panel.cur == "conditions" else "next_tab goes in order"


func test_pill_and_fly_follow_the_checks() -> String:
	var s := _open()
	var f: Control = s.screen("flight")
	f.refresh_chrome()
	if f.pill.level() != SetupChecks.worst(SetupChecks.checks(Session.setup)):
		return "the pill shows the worst check"
	Session.setup.aircraft = "a320"
	Session.setup.fuel_gal = 19400.0
	Session.setup.cabin_kg = 14000.0
	Session.setup.cargo_kg = 5000.0
	f.refresh_chrome()
	if f.pill.level() != "bad" or not f.fly_bar.fly_btn.text.begins_with("Fly anyway"):
		return "an over-weight A320 makes the pill red and Fly 'Fly anyway'"
	if ScenicTheme.is_filled(f.fly_bar.fly_btn) or f.panel.level("aircraft") != "bad" or not f.panel.tab_btns.aircraft.text.ends_with("▲"):
		return "before the last step Fly is outlined (amber); the Aircraft tab is marked ▲"
	f.pill.head.pressed.emit()
	if not f.pill.list_open() or f.pill.rows.is_empty():
		return "clicking the pill lists the reasons"
	f.pill.rows[0].pressed.emit()
	if f.panel.cur != "aircraft":
		return "the weight reason jumps to Aircraft"
	f.fly_bar.fly_btn.pressed.emit()
	return "" if s._confirm != null and s.flights_started == 0 else "Fly anyway asks first (start_screen)"


## Guided steps: numbered tabs (ticked once passed), Back / Next footer, Next is Fly on the last step, Fly bar filled only there.
func test_steps_next_back_and_fly() -> String:
	var s := _open()
	var f: Control = s.screen("flight")
	var p: Control = f.panel
	Session.setup.airport = "ZZZZ"  # no runway data: nothing to ask about
	f.refresh_chrome()
	if p.step_label.text != "Step 1 of 4" or not p.back_btn.disabled or p.next_btn.text != "Next: Aircraft  →" or p.hint.text != p.HINT \
			or ScenicTheme.is_filled(f.fly_btn) or not ScenicTheme.is_filled(p.next_btn) or p.tab_btns.where.mark() != "1":
		return "step 1: '%s', Back disabled %s, filled Next '%s', Fly outlined" % [p.step_label.text, p.back_btn.disabled, p.next_btn.text]
	p.next_btn.pressed.emit()
	if p.cur != "aircraft" or p.tab_btns.where.mark() != "done" or p.tab_btns.aircraft.mark() != "2" or p.back_btn.disabled:
		return "Next goes to Aircraft and ticks Where: %s %s" % [p.cur, p.tab_btns.where.mark()]
	p.back_btn.pressed.emit()
	if p.cur != "where" or p.tab_btns.aircraft.mark() != "done" or p.tab_btns.where.mark() != "1":
		return "Back goes to Where; Aircraft keeps its tick (seen)"
	for i in 3: p.next_btn.pressed.emit()
	if p.cur != "extras" or p.step_label.text != "Step 4 of 4" or not p.next_btn.text.begins_with("Fly") or not ScenicTheme.is_filled(f.fly_btn):
		return "last step: Next reads Fly, the Fly bar's Fly is filled ('%s')" % p.next_btn.text
	p.next_btn.pressed.emit()
	if s.flights_started != 1 or p.cur != "extras": return "Fly in the footer flies like the Fly bar (%d)" % s.flights_started
	f.enter()  # opening Free flight again starts the steps over
	f.size = Vector2(900, 600)
	f._layout()
	return "" if p.tab_btns.aircraft.mark() == "2" and p.footer.is_visible_in_tree() and p.get_combined_minimum_size().y <= p.size.y \
		else "Free flight opened again starts the steps over; narrow: the footer fits the panel"


func test_ready_setup_flies_and_back_goes_home() -> String:
	var s := _open()
	var f: Control = s.screen("flight")
	Session.setup.airport = "ZZZZ"  # no runway data: nothing to ask about
	f.refresh_chrome()
	f.fly_bar.fly_btn.pressed.emit()
	if s.flights_started != 1:
		return "a ready setup flies at once (%d)" % s.flights_started
	f.back_btn.pressed.emit()
	return "" if s.cur == "home" else "Main menu returns home"


func test_narrow_screen_puts_the_map_behind_a_toggle() -> String:
	var s := _open()
	var f: Control = s.screen("flight")
	f.size = Vector2(900, 600)
	f._layout()
	if not f.panel.visible or not f.panel.map_btn.visible:
		return "narrow: the panel shows with a Map button"
	if f.panel.size.x < 900 - 2 * f.MARGIN - 1:
		return "narrow: the panel takes the width"
	f.panel.map_btn.pressed.emit()
	if f.panel.visible or not f.map_only:
		return "Map hides the panel"
	f.go_back()
	return "" if f.panel.visible and not f.map_only else "Esc brings the panel back"


## C3b: the Aircraft tab is one narrow column that fits the panel; the livery editor is a sheet behind the Paint row.
func test_aircraft_tab_is_narrow_and_livery_is_a_sheet() -> String:
	var s := _open()
	var f: Control = s.screen("flight")
	f.show_tab("aircraft")
	var ac: Control = f.pages.aircraft
	if not ac.narrow or not ("aircraft" in f.NARROW_TABS):
		return "the aircraft page should run narrow in a narrow tab"
	if is_equal_approx(f.panel.size.x, f.PANEL_W) == false:
		return "the Aircraft tab uses the narrow panel (%.0f)" % f.panel.size.x
	var inner: float = f.PANEL_W - 2 * 18.0 - 14.0  # panel margins and the scroll bar
	if ac.get_combined_minimum_size().x > inner + 0.5:
		return "the aircraft page needs %.0f units, the panel has %.0f" % [ac.get_combined_minimum_size().x, inner]
	if ac.loading_note.text != "Too heavy or out of balance is allowed, but it flies worse." or ac.loading_note.tooltip_text != ac.LOADING_NOTE:
		return "the loading line is short on screen, the whole sentence on hover"
	var lv: Control = f.pages.livery
	if lv.get_parent() == null or not f.sheet.is_ancestor_of(lv):
		return "the livery page lives in the sheet, not in a tab"
	if f.sheet.is_open():
		return "the sheet starts closed"
	f.sheet.paint_btn.pressed.emit()
	if not f.sheet.is_open():
		return "Paint opens the sheet"
	var e := InputEventKey.new()
	e.keycode = KEY_3
	e.pressed = true
	f._unhandled_key_input(e)
	if f.panel.cur != "aircraft":
		return "tab keys do nothing while the sheet is open"
	f.go_back()
	if f.sheet.is_open() or s.cur != "flight":
		return "Esc closes the sheet first, and stays in the setup"
	f.refresh_chrome()
	return "" if f.sheet._value.text == FlowValues.rail_value("livery", Session.setup) else "the Paint row says what is painted"


## C3c: the Conditions tab is one narrow column that fits the panel, with More weather still folding.
func test_conditions_tab_is_narrow() -> String:
	var s := _open()
	var f: Control = s.screen("flight")
	f.show_tab("conditions")
	var c: Control = f.pages.weather
	if not c.narrow or not is_equal_approx(f.panel.size.x, f.PANEL_W):
		return "the conditions page runs narrow in the narrow panel (%.0f)" % f.panel.size.x
	var inner: float = f.PANEL_W - 2 * 18.0 - 14.0
	var was: bool = c._more_open
	for open in [false, true]:
		c._show_more(open)
		if c.get_combined_minimum_size().x > inner + 0.5:
			c._show_more(was)
			return "the conditions page needs %.0f units (More weather %s), the panel has %.0f" % [c.get_combined_minimum_size().x, open, inner]
	c._show_more(false)
	if c._more.visible:
		c._show_more(was)
		return "More weather folds"
	if c._weather_row.button("Monsoon").tooltip_text != WeatherChoices.WEATHER_TIPS.Monsoon or c._help.turbulence.text != "Light at a third, severe at full." \
			or not c._help.icing.tooltip_text.begins_with("Supercooled") or c._help.icing.text != "Ice forms in cloud, +2 to -20 °C.":
		return "less text: one tooltip line per weather chip, short turbulence / icing lines with the detail on hover"
	c._dial.direction_picked.emit(120.0)
	c._show_more(was)
	return "" if is_equal_approx(float(Session.setup.wind_dir_deg), 120.0) else "the wind dial still sets the wind"


## C3d: every tab is narrow; Extras holds failures and recording and fits the panel.
func test_extras_tab_is_narrow() -> String:
	var s := _open()
	var f: Control = s.screen("flight")
	f.show_tab("extras")
	if f.NARROW_TABS.size() != 4 or not is_equal_approx(f.panel.size.x, f.PANEL_W):
		return "every tab uses the narrow panel (%.0f)" % f.panel.size.x
	var inner: float = f.PANEL_W - 2 * 18.0 - 14.0
	for k in ["failures", "recording"]:
		var p: Control = f.pages[k]
		if not p.narrow or not f.panel.bodies.extras.is_ancestor_of(p):
			return "%s should be narrow, in Extras" % k
		if p.get_combined_minimum_size().x > inner + 0.5:
			return "%s needs %.0f units, the panel has %.0f" % [k, p.get_combined_minimum_size().x, inner]
	return "" if not f.panel.bodies.extras.is_ancestor_of(f.pages.route) else "the route is no longer in Extras"


## C3d: the Route row in Where swaps in the route page and puts the route map in the setup map's place; route edits
## change the setup, the setup map draws the planned route, Esc goes back to the start.
func test_route_is_edited_from_where_on_the_map() -> String:
	var s := _open()
	var f: Control = s.screen("flight")
	var rp: Control = f.pages.route
	if not f.panel.bodies.where.is_ancestor_of(rp) or rp.visible or not f.pages.airport.visible:
		return "the route page sits in Where, hidden behind the Route row"
	if rp.map != f.route_map or f.route_map.get_parent() != f:
		return "the route page edits on the setup screen's own route map"
	f.route_row.button.pressed.emit()
	if not f.route_editing or not rp.visible or f.pages.airport.visible:
		return "the Route row opens the route page in place of the airport"
	if not f.route_map.visible or f.map.visible:
		return "while editing, the route map takes the setup map's place"
	if f.pill.visible or f.back_btn.visible:
		return "while editing, the pill and Main menu give the map its top left"
	if f.route_map.position.y + f.route_map.size.y > f.fly_bar.position.y:
		return "the route map ends above the Fly bar (its scale bar shows)"
	var inner: float = f.PANEL_W - 2 * 18.0 - 14.0
	if rp.get_combined_minimum_size().x > inner + 0.5:
		return "the route page needs %.0f units, the panel has %.0f" % [rp.get_combined_minimum_size().x, inner]
	rp.set_destination("VAPO")
	if str(RouteEdit.route_of(Session.setup).dest) != "VAPO":
		return "a destination picked in the route page goes into the setup"
	f.refresh_chrome()
	if f.map.route_legs.is_empty():
		return "the setup map has the planned route to draw"
	f.show_tab("aircraft")
	if f.route_map.visible or not f.map.visible:
		return "another tab shows the setup map again"
	f.show_tab("where")
	f.go_back()
	if f.route_editing or not f.pages.airport.visible or s.cur != "flight":
		return "Esc leaves the route editing first and stays in the setup"
	return "" if f.route_row.button.text == "Edit route" else "with a route planned the row offers Edit route: '%s'" % f.route_row.button.text


func test_extras_mark() -> String:
	if load("res://ui/menu/scenic_flow.gd").extras_level(Session.DEFAULT.duplicate(true), []) != "none":
		return "nothing optional on: no mark"
	var on: Dictionary = Session.DEFAULT.duplicate(true)
	on.record = true
	return "" if load("res://ui/menu/scenic_flow.gd").extras_level(on, []) == "ok" else "recording on marks Extras ready"
