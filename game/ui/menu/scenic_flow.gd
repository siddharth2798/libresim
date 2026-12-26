extends Control
## Free flight, UI plan C (4.2; docs/UI-PLAN-C.md): the region map fills the screen (SetupMap), the side panel holds four
## tabs as numbered steps with Back / Next in its footer (SetupPanel: Where, Aircraft, Conditions, Extras; the last step's
## Next is Fly), the readiness pill sits top left (ReadyPill) and the Fly bar bottom left (FlyBar: the setup as one
## sentence, and Fly, usable at every step: outlined until the last step, filled there). The footer stays while the
## route is edited (the route page has its own Back to start). The setup pages are the same ui/menu/*_page.gd scripts as the
## stepper's; the airport page runs in map mode, so a click on the map and a pick in the panel end in the same calls.
## The Free-flight setup (since C3e; it replaced the step-by-step start_flow.gd). Every tab is one narrow column: Where (the airport page in map mode;
## under it the Route row, which swaps in the route page and puts a RouteMap in the setup map's place while the route is
## edited), Aircraft (with the livery editor as a sheet behind a Paint row), Conditions, Extras (failures, recording).
## Keys: 1-4 tabs, Ctrl+Tab / Page Up / Page Down switch tabs, Ctrl+Enter flies, Esc goes back (start_screen.gd).

signal fly_requested
signal back_pressed

## [setup key, page script, tab] in the stepper's order (FlowValues.KEYS).
const PAGES := [
	["aircraft", "res://ui/menu/aircraft_page.gd", "aircraft"],
	["livery", "res://ui/menu/livery_page.gd", "sheet"],  # opened from the Aircraft tab's Paint row (livery_sheet.gd)
	["airport", "res://ui/menu/airport_page.gd", "where"],
	["route", "res://ui/menu/route_page.gd", "where"],  # behind the Where tab's Route row (route_row.gd)
	["weather", "res://ui/menu/conditions_page.gd", "conditions"],
	["failures", "res://ui/menu/failures_page.gd", "extras"],
	["recording", "res://ui/menu/recording_page.gd", "extras"],
]
const NARROW_TABS := ["where", "aircraft", "conditions", "extras"]  # every tab is laid out for the narrow panel
const NARROW_PAGES := ["aircraft", "weather", "failures", "recording", "route"]  # pages with a `narrow` mode
const PANEL_W := 500.0  # two aircraft chips side by side (2 x 210) with the panel's margins and scroll bar
const WIDE_W := 1180.0
const MARGIN := 24.0
const NARROW_SCREEN := 1100.0  # below this width the panel takes the screen and the map is a toggle

var map: SetupMap
var panel: PanelContainer  # setup_panel.gd
var pill: VBoxContainer  # ready_pill.gd
var fly_bar: PanelContainer  # fly_bar.gd
var fly_btn: Button  # the Fly bar's button: the one filled button of the setup
var back_btn: Button
var sheet: Control  # livery_sheet.gd: the livery editor over the setup
var route_map: RouteMap  # the route page's map: in the setup map's place while the route is edited
var route_row: HBoxContainer  # route_row.gd
var route_editing := false
var pages := {}  # setup key -> page
var map_only := false  # narrow screens: the map shown instead of the panel
var _sig := 0  # hash of Session.setup at the last repaint


