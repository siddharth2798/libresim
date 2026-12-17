class_name SetupMap
extends Control
## The region map the Free-flight setup starts on (UI plan C, 4.2). North up; satellite imagery dimmed under the airports
## (MapTiles, with a display and the terrain data); every airport with a runway as a ring with its code; the selected
## departure ringed in the accent colour. Click an airport to pick it; zoomed in close (SetupMapAirport.CLOSE_NM) the
## selected airport's runways and stands are drawn and picked here too. It holds no setup: the owner sets `selected`,
## `stands`, `sel` and `start` and turns the signals into Session.setup changes.
##   click an airport     airport_picked(icao)          click a runway end / ident   runway_picked(ident)
##   click a stand        stand_picked(stand)           wheel, + / -, triggers: zoom    drag, arrows, right stick: pan
##   Home: frame the selected airport and its neighbours    Enter: pick what is under the centre cross

signal airport_picked(icao: String)
signal runway_picked(ident: String)
signal stand_picked(stand: Dictionary)

const FIT_NM := 80.0  # the view around the selected airport: it and its neighbours
const ZOOM_STEP := 1.25
const PAN_STEP := 60.0
const PICK_PX := 26.0
const DRAG_PX := 6.0  # a press that moves further is a pan, not a click
const STICK_DEAD := 0.2
const STICK_PAN := 700.0  # px per second at full deflection
const IMAGERY_TINT := Color(0.42, 0.45, 0.5)

var view := MapView.new()
var db: NavDatabase  # airport positions (RouteEdit.db())
var airports: Array = []  # AirportData.load_all(): the airports that can be picked (have a runway, no heliports)
var selected := ""  # ICAO of the departure
var stands: Array = []  # the selected airport's stands on offer for the aircraft
var sel := {}  # {runway: ident, stand: name} drawn as chosen at close zoom
var start := {}  # {pos, heading, from}: the start arrow (SetupMapAirport.draw_start), {} = none
var route_legs: Array = []  # RouteEdit.legs of the planned route, drawn as a magenta line ([] = none)
var scale_bar_pos := Vector2.INF  # where the scale bar starts (px); INF = bottom left (an owner with a bar there moves it)
var pins := {}  # icao -> count: lessons or challenges flown from that airport, drawn as numbered pins (lesson_map_page.gd)

var _tiles: MapTiles
var _by_icao := {}  # icao -> airport entry of `airports`
var _press := Vector2.INF  # where the left button went down; INF when up
var _dragging := false
var _stick := Vector2.ZERO  # right stick
var _zoom_axis := 0.0  # right trigger minus left trigger


func _init() -> void:
	clip_contents = true
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	custom_minimum_size = Vector2(320, 240)
	resized.connect(func(): view.size = size)
	for s in [Scenery.changed, Scenery.progressed]:  # the download symbol, and new land when a region comes in
		s.connect(_on_scenery)


func _on_scenery() -> void:
	if is_visible_in_tree():
		set_process(true)
		queue_redraw()


## Data to show: the nav database for positions and the airports that can be picked.
func set_data(nav: NavDatabase, apts: Array) -> void:
	db = nav
	airports = apts
	_by_icao.clear()
	for a in apts:
		_by_icao[str(a.icao)] = a
	queue_redraw()


func _exit_tree() -> void:
	if _tiles != null:
		_tiles = null
		MapTiles.release()  # shared with the route map (MapTiles.acquire)


## World position of an airport, null when the nav data does not have it.
func airport_pos(icao: String) -> Variant:
	return db.position_of(icao) if db != null else null


## Select an airport (no signal) and, with `frame`, centre the view on it at FIT_NM across.
func show_airport(icao: String, frame := true) -> void:
	selected = icao
	if frame:
		frame_selected()
	queue_redraw()


func frame_selected() -> void:
	view.size = size
	var p = airport_pos(selected)
	if p != null:
		view.centre = p
	view.set_across_nm(FIT_NM)
	queue_redraw()


## Centre the view on a world point at `across_nm` across (a lesson's start and the runway it flies to).
func frame_at(centre: Vector2, across_nm: float) -> void:
	view.size = size
	view.centre = centre
	view.set_across_nm(across_nm)
	queue_redraw()


## Load ahead the imagery a later frame_at(centre, across_nm) will draw (Training and Challenges: every item's start
## while the list is read, so choosing one shows sharp imagery at once). Nothing without imagery (headless).
func prefetch(centre: Vector2, across_nm: float) -> int:
	var t := _imagery()
	if t == null:
		return 0
	var v := MapView.new()
	v.size = size
	v.centre = centre
	v.set_across_nm(across_nm)
	return t.prefetch(v.world_bounds(), MapView.level_for(v.physical_m_per_px(UiScale.factor), t.cache.levels.size()))


## Zoom in on the selected airport far enough to see and pick its runways and stands.
func frame_close() -> void:
	frame_selected()
	view.set_across_nm(SetupMapAirport.CLOSE_NM * 0.8)
	queue_redraw()


## The pickable airport nearest `px` within PICK_PX, "" if none.
func airport_at(px: Vector2) -> String:
	if db == null:
		return ""
	var best := ""
	var bd := PICK_PX
	for a in db.airports:
		var id := MapFeatures.airport_ident(a)
		if not _by_icao.has(id):
			continue
		var d := view.to_px(Vector2(a.x, a.y)).distance_to(px)
		if d < bd:
			bd = d
			best = id
	return best


