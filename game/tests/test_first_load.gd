extends RefCounted
## The first flight of a new install (2026-12-17: a minute and more of frozen film, no word why, a download going on
## behind it, on the wrong renderer). Shaders are compiled before the flight (core/shader_warm.gd), the loading card says
## what takes long, downloads wait from the press of Fly, and a copy with no saved renderer starts again on the right one.

const CFG := "user://test_shader_warm.cfg"


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func test_every_flight_shader_is_compiled_early() -> String:
	var mobile := ShaderWarm.paths("mobile")
	for want in ["res://world/terrain.gdshader", "res://world/postfx/screen_post.gdshader", "res://aircraft/common/cockpit_lit.gdshader"]:
		if not want in mobile:
			return "%s is not compiled before the flight" % want
	for p in mobile:
		if load(p) as Shader == null:
			return "not a shader: " + p
	var body := FileAccess.get_file_as_string("res://core/shader_warm.gd").get_slice("static func _run(", 1).get_slice("\nstatic func", 0)
	if body.contains("load("):
		return "the thread must not load: it can wait for the main thread, and quitting then hangs"
	if mobile.any(func(p): return p.contains("vfog_")):
		return "volumetric fog does not exist on Mobile"
	return "" if ShaderWarm.paths("forward_plus").any(func(p): return p.contains("vfog_")) else "Forward+ needs the fog shaders too"


func test_nothing_is_compiled_without_a_rendering_device() -> String:
	ShaderWarm.start()  # a headless run and the Compatibility renderer have none
	ShaderWarm.settle()
	var idle := not ShaderWarm.busy() and not ShaderWarm.first_time() and ShaderWarm.progress() == 1.0
	return "" if idle else "no rendering device: nothing to wait for"


func test_the_first_time_is_remembered_per_renderer_and_version() -> String:
	DirAccess.remove_absolute(CFG)
	ShaderWarm.cfg_path = CFG
	ShaderWarm.enabled = true
	Session.interactive_override = 0
	ShaderWarm.mark_warm()  # a probe must not tell the player's next start that all is ready
	var probe := ShaderWarm.first_time()
	Session.interactive_override = 1
	var before := ShaderWarm.first_time()
	ShaderWarm.mark_warm()
	var after := ShaderWarm.first_time()
	var cf := ConfigFile.new()
	cf.set_value("warm", "keys", ["0.0.1|other"])
	cf.save(CFG)
	var other := ShaderWarm.first_time()
	ShaderWarm.enabled = false
	ShaderWarm.cfg_path = ShaderWarm.CFG
	Session.interactive_override = -1
	DirAccess.remove_absolute(CFG)
	if not probe or not before:
		return "nothing kept yet: the first time (probe %s, player %s)" % [probe, before]
	if after:
		return "after a flight has loaded it is no longer the first time"
	return "" if other else "another version or renderer is a first time again"


func test_the_small_view_asks_for_the_motion_variants_and_nothing_else() -> String:
	for c in [["high", "forward_plus", true], ["max", "forward_plus", true], ["low", "mobile", false], ["high", "gl_compatibility", false]]:
		if ShaderView.wanted(c[0], c[1]) != c[2]:
			return "%s on %s: motion variants wanted %s" % c
	var v := ShaderView.make()
	var cam := v.get_child(0) as Camera3D
	var asks := cam.compositor.compositor_effects.any(func(e): return e.enabled and e.needs_motion_vectors)
	var bare := v.own_world_3d and v.get_child_count() == 1 and v.size.x <= 64
	v.free()
	return "" if asks and bare else "an empty view that asks for motion vectors (asks %s, bare %s)" % [asks, bare]


## Quitting while shaders compile: the engine's shutdown waits for the driver (25 s on High) or hangs on the thread.
func test_quitting_does_not_wait_for_the_shaders() -> String:
	var t := Thread.new()
	t.start(OS.delay_msec.bind(50))
	ShaderWarm._thread = t
	var compiling := ShaderWarm.busy()
	OS.delay_msec(100)
	var after := ShaderWarm.busy()  # joins the finished thread
	if not compiling or after or ShaderWarm._thread != null:
		return "busy while the thread runs (%s), not after it (%s)" % [compiling, after]
	if not GameQuit.ends_itself(true, true) or not GameQuit.ends_itself(false, false):
		return "shaders compiling, or jobs that do not end: the game ends its own process"
	return "" if not GameQuit.ends_itself(false, true) else "else the engine shuts down the usual way"