func _init() -> void:
	size_flags_horizontal = SIZE_EXPAND_FILL
	size_flags_vertical = SIZE_EXPAND_FILL
	map = SetupMap.new()
	map.set_data(RouteEdit.db(), RoutePageData.airports())
	add_child(map)
	route_map = RouteMap.new()
	route_map.visible = false
	add_child(route_map)
	panel = load("res://ui/menu/setup_panel.gd").new()
	add_child(panel)
	sheet = load("res://ui/menu/livery_sheet.gd").new()
	route_row = load("res://ui/menu/route_row.gd").new()
	route_row.toggled.connect(set_route_editing)
	for p in PAGES:
		var page := SheetFrame.make_page(p[1])
		if p[0] == "airport":
			page.set("map_mode", true)
		if p[0] in NARROW_PAGES:
			page.set("narrow", true)
		if p[0] == "route":
			page.set("external_map", route_map)
			page.visible = false  # shown by the Route row
		page.connect("changed", refresh_chrome)
		if p[2] == "sheet":
			sheet.set_page(page)
		else:
			panel.add_page(p[2], page)
		pages[p[0]] = page
		if p[0] == "aircraft":
			panel.add_page("aircraft", sheet.row)  # Livery  Factory  [Paint], under the aircraft
		if p[0] == "airport":
			panel.add_page("where", route_row)  # Route  No route  [Plan a route], under the airport
	pill = load("res://ui/menu/ready_pill.gd").new()
	add_child(pill)
	back_btn = HomeScrim.top_link("◀  Main menu")
	back_btn.pressed.connect(func(): back_pressed.emit())
	add_child(back_btn)
	fly_bar = load("res://ui/menu/fly_bar.gd").new()
	fly_btn = fly_bar.fly_btn
	add_child(fly_bar)
	add_child(sheet)  # last: over everything else
	map.airport_picked.connect(func(icao): pages.airport.pick_airport(icao))
	map.runway_picked.connect(func(id): pages.airport.pick_runway(id))
	map.stand_picked.connect(func(st): pages.airport.pick_stand(str(st.get("name", st.get("ref", "")))))
	fly_bar.link.connect(show_tab)
	fly_bar.fly.connect(func(): fly_requested.emit())
	pill.jump.connect(show_tab)
	panel.fly_pressed.connect(func(): fly_requested.emit())  # the footer's Fly on the last step: what the Fly bar does
	panel.tab_changed.connect(func(_id):
		fly_bar.set_primary(panel.is_last())  # Fly is outlined until the last step, filled there
		_layout())
	panel.map_toggled.connect(func(): set_map_only(true))
	resized.connect(_layout)
	Scenery.changed.connect(func():  # a region came in, or its download started or stopped
		if is_visible_in_tree():
			refresh_chrome())


## Called each time Free flight is opened from the home screen: the Where tab, the map on the departure.
func enter() -> void:
	map_only = false
	panel.seen = 0  # the steps start over: no ticks
	show_tab("where")
	refresh_chrome()
	map.show_airport(str(Session.setup.get("airport", "")), true)


func show_tab(id: String) -> void:
	set_map_only(false)
	var changed_tab: bool = panel.cur != id
	panel.show_tab(id)
	_layout()
	if changed_tab:
		Motion.appear(panel.bodies.get(id))


## Show the page of one setup step (FlowValues.KEYS: "aircraft", "livery", "airport", "route", "weather", "failures",
## "recording"): its tab, and for the livery the sheet, for the route the route editing (tests, debug scenes, links).
func show_page(key: String) -> void:
	if key == "route":
		set_route_editing(true)
		return
	if route_editing:
		set_route_editing(false)
	if key == "livery":
		show_tab("aircraft")
		sheet.open()
		return
	for p in PAGES:
		if p[0] == key:
			show_tab(p[2])


## Edit the route (the Where tab shows the route page and the route map takes the map's place) or go back to the start.
func set_route_editing(on: bool) -> void:
	route_editing = on
	pages.airport.visible = not on
	pages.route.visible = on
	route_row.refresh(Session.setup, on)
	if on and panel.cur != "where":
		panel.show_tab("where")
	_layout()


func set_map_only(on: bool) -> void:
	map_only = on and _narrow()
	_layout()


func _narrow() -> bool:
	return size.x < NARROW_SCREEN


## Repaint the pill, the Fly bar, the tab marks and the map from Session.setup (a page or the map changed it).
func refresh_chrome() -> void:
	var s: Dictionary = Session.setup
	var list := SetupChecks.checks(s)
	var lacks := RegionMark.lacks(str(s.get("airport", "")))
	pill.refresh(list if lacks == "" else list + [{"level": "warn", "step": "airport", "text": RegionMark.tip(lacks)}])
	# the panel is narrow: once it is coming in, the name and the percentage are on the Fly bar only
	panel.fly_text = "Fly  ▶" if lacks == "" else "↓  " + (RegionMark.button_text(lacks) if Scenery.status(lacks) == "missing" else "On its way")
	fly_bar.refresh(s, list)
	panel.set_level("where", worst_level([SetupChecks.step_level(list, "airport"), FlowValues.level("route", s, list)]))
	panel.set_level("aircraft", SetupChecks.step_level(list, "aircraft"))
	panel.set_level("conditions", SetupChecks.step_level(list, "weather"))
	panel.set_level("extras", extras_level(s, list))
	sheet.refresh(s)
	route_row.refresh(s, route_editing)
	var planned := RouteEdit.planned(RouteEdit.route_of(s))
	map.route_legs = RouteEdit.legs(s, RouteEdit.db(), RouteEdit.cruise_kt(str(s.get("aircraft", "")))) if planned else []
	ScenePreload.begin(str(s.get("aircraft", "")))  # the flight scene and this aircraft's models load meanwhile
	var st: Dictionary = pages.airport.map_state()
	if st.selected != map.selected:
		map.show_airport(st.selected, true)  # a new departure (from the search box or the map): frame it
	map.stands = st.stands
	map.sel = st.sel
	map.start = st.start
	map.queue_redraw()
	_sig = s.hash()


