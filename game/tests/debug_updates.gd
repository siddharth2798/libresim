extends Node
## Debug: screenshots of the internet question, the update pill, every update card and Options > Internet on the real start
## screen. Needs a display; nothing is saved and nothing goes online (a pretend release, options in memory only).
##   FREESIM_SIZE=1280x720  FREESIM_SHOTS=<dir>   godot --audio-driver Dummy --path game res://tests/debug_updates.tscn

const NOTES := ["Softer, more realistic A320 touchdowns", "The C172 propeller windmills after an engine failure", "Ground effect felt at wing height"]

var _s: Control
var _out := ""


func _ready() -> void:
	var size := OS.get_environment("FREESIM_SIZE")
	if size.contains("x"):
		get_window().size = Vector2i(int(size.get_slice("x", 0)), int(size.get_slice("x", 1)))
	_out = OS.get_environment("FREESIM_SHOTS")
	if _out == "":
		print("set FREESIM_SHOTS")
		get_tree().quit(1)
		return
	Session.skip_menu = false
	Session.interactive_override = 0
	Session.save_path = "user://_debug_updates_last_flight.json"
	Session.setup = Session.DEFAULT.duplicate(true)
	Updates.pem = "a key"
	Updates.dir = "user://_debug_updates"
	Updates.install = {"kind": "macos", "target": _out, "moved": false, "scenery": {}}
	UserOptions.get_v("internet")
	UserOptions._v["internet"] = ""
	await get_tree().process_frame
	_s = load("res://ui/menu/start_screen.tscn").instantiate()
	add_child(_s)
	_s.go("home")
	_s.update_ui.ask()
	await _shot("1_question")
	_s.update_ui.offer.queue_free()
	_s.update_ui.offer = null
	UserOptions._v["internet"] = "on"
	_state("available")
	await _shot("2_pill")
	for c in [["available", "macos", "3_news"], ["downloading", "macos", "4_downloading"], ["ready", "macos", "5_ready"], ["failed", "macos", "6_failed"],
			["available", "source", "7_source"], ["available", "flatpak", "8_flatpak"], ["available", "rpm", "8_rpm"]]:
		Updates.install.kind = c[1]
		_state(c[0])
		_s.update_ui.open_card()
		await _shot(c[2])
		_s.update_ui._close_card()
	Updates.install.kind = "appimage"
	_state("available")
	_s.go("options")
	_s.screen("options").pages[0].tabs.select("internet")
	await _shot("9_options")
	get_tree().quit()


func _state(st: String) -> void:
	Updates.release = {"version": "0.2.0", "notes": NOTES, "page": UpdateFeed.REPO + "/releases"}
	Updates.plan = {"files": [], "bytes": 410_000_000, "packs": []}
	Updates.done = 254_000_000 if st == "downloading" else 0
	Updates.speed = 12.4e6
	Updates.error = UpdateDownload.DAMAGED if st == "failed" else ""
	Updates.note = "Version 0.2.0 is out."
	Updates.state = st
	Updates.changed.emit()


func _shot(name_: String) -> void:
	await get_tree().create_timer(0.5).timeout
	RenderingServer.force_draw(false)  # frame_post_draw never comes while another window covers this one
	get_viewport().get_texture().get_image().save_png(_out.path_join(name_ + ".png"))
	print("saved ", name_)
