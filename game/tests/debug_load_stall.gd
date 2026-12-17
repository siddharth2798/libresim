extends Node
## Debug: how long a flight takes to load and where the picture stands still (needs a display; run with --audio-driver
## Dummy). Loads the flight scene the way Fly does (BusyOverlay.load_scene) and prints every gap between two frames over
## FREESIM_GAP ms (default 150), with what the loading screen said and the pipelines compiled so far, then the total. For
## a cold shader cache run it with a HOME of its own and, on macOS, a copy of Godot.app with another bundle identifier
## (Metal keeps its cache by identifier).
##   FREESIM_NO_WARM=1 (the old load)
##   FREESIM_MENU_MS=60000 (compile the shaders this long first, as the menu does)
##   FREESIM_AIRCRAFT=c208  FREESIM_AIRPORT=VAPO  FREESIM_START=runway  FREESIM_SHOTS=<dir> (a picture a second)
##   godot --audio-driver Dummy --rendering-method mobile --path game res://tests/debug_load_stall.tscn -- --quality=medium

const MAX_S := 600.0

var _t0 := 0
var _last := 0
var _gap := 150
var _gaps: Array = []
var _out := ""
var _shot_at := 0
var _done := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Session.interactive_override = 0  # nothing is saved
	if _env("FREESIM_NO_WARM", "") != "":
		ShaderWarm.enabled = false  # as before 2026-12-17, to compare
	_gap = int(_env("FREESIM_GAP", "150"))
	_out = _env("FREESIM_SHOTS", "")
	var ac := _env("FREESIM_AIRCRAFT", "c172")
	Session.setup = Session.DEFAULT.duplicate(true)
	Session.setup.aircraft = ac
	Session.apply_payload_defaults(AircraftDef.load_def(ac))
	Session.setup.airport = _env("FREESIM_AIRPORT", "VAPO")
	Session.setup.start = _env("FREESIM_START", "runway")
	_go.call_deferred()


func _env(key: String, fallback: String) -> String:
	var v := OS.get_environment(key)
	return v if v != "" else fallback


func _go() -> void:
	var host := Node.new()  # stands in for the start screen: the scene change frees it, not this probe
	get_tree().root.add_child(host)
	get_tree().current_scene = host
	await get_tree().create_timer(1.0).timeout
	var menu_ms := int(_env("FREESIM_MENU_MS", "-1"))
	if menu_ms >= 0:  # time spent in the menu, where the shaders compile
		await _menu(menu_ms)
	_t0 = Time.get_ticks_msec()
	_last = _t0
	BusyOverlay.load_scene(get_tree(), ScenePreload.FLIGHT, "Loading scenery…")


func _menu(ms: int) -> void:
	var t := Time.get_ticks_msec()
	var last := t
	var worst := 0
	var ready_at := -1
	ShaderWarm.start()
	while Time.get_ticks_msec() - t < ms:
		await get_tree().process_frame
		worst = maxi(worst, Time.get_ticks_msec() - last)
		last = Time.get_ticks_msec()
		if ready_at < 0 and not ShaderWarm.busy():
			ready_at = last - t
	if ms > 0 and _env("FREESIM_QUIT", "") != "":
		print("WARMED %d of %d, quitting now" % [ShaderWarm.done, ShaderWarm.total])
		get_tree().quit()  # as the window's close button does
		return
	print("WARMED %d of %d shaders, all after %d ms, longest menu frame %d ms" % [ShaderWarm.done, ShaderWarm.total, ready_at, worst])


func _process(_dt: float) -> void:
	if _t0 == 0 or _done:
		return
	var now := Time.get_ticks_msec()
	var veil := BusyOverlay.root_veil(get_tree())
	if now - _last >= _gap:
		_gaps.append(now - _last)
		print("STALL %6d ms  at %6d ms  %s  pipelines canvas %d mesh %d surface %d draw %d spec %d" % [now - _last, _last - _t0, _said(veil),
			Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_CANVAS), Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_MESH),
			Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SURFACE), Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW),
			Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SPECIALIZATION)])
	_last = now
	if _out != "" and now - _shot_at >= 1000:
		_shot_at = now
		get_viewport().get_texture().get_image().save_png(_out.path_join("load_%05d.png" % (now - _t0)))
	var cs := get_tree().current_scene
	if (cs != null and cs.scene_file_path == ScenePreload.FLIGHT and veil == null) or now - _t0 > MAX_S * 1000.0:
		_done = true
		print("LOADED in %d ms, %d stalls, longest %d ms, together %d ms  (%s)" % [now - _t0, _gaps.size(),
			_gaps.max() if not _gaps.is_empty() else 0, _gaps.reduce(func(a, b): return a + b, 0), Graphics.renderer()])
		GameQuit.quit(get_tree())


func _said(veil: BusyOverlay) -> String:
	if veil == null:
		return "no veil"
	return veil.briefing.status.text if veil.briefing != null else veil._label.text