## What a click at `px` picks: at close zoom the selected airport's stand or runway first, then any airport.
## {} or {kind: "stand", stand} | {kind: "runway", ident} | {kind: "airport", icao}.
func pick_at(px: Vector2) -> Dictionary:
	var h := SetupMapAirport.pick(view, _by_icao.get(selected, {}), stands, px)
	if not h.is_empty():
		return h
	var id := airport_at(px)
	return {} if id == "" else {"kind": "airport", "icao": id}


## Act on a pick: emit the matching signal. Returns what was picked.
func pick(px: Vector2) -> Dictionary:
	var h := pick_at(px)
	match str(h.get("kind", "")):
		"stand": stand_picked.emit(h.stand)
		"runway": runway_picked.emit(h.ident)
		"airport": airport_picked.emit(h.icao)
	return h


func zoom_at(px: Vector2, factor: float) -> void:
	view.size = size
	view.zoom_at(px, factor)
	set_process(true)


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		var mb := e as InputEventMouseButton
		if mb.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and mb.pressed:
			var k := pow(ZOOM_STEP, mb.factor if mb.factor > 0.0 else 1.0)
			zoom_at(mb.position, 1.0 / k if mb.button_index == MOUSE_BUTTON_WHEEL_UP else k)
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				grab_focus()
				_press = mb.position
				_dragging = false
			else:
				if not _dragging and _press != Vector2.INF:
					pick(mb.position)
				_press = Vector2.INF
				_dragging = false
		accept_event()
	elif e is InputEventMouseMotion:
		var mm := e as InputEventMouseMotion
		if _press != Vector2.INF and (_dragging or mm.position.distance_to(_press) > DRAG_PX):
			_dragging = true
			view.pan_px(mm.relative)
			queue_redraw()
			accept_event()
	elif e is InputEventKey and e.pressed:
		_key(e as InputEventKey)
	elif e is InputEventJoypadMotion:
		_axis(e as InputEventJoypadMotion)


func _key(k: InputEventKey) -> void:
	var c := size * 0.5
	match k.keycode:
		KEY_EQUAL, KEY_PLUS, KEY_KP_ADD: zoom_at(c, 1.0 / ZOOM_STEP)
		KEY_MINUS, KEY_KP_SUBTRACT: zoom_at(c, ZOOM_STEP)
		KEY_LEFT: view.pan_px(Vector2(PAN_STEP, 0))
		KEY_RIGHT: view.pan_px(Vector2(-PAN_STEP, 0))
		KEY_UP: view.pan_px(Vector2(0, PAN_STEP))
		KEY_DOWN: view.pan_px(Vector2(0, -PAN_STEP))
		KEY_HOME: frame_selected()
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE: pick(c)
		_: return
	queue_redraw()
	accept_event()


## Gamepad: the right stick pans, the triggers zoom (right in, left out). Applied each frame in _process.
func _axis(m: InputEventJoypadMotion) -> void:
	match m.axis:
		JOY_AXIS_RIGHT_X: _stick.x = m.axis_value
		JOY_AXIS_RIGHT_Y: _stick.y = m.axis_value
		JOY_AXIS_TRIGGER_RIGHT: _zoom_axis = m.axis_value
		JOY_AXIS_TRIGGER_LEFT: _zoom_axis = -m.axis_value
		_: return
	set_process(true)
	accept_event()


func _process(dt: float) -> void:
	var moving := view.step(dt)
	if _stick.length() > STICK_DEAD:
		view.pan_px(-_stick * STICK_PAN * dt)
		moving = true
	if absf(_zoom_axis) > STICK_DEAD:
		zoom_at(size * 0.5, pow(ZOOM_STEP, -_zoom_axis * dt * 4.0))
		moving = true
	var loading := _tiles != null and _tiles.process()
	if moving or loading:
		queue_redraw()
	elif not is_visible_in_tree():
		set_process(false)


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and is_visible_in_tree():
		set_process(true)


## Hover: the airport's code, name and longest runway.
func _get_tooltip(at: Vector2) -> String:
	var id := airport_at(at)
	if id == "":
		return ""
	var a: Dictionary = _by_icao[id]
	var rw: Array = a.get("runways", [])
	var longest := " · longest runway %s m" % AirportData.thousands(int(rw[0].length)) if not rw.is_empty() else ""
	return "%s · %s%s" % [id, a.get("name", ""), longest]


## Imagery only with a display (headless runs draw nothing) and the terrain data.
func _imagery() -> MapTiles:
	if _tiles == null and DisplayServer.get_name() != "headless" and FileAccess.file_exists(Paths.data("terrain/meta.json")):
		_tiles = MapTiles.acquire()
		set_process(true)
	return _tiles


func _draw() -> void:
	view.size = size
	SetupMapDraw.draw(self, view, _imagery(), db, _by_icao, selected, stands, sel, start,
		scale_bar_pos if scale_bar_pos != Vector2.INF else Vector2(18.0, size.y - 22.0), route_legs)
	SetupMapDraw.draw_mark(self, view, db, selected, not pins.is_empty())
	if not pins.is_empty():
		SetupMapDraw.draw_pins(self, view, db, pins, selected)
