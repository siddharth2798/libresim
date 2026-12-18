extends Node
## Debug: screenshots of the map-and-tabs Free-flight setup (UI plan C, C3; needs a display). Scratch files only: the
## player's last_flight.json is never read or written. PNGs: flow_<tag>_where.png, flow_<tag>_aircraft.png,
## flow_<tag>_paint.png (the livery sheet), flow_<tag>_conditions.png, flow_<tag>_conditions_more.png (More weather open,
## scrolled to the end), flow_<tag>_extras.png, flow_<tag>_route.png (editing a route to VAPO on the route map),
## flow_<tag>_where_route.png (that route on the setup map) and flow_<tag>_bad.png (an over-weight A320 with the pill's reasons open).
##   FREESIM_SIZE=1920x1080  window size (default 1280x720)
##   FREESIM_SHOTS=<dir>, FREESIM_TAG=<prefix>   where / how the files are named
##   FREESIM_AIRCRAFT=c208   the aircraft chosen on the Aircraft tab (default: the game's default)


func _ready() -> void:
	get_tree().create_timer(90.0).timeout.connect(get_tree().quit)  # a stalled window never runs forever
	var size := OS.get_environment("FREESIM_SIZE")
	if size.contains("x"):
		get_window().size = Vector2i(int(size.get_slice("x", 0)), int(size.get_slice("x", 1)))
	Session.skip_menu = false
	Session.interactive_override = 0
	Session.save_path = "user://_debug_scenic_flow_last_flight.json"
	Session.setup = Session.DEFAULT.duplicate(true)
	Session.setup.merge({"airport": "VABB", "start": "stand", "stand": "", "time_h": 18.0, "wind_dir_deg": 270.0, "wind_kt": 8.0}, true)
	if OS.get_environment("FREESIM_AIRCRAFT") != "":
		Session.setup.aircraft = OS.get_environment("FREESIM_AIRCRAFT")
		Session.apply_payload_defaults(AircraftDef.load_def(Session.setup.aircraft))
	var s: Control = load("res://ui/menu/start_screen.tscn").instantiate()
	add_child(s)
	s.dry_run = true
	await _wait(2.0)  # a moment on Home: the setup map's imagery loads meanwhile (start_screen.map_tiles)
	s.go("flight")
	var f: Control = s.screen("flight")
	await _wait(0.5)
	await _shot("where_quick")  # half a second after opening Free flight: the map should already be drawn
	await _wait(2.5)
	await _shot("where")
	f.show_tab("aircraft")
	await _wait(1.0)
	await _shot("aircraft")
	f.sheet.open()
	await _wait(1.5)
	await _shot("paint")
	f.sheet.close()
	f.show_tab("conditions")
	await _wait(1.0)
	await _shot("conditions")
	var more: bool = f.pages.weather._more_open
	f.pages.weather._show_more(true)
	await _wait(0.5)  # let the opened section grow before scrolling to its end
	f.panel._scrolls["conditions"].scroll_vertical = 100000
	await _wait(0.5)
	await _shot("conditions_more")
	f.pages.weather._show_more(more)
	f.show_tab("extras")
	await _wait(1.0)
	await _shot("extras")
	f.show_tab("where")
	f.set_route_editing(true)
	f.pages.route.set_destination("VAPO")
	await _wait(2.0)
	await _shot("route")
	f.set_route_editing(false)
	f.refresh_chrome()
	await _wait(1.0)
	await _shot("where_route")
	f.pages.route.clear_route()
	f.show_tab("where")
	Session.setup.merge({"aircraft": "a320", "fuel_gal": 19400.0, "cabin_kg": 14000.0, "cargo_kg": 5000.0}, true)
	f.refresh_chrome()
	f.pill.head.pressed.emit()
	await _wait(1.0)
	await _shot("bad")
	if FileAccess.file_exists(Session.save_path):
		DirAccess.remove_absolute(Session.save_path)
	get_tree().quit()


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout


func _shot(kind: String) -> void:
	await RenderingServer.frame_post_draw
	var out := OS.get_environment("FREESIM_SHOTS")
	if out == "":
		out = OS.get_user_data_dir()
	get_viewport().get_texture().get_image().save_png(out.path_join("flow_%s_%s.png" % [OS.get_environment("FREESIM_TAG"), kind]))
