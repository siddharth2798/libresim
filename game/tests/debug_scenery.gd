extends Node
## Debug: screenshots of everything about scenery regions: the first start, the airport list, field and Fly button with the
## download symbol, the cards before a flight, the challenges and Options > Scenery. Needs a display; nothing goes online
## and nothing is installed (a pretend store, tests/scenery_fixture.gd; states set by hand).
##   FREESIM_SIZE=1280x720  FREESIM_SHOTS=<dir>   godot --audio-driver Dummy --path game res://tests/debug_scenery.tscn

var _out := ""
var _fx: SceneryFixture


func _ready() -> void:
	var size := OS.get_environment("FREESIM_SIZE")
	if size.contains("x"):
		get_window().size = Vector2i(int(size.get_slice("x", 0)), int(size.get_slice("x", 1)))
	_out = OS.get_environment("FREESIM_SHOTS")
	if _out == "":
		print("set FREESIM_SHOTS")
		get_tree().quit(1)
		return
	Session.interactive_override = 0
	get_viewport().gui_embed_subwindows = true  # the airport list is a popup: draw it inside the captured window
	Session.skip_menu = false
	Session.save_path = "user://_debug_scenery_last_flight.json"
	_fx = SceneryFixture.new("user://_debug_scenery")
	await get_tree().process_frame
	await _first_start()
	await _menus()
	_fx.end()
	get_tree().quit()


func _first_start() -> void:
	var s: Control = load("res://ui/menu/scenery_screen.tscn").instantiate()
	s.dry_run = true
	s.loader = SceneryFixture.Loader.new()
	add_child(s.loader)
	add_child(s)
	s.card.rows.kerala.set_mark("on")
	s.card.rows.kerala.toggled.emit(true)
	await _shot("1_pick")
	s.loader.done = 214_000_000
	s.loader.get_regions(["mumbai_pune", "kerala"])
	await _shot("2_connecting")
	s.loader.speed = 12.4e6
	s.loader._tell()
	await _shot("2_downloading")
	_fx.put("mumbai_pune")
	s.loader._next()
	await _shot("3_ready")
	_fx.wipe_store()
	s.loader.queue = ["mumbai_pune", "kerala"]
	for st in [["failed", "No connection."], ["full", ""], ["wrong", ""]]:
		s.loader._set_state(st[0], st[1])
		await _shot("4_" + st[0])
	s.loader.queue = []
	s.loader.state = "idle"
	s.card.to_file(true)
	await _shot("4_file")
	s.free()


func _menus() -> void:
	_fx.put("mumbai_pune")
	UserOptions.get_v("internet")
	UserOptions._v["internet"] = "on"
	Session.setup = Session.DEFAULT.duplicate(true)
	Session.setup.airport = "VOCI"
	var start: Control = load("res://ui/menu/start_screen.tscn").instantiate()
	start.dry_run = true
	add_child(start)
	start.go("flight")
	await _shot("5_field", 3.0)
	var box: AirportSearch = start.find_children("*", "AirportSearch", true, false)[0]
	box.grab_focus()
	box._open()
	await _shot("5_list")
	box._close()
	box.release_focus()
	Scenery.queue = ["kerala"]
	Scenery.done = 300_000_000
	Scenery.state = "downloading"
	Scenery.changed.emit()
	await _shot("5_loading")
	Scenery.queue = []
	Scenery.state = "idle"
	Scenery.changed.emit()
	start._fly()
	await _shot("6_get")
	Scenery.queue = ["konkan_goa", "kerala"]  # the longest line: another region comes first
	Scenery.done = 300_000_000
	Scenery.speed = 0.2e6
	Scenery.state = "downloading"
	Scenery.changed.emit()
	await _shot("6_getting_first")
	Scenery.queue = ["kerala"]
	Scenery.speed = 12.4e6
	Scenery.changed.emit()
	await _shot("6_getting")
	start.scenery_gate._close_card()
	start.go("options")
	start.screen("options").pages[0].tabs.select("scenery")
	await _shot("6_options")
	start.go("flight")
	Scenery.queue = []
	Scenery.speed = 0.0
	Scenery.state = "idle"
	_fx.put("kerala")
	Scenery.changed.emit()
	Session.setup.route = {"dest": "VABB", "wps": []}
	start._fly()
	await _shot("7_route")
	start.scenery_gate._close_question()
	Session.setup.route = {}
	start.go("challenges")
	var page: Control = start.screen("challenges").page
	for i in page.items().size():
		if page.items()[i].id == "short_konkan":
			page._select(i)
	await _shot("8_challenge", 2.0)
	start.go("options")
	start.screen("options").pages[0].tabs.select("scenery")
	await _shot("9_options")
	start.screen("options").find_children("*", "SceneryTab", true, false)[0]._ask_remove("kerala")
	await _shot("9_remove")


func _shot(name_: String, wait := 0.6) -> void:
	await get_tree().create_timer(wait).timeout
	RenderingServer.force_draw(false)  # frame_post_draw never comes while another window covers this one
	get_viewport().get_texture().get_image().save_png(_out.path_join(name_ + ".png"))
	print("saved ", name_)
