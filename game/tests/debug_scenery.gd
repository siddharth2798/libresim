extends Node
## Debug: screenshots of every step of the first-start scenery card on its screen, and of Options > Internet in a packaged
## game. Needs a display; nothing goes online and nothing is installed (a pretend need.json, states set by hand).
##   FREESIM_SIZE=1280x720  FREESIM_SHOTS=<dir>   godot --audio-driver Dummy --path game res://tests/debug_scenery.tscn

const DIR := "user://_debug_scenery"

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
	Session.interactive_override = 0
	SceneryStore._root = ProjectSettings.globalize_path(DIR)
	var need := {"id": "23656e9eba017a9c", "count": 18000, "bytes": 2_650_000_000, "files": [{"name": "libresim-scenery-23656e9eba017a9c.tar.gz",
		"size": 2_050_000_000, "sha256": "0".sha256_text(), "url": UpdateFeed.REPO + "/releases"}]}
	await get_tree().process_frame
	var s: Control = load("res://ui/menu/scenery_screen.tscn").instantiate()
	s.dry_run = true
	s.install = SceneryInstall.new(need)
	add_child(s)
	await _shot("1_offer")
	s.install.done = 800_000_000
	for st in [["downloading", ""], ["paused", ""], ["unpacking", ""], ["failed", "No connection. The download goes on from here next time."], ["full", ""], ["wrong", ""]]:
		s.install.unpacked = 0.71
		s.install._set_state(st[0], st[1])
		await _shot("2_" + st[0])
	s.install.state = "offer"
	s.card._to_file(true)
	await _shot("3_file")
	s.free()
	DirAccess.make_dir_recursive_absolute(DIR)
	SceneryStore.need_path = DIR + "/need.json"
	var f := FileAccess.open(SceneryStore.need_path, FileAccess.WRITE)
	f.store_string(JSON.stringify(need))
	f.close()
	Session.skip_menu = false
	Updates.note = "Up to date."
	UserOptions.get_v("internet")
	UserOptions._v["internet"] = "on"
	Updates.install = {"kind": "macos", "target": "", "moved": false, "scenery": ""}
	var start: Control = load("res://ui/menu/start_screen.tscn").instantiate()
	add_child(start)
	start.go("options")
	start.screen("options").pages[0].tabs.select("internet")
	await _shot("4_options")
	DirAccess.remove_absolute(SceneryStore.need_path)
	get_tree().quit()


func _shot(name_: String) -> void:
	await get_tree().create_timer(0.5).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_out.path_join(name_ + ".png"))
	print("saved ", name_)