## The Extras tab's mark: the worst of the optional things that are on (failures, recording), "none" when none is.
static func extras_level(s: Dictionary, list: Array) -> String:
	return worst_level(["failures", "recording"].map(func(k): return FlowValues.level(k, s, list)))


## The worst of some levels: bad > warn > ok > none.
static func worst_level(levels: Array) -> String:
	var lv := "none"
	for l in levels:
		if l == "bad" or (l == "warn" and lv != "bad") or (l == "ok" and lv == "none"):
			lv = l
	return lv


func _process(_dt: float) -> void:
	if is_visible_in_tree() and Session.setup.hash() != _sig:
		refresh_chrome()


## Map behind (the route map instead while the route is edited); panel right; pill and Main menu top left; Fly bar bottom left.
## On a narrow screen the panel takes the width above the Fly bar and the map shows only on request (map_only).
func _layout() -> void:
	if size.x < 10.0:
		return
	var m := MARGIN
	map.position = Vector2.ZERO
	map.size = size
	sheet.position = Vector2.ZERO
	sheet.size = size
	var bar_h: float = fly_bar.HEIGHT
	back_btn.position = Vector2(m, m)  # above the pill, so the pill's list of reasons opens downward over nothing
	pill.position = Vector2(m, m + back_btn.get_combined_minimum_size().y + 8.0)
	map.scale_bar_pos = Vector2(m + 4.0, size.y - bar_h - m - 16.0)  # just above the Fly bar
	var routing: bool = route_editing and panel.cur == "where"
	route_map.visible = routing
	map.visible = not routing
	route_map.position = Vector2.ZERO
	route_map.size = size
	if _narrow():
		var top := m
		panel.position = Vector2(m, top)
		panel.size = Vector2(size.x - 2.0 * m, size.y - top - bar_h - 2.0 * m)
		panel.visible = not map_only
		panel.map_btn.visible = true
		pill.visible = map_only
		back_btn.visible = map_only
		fly_bar.position = Vector2(m, size.y - bar_h - m)
		fly_bar.size = Vector2(size.x - 2.0 * m, bar_h)
		return
	panel.visible = true
	panel.map_btn.visible = false
	pill.visible = not routing  # while the route is edited the map needs its top left (the departure is often there);
	back_btn.visible = not routing  # the panel has Back to start, and the Fly bar still turns amber on a problem
	var w := PANEL_W if panel.cur in NARROW_TABS else minf(WIDE_W, size.x - 2.0 * m - 260.0)
	panel.position = Vector2(size.x - w - m, m)
	panel.size = Vector2(w, size.y - 2.0 * m)
	var bar_w := maxf(panel.position.x - 2.0 * m, 360.0)
	fly_bar.position = Vector2(m, size.y - bar_h - m)
	fly_bar.size = Vector2(bar_w, bar_h)
	# the route map's own Fit button stays clear of the panel, and its scale bar (bottom left) clear of the Fly bar
	route_map.size = Vector2(panel.position.x - m * 0.5, fly_bar.position.y - m * 0.5)


func go_back() -> void:
	if sheet.is_open():
		sheet.close()
	elif map_only:
		set_map_only(false)
	elif route_editing:
		set_route_editing(false)
	else:
		back_pressed.emit()


func _unhandled_key_input(e: InputEvent) -> void:
	if not is_visible_in_tree() or not e.pressed or e.echo or sheet.is_open():
		return
	var typing := get_viewport().gui_get_focus_owner() is LineEdit
	var k: Key = e.keycode
	if k >= KEY_1 and k <= KEY_4 and not typing and not e.ctrl_pressed:
		show_tab(str(panel.TABS[k - KEY_1][0]))
	elif k == KEY_ENTER and e.ctrl_pressed:
		fly_requested.emit()
	elif (k == KEY_TAB and e.ctrl_pressed) or k == KEY_PAGEDOWN or k == KEY_PAGEUP:
		panel.next_tab(-1 if (k == KEY_PAGEUP or e.shift_pressed) else 1)
		_layout()
	else:
		return
	get_viewport().set_input_as_handled()
