extends Node
## Debug: screenshots of lessons 2 to 4 in the real flight scene (needs a display): for each step its New idea card (or the dial
## check, with a wrong and a right answer) and the step's coaching with the ring, from outside and from the cockpit.
##   godot --audio-driver Dummy --path game res://tests/debug_first_lessons.tscn -- --lesson=dials --shots=<abs dir>
##     [--steps=0,4,7] [--view=cockpit] [--size=1280x720] [--scale=1.5] [--panel=Off] [--tag=x_]

var _args := {}
var _out := "/tmp"
var _f: Node


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		_args[kv[0]] = kv[1] if kv.size() > 1 else ""
	_out = str(_args.get("shots", _out))
	DirAccess.make_dir_recursive_absolute(_out)
	if _args.has("size"):
		get_window().size = Vector2i(int(_args.size.get_slice("x", 0)), int(_args.size.get_slice("x", 1)))
	if _args.has("scale"):
		if get_window().size_changed.is_connected(UiScale.apply):
			get_window().size_changed.disconnect(UiScale.apply)
		get_window().content_scale_factor = float(_args.scale)
	get_window().unfocusable = true  # what somebody types elsewhere must not fly the aircraft
	_f = load("res://world/flight.tscn").instantiate()
	add_child(_f)
	await get_tree().create_timer(float(_args.get("wait", 12.0))).timeout
	var cam: CameraRig = _f.get_node("Camera")
	if _args.get("view", "") == "cockpit":
		cam.set_mode(CameraRig.Mode.COCKPIT)
	if _args.has("panel"):
		var p := _f.get_node("UI/Panel")
		p.layout = p.LAYOUTS.find(str(_args.panel))
		p._build()
	var ts: TrainingSession = _f.get_node("Training")
	var steps: Array = ts.run.lesson.steps
	for i in steps.size():
		if _args.has("steps") and not str(i) in str(_args.steps).split(","):
			continue
		ts.run.step = i
		ts.run.started = false
		ts._hud.show_step(i)
		ts._enter_step(i)
		await get_tree().create_timer(1.2).timeout
		if ts.guide.card is DialQuiz:
			var q: DialQuiz = ts.guide.card
			await _shot("%d_quiz" % (i + 1))
			q.answer("alt")
			await _shot("%d_quiz_wrong" % (i + 1))
			q.answer(str(q.data.ask[0].a))
			await _shot("%d_quiz_right" % (i + 1))
			break
		if ts.guide.card != null:
			await _shot("%d_idea" % (i + 1))
			ts.guide.card.got_it.emit()
			await get_tree().create_timer(0.6).timeout
		await _shot("%d_step" % (i + 1))
	get_tree().quit()


func _shot(name: String) -> void:
	await get_tree().process_frame
	RenderingServer.force_draw(false)  # also draws while the window is hidden behind others
	get_viewport().get_texture().get_image().save_png("%s/%s%s.png" % [_out, _args.get("tag", ""), name])
