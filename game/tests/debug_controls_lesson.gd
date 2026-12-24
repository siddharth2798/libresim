extends Node
## Debug: the controls lesson (training/control_lesson.gd) in the real flight scene, in a window: every control practised both
## ways, the nose held half way and done, the joystick and Captain Pack pictures, and the result, one screenshot each. Needs a
## display and data/.
##   godot --audio-driver Dummy --path game res://tests/debug_controls_lesson.tscn -- --lesson=controls --shots=<abs dir>
##     [--only=nose,bank,result] [--size=1280x720] [--scale=1.5] [--tag=low_] [--keys]
## --keys plays with real key events instead (the default pitch keys held short and long, Enter) and prints what happened.
## --scale: the UI scale factor. Renderer and preset come from the usual --rendering-method and --quality options. Prints the
## frame's draw calls and the smallest and largest frame time, for comparing with another lesson's start.

var f: Node
var _out := "/tmp"
var _only := PackedStringArray()
var _tag := ""
var _by_keys := false
var _times: Array[float] = []


func _ready() -> void:
	var size := Vector2i.ZERO
	var factor := 0.0
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		match kv[0]:
			"shots": _out = kv[1]
			"only": _only = kv[1].split(",")
			"tag": _tag = kv[1]
			"keys": _by_keys = true
			"size": size = Vector2i(int(kv[1].get_slice("x", 0)), int(kv[1].get_slice("x", 1)))
			"scale": factor = float(kv[1])
	DirAccess.make_dir_recursive_absolute(_out)
	if size != Vector2i.ZERO:
		get_window().size = size
	f = load("res://world/flight.tscn").instantiate()
	add_child(f)
	if factor > 0.0:
		if get_window().size_changed.is_connected(UiScale.apply):
			get_window().size_changed.disconnect(UiScale.apply)
		get_window().content_scale_factor = factor
	_run.call_deferred()


func _process(dt: float) -> void:
	_times.append(dt * 1000.0)


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s%s.png" % [_out, _tag, name])


func _run() -> void:
	await _wait(9.0)
	var l: ControlLesson = f.get_node("Training").get_node("ControlLesson")
	_times.clear()
	if _by_keys:
		await _play(l)
		get_tree().quit()
		return
	for c in l.checks.controls:
		if not _only.is_empty() and not c.id in _only:
			continue
		l.learn(c.id, true)
		await _wait(0.8)
		for p in c.parts:
			for _i in (3 if c.axis == "flaps" else 1):
				l.hand.hold(int(p.dir))
				await _wait(0.9 if c.axis == "flaps" else 2.4)
			await _shot("%s_%s" % [c.id, "pos" if int(p.dir) > 0 else "neg"])
			l.hand.hold(0)
			l.checks.mark_tried(c.id, int(p.dir))
			await _wait(1.0)
	_times.sort()
	if not _times.is_empty():  # --only=result plays no control first
		print("CONTROLS %s draw calls %d, frame ms median %.1f, 95%% %.1f" % [_tag, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			_times[_times.size() / 2], _times[int(_times.size() * 0.95)]])
	if _only.is_empty() or "result" in _only:
		l.checks.tried.clear()
		l.learn("nose", true)
		l.hand.mouse(1, true)
		await _wait(1.0)
		await _shot("hold_half")
		await _wait(1.3)
		l.hand.mouse(1, false)
		l.hand.mouse(-1, true)
		await _wait(2.3)
		l.hand.mouse(-1, false)
		await _shot("hold_done")
		l.ui.card.open_why(true)
		l.hand.mouse(1, true)
		await _wait(1.0)
		await _shot("why")
		l.hand.mouse(1, false)
		l.ui.card.open_why(false)
		l.ui.list.unfold(true)
		await _wait(0.5)
		await _shot("list")
		l.ui.list.unfold(false)
		l.learn("power", true)
		for c in ["joystick", "captain"]:
			l.choose_device(c)
			await _wait(0.5)
			await _shot("device_" + c)
		l.choose_device(ControlDevice.AUTO)
		l.finish()
		await _wait(0.8)
		await _shot("result_open")
		for c in l.checks.controls:
			for p in c.parts:
				l.checks.mark_tried(c.id, int(p.dir))
		l.finish()
		await _wait(0.8)
		await _shot("result_done")
	get_tree().quit()


func _key(k: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = k
	e.physical_keycode = k
	e.pressed = down
	Input.parse_input_event(e)


func _hold(k: Key, seconds: float) -> void:
	_key(k, true)
	await _wait(seconds)
	_key(k, false)


func _play(l: ControlLesson) -> void:
	await _hold(KEY_DOWN, 1.0)
	await _wait(0.8)
	print("KEYS nose up held 1 s: tried %s" % [l.checks.tried.get("nose", {})])
	await _hold(KEY_DOWN, 2.4)
	await _wait(0.8)
	await _hold(KEY_UP, 2.4)
	await _wait(0.8)
	print("KEYS nose tried %s, filled Next %s" % [l.checks.tried.get("nose", {}), ScenicTheme.is_filled(l.ui.card.next_btn)])
	await _hold(KEY_ENTER, 0.1)
	await _wait(0.5)
	print("KEYS Enter goes on to: %s %s" % [l.mode, l.cur])
	await _hold(KEY_DOWN, 1.2)
	print("KEYS moving the pitch switches to: %s" % l.cur)
	_key(KEY_ESCAPE, true)
	_key(KEY_ESCAPE, false)
	await _wait(0.5)
	print("KEYS Esc pauses: %s, panels hidden %s" % [Props.get_b("ui/pause_open"), not l.ui.visible])
