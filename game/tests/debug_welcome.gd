extends Node
## Debug: screenshots of the first launch (needs a display): the three scenes of the opening story, the New pilot sheet after it,
## and every step of the start screen's tour, driven by real key presses (Enter, Esc) and checked on the way. A scratch pilot list under user://_debug_welcome/; the player's are never touched.
##   godot --audio-driver Dummy --path game res://tests/debug_welcome.tscn -- --shots=<abs dir> [--size=1280x720] [--scale=1.5] [--flown=new|sim|real] [--tag=x_]

const ROOT := "user://_debug_welcome/"

var _out := "/tmp"
var _tag := ""
var _flown := ""


func _ready() -> void:
	var size := Vector2i(1280, 720)
	var factor := 0.0
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		match kv[0]:
			"shots": _out = kv[1]
			"tag": _tag = kv[1]
			"flown": _flown = kv[1]
			"size": size = Vector2i(int(kv[1].get_slice("x", 0)), int(kv[1].get_slice("x", 1)))
			"scale": factor = float(kv[1])
	DirAccess.make_dir_recursive_absolute(_out)
	get_window().size = size
	Session.skip_menu = false
	Session.interactive_override = 0
	Session.save_path = "user://_debug_welcome_last_flight.json"
	PilotLegacy._remove(ROOT.trim_suffix("/"))
	Pilots.use_store(PilotStore.new(ROOT))
	Pilots.ask_override = 1
	WelcomeFlow.force = 1
	await get_tree().process_frame
	if factor > 0.0:
		if get_window().size_changed.is_connected(UiScale.apply):
			get_window().size_changed.disconnect(UiScale.apply)
		get_window().content_scale_factor = factor
	var s: Control = load("res://ui/menu/start_screen.tscn").instantiate()
	add_child(s)
	s.dry_run = true
	var w: WelcomeFlow = s.pilot_flow.welcome
	for i in OpeningStory.SCENES.size():
		await _shot("story_%d" % (i + 1), 1.5)
		_check(w.story != null and w.story.at == i, "story scene %d" % (i + 1))
		await _press(KEY_ENTER)
	if _flown != "":
		s.pilot_flow.sheet.flown.choose(_flown)
	await _shot("sheet", 1.0)
	_check(w.story == null and s.pilot_flow.sheet != null, "the New pilot sheet")
	s.pilot_flow.sheet.name_edit.text = "Asha"
	await _press(KEY_ENTER)
	for i in WelcomeTour.STEPS.size():
		await _shot("tour_%d" % (i + 1), 2.5 if i == 4 else 1.0)
		_check(w.tour != null and w.tour.at == i, "tour step %d" % (i + 1))
		await _press(KEY_ENTER if i + 1 < WelcomeTour.STEPS.size() else KEY_ESCAPE)
	await _shot("after", 1.0)
	_check(w.tour == null and s.cur == "training", "Esc on the last step leaves the Training screen")
	s.go("home")
	await _shot("home", 1.0)
	s.free()
	Pilots.reset_store()
	PilotLegacy._remove(ROOT.trim_suffix("/"))
	get_tree().quit()


func _check(ok: bool, what: String) -> void:
	print("%s  %s" % ["ok  " if ok else "FAIL", what])


func _press(code: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = down
		Input.parse_input_event(e)
		await get_tree().process_frame
		await get_tree().process_frame


func _shot(name: String, after: float) -> void:
	await get_tree().create_timer(after).timeout
	RenderingServer.force_draw(false)  # also draws while the window is hidden behind others
	get_viewport().get_texture().get_image().save_png("%s/%s%s.png" % [_out, _tag, name])