func test_the_first_flight_is_drawn_once_the_pipelines_are_built() -> String:
	var tree := _tree()
	PipelineHold.begin(tree)  # no rendering device, or a later flight: nothing is held
	if PipelineHold.of(tree) != null or tree.root.disable_3d or PipelineHold.waits(tree):
		return "only a first flight is held"
	DirAccess.remove_absolute(CFG)
	ShaderWarm.cfg_path = CFG
	ShaderWarm.enabled = true
	PipelineHold.begin(tree)
	ShaderWarm.enabled = false
	ShaderWarm.cfg_path = ShaderWarm.CFG
	var h := PipelineHold.of(tree)
	if h == null or not tree.root.disable_3d:
		tree.root.disable_3d = false
		return "a first flight is held with the 3D view off"
	for i in 30:
		h._process(0.1)
	var early := not tree.root.disable_3d  # the ground is not in yet
	var waited := PipelineHold.waits(tree)
	h._process(0.1)
	var drawn := not tree.root.disable_3d
	var covered := PipelineHold.waits(tree)
	for i in PipelineHold.SHOWN_FRAMES:
		h._process(0.1)
	var over := not PipelineHold.waits(tree)
	h.free()
	var back := not tree.root.disable_3d
	tree.root.disable_3d = false
	if early or not waited:
		return "held until the ground and the airport are in"
	if not drawn or not covered:
		return "the first frames are drawn under the film (drawn %s, covered %s)" % [drawn, covered]
	return "" if over and back else "then the flight goes on, with its 3D view"


func test_the_card_says_what_takes_long() -> String:
	var b := LoaderBriefing.new()
	b.set_preparing(0.5)
	var quiet := b.status.text
	b.tell(true, false)
	b.set_preparing(0.426)
	var status := b.status.text
	var note := b.tip_label.text
	var tag := b.tip_tag.text
	var bar := b.bar.value
	b.tell(false, true)
	var paused := b.tip_label.text
	b.free()
	if quiet != "Loading flight and aircraft…":
		return "an ordinary load keeps its line: '%s'" % quiet
	if status != "Preparing graphics for the first flight  42 %" or absf(bar - 0.426) > 0.006:
		return "a first flight: '%s', bar %.3f" % [status, bar]
	if tag != "NOTE" or not note.contains("a few minutes"):
		return "the note says how long: %s '%s'" % [tag, note]
	return "" if paused == LoaderBriefing.PAUSED_NOTE else "a paused download is mentioned: '%s'" % paused


func test_the_notes_fit_a_720_high_window() -> String:
	var v := BusyOverlay.new()
	_tree().root.add_child(v)
	v.size = Vector2(1280, 720)
	v._brief(true)
	v.briefing.set_preparing(1.0)
	v.briefing.set_progress(true, 1.0, 0.4)  # the longest status line
	v.briefing.tell(true, true)
	v.briefing.place(Vector2(1280, 720))
	var top := v.briefing.position.y
	v.free()
	return "" if top >= 100.0 else "the card reaches the top bar (top at %.0f)" % top


func test_downloads_wait_from_the_press_of_fly() -> String:
	var tree := _tree()
	if SceneGate.flying(tree) or Scenery.in_flight() or Updates.in_flight():
		return "in the menu downloads run"
	var gate := Node.new()
	gate.name = SceneGate.NAME
	gate.set_meta("path", ScenePreload.FLIGHT)
	tree.root.add_child(gate)
	var held := SceneGate.flying(tree) and Scenery.in_flight() and Updates.in_flight()
	gate.set_meta("path", "res://ui/menu/start_screen.tscn")
	var menu := Scenery.in_flight()
	gate.free()
	if not held:
		return "a flight is loading: the downloads must wait"
	return "" if not menu else "loading the menu is not a flight"


func test_the_relaunch_for_the_renderer_happens_once_and_opens_the_menu() -> String:
	var none := PackedStringArray()
	if not RendererRestart.may_match(none, none):
		return "a new install on the wrong renderer starts again"
	if RendererRestart.may_match(none, PackedStringArray([RendererRestart.MATCHED_ARG])):
		return "never a second time in a row"
	if RendererRestart.may_match(PackedStringArray(["--rendering-method", "forward_plus"]), none):
		return "a renderer asked for on the command line stands"
	var skip := Session.skip_menu
	var setup: Dictionary = Session.setup.duplicate(true)
	Session._parse_args(PackedStringArray([RendererRestart.MATCHED_ARG]))
	var flew := Session.skip_menu != skip or Session.setup != setup
	Session.skip_menu = skip
	Session.setup = setup
	return "" if not flew else "the relaunch must open the menu with the pilot's setup, not a command-line flight"
