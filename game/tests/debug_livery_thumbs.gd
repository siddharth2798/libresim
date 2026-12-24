extends Control
## Tool (windowed): every ready-made livery on the real turntable, saved as the gallery thumbnails (LiveryReady.thumb_path), or
## with --out as large pictures of the left, right and three-quarter views for a look by eye.
##   godot --path game --windowed --resolution 1000x560 --audio-driver Dummy res://tests/debug_livery_thumbs.tscn -- --aircraft=a320
##   ... -- --aircraft=a320 --out=<dir> [--only=monsoon] [--picture=<png>]   --picture covers both sides and the fin instead
## Import the project afterwards, so the new thumbnails are picked up.

const THUMB := Vector2i(384, 176)
const VIEWS := [["three", -0.62, 0.16, 1.45], ["left", 0.0, 0.05, 1.45], ["right", PI, 0.05, 1.45], ["rear", 0.75, 0.25, 1.4]]

var _aid := "c172"
var _out := ""
var _only := ""
var _picture := ""
var _prev: Control


func _ready() -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP, true)
	DisplayServer.window_move_to_foreground()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): _out = a.substr(6)
		elif a.begins_with("--aircraft="): _aid = a.substr(11)
		elif a.begins_with("--only="): _only = a.substr(7)
		elif a.begins_with("--picture="): _picture = a.substr(10)
	_prev = load("res://ui/menu/livery_preview.gd").new()
	_prev.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_prev)
	var def := AircraftDef.load_def(_aid)
	_prev.show_aircraft(def)
	if _picture != "":
		var got := LiveryStore.import_file(_picture)
		var slots := {}
		for s in Livery.of(def).stickers:
			slots[s.key] = {"image": got.image, "fit": LiveryArt.FILL}
		await _shoot("picture", {"stickers": slots})
	else:
		if _only == "":
			await _shoot("factory", {})
		for d in LiveryReady.for_aircraft(_aid):
			if _only == "" or d.key in _only.split(","):
				await _shoot(d.key, {"ready": d.key, "colors": d.colors[_aid]})
	get_tree().quit()


func _shoot(key: String, stored: Dictionary) -> void:
	_prev.set_paint(stored)
	await get_tree().process_frame
	var t0 := Time.get_ticks_msec()
	while _prev._busy:
		await get_tree().process_frame
	print("PAINTED %s %s in %d ms" % [_aid, key, Time.get_ticks_msec() - t0])
	for v in (VIEWS if _out != "" else VIEWS.slice(0, 1)):
		_prev._yaw = v[1]
		_prev._pitch = v[2]
		_prev._zoom = v[3]
		_prev._apply_camera()
		for i in 5:
			await RenderingServer.frame_post_draw
		var img: Image = _prev._view.get_texture().get_image()
		if _out != "":
			img.save_png(_out.path_join("%s_%s_%s.png" % [_aid, key, v[0]]))
			continue
		var h := img.get_width() * THUMB.y / THUMB.x
		img = img.get_region(Rect2i(0, (img.get_height() - h) / 2, img.get_width(), h))
		img.resize(THUMB.x, THUMB.y, Image.INTERPOLATE_LANCZOS)
		img.convert(Image.FORMAT_RGB8)
		img.save_webp(ProjectSettings.globalize_path(LiveryReady.thumb_path(_aid, key)), true, 0.85)
