class_name ShaderWarm
extends RefCounted
## Compiles the flight's shaders on a thread of its own while the menu is open, so the first flight does not freeze the
## loading film for them. A graphics driver compiles a shader the first time it is used and keeps the result; with nothing
## kept yet (a new install, a new version, the other renderer, a new driver) the main thread stopped for all of them at
## once. Numbers: docs/PERFORMANCE-RULES.md, rule 4.
##   start()       begin (once a run). The menu starts it; the loading screen (SceneGate) makes sure, and waits for it
##                 with the film playing.
##   settle()      wait (on the thread) for the materials inside the aircraft models too: their load compiles those.
##   busy()        still compiling.      progress()  0..1
##   first_time()  nothing kept yet for this version, renderer and driver: the loading screen says why it takes long.
## Quitting meanwhile: GameQuit ends the process (the engine's own shutdown would wait for the driver, up to 20 s on High).
## One shader at a time, each waited for: handing the code to the driver returns at once, and the compile goes on behind it.
## The wait is a throwaway pipeline on a rendering device of our own (_wait_for_driver), which the driver serves after what
## was asked before it. Only Shader objects are made, never a Material: the main thread updates a new material on its next
## frame and would wait there for its shader, which is the stop this avoids.
## Needs a rendering device (Mobile, Forward+). The Compatibility renderer compiles on the main thread, whoever asks.

const DIRS := ["res://world", "res://world/postfx", "res://aircraft/common"]
const CFG := "user://shader_warm.cfg"
const PROBE := "#version 450
layout(local_size_x = 1) in;
layout(set = 0, binding = 0, std430) restrict buffer B { float v[]; } b;
void main() { b.v[0] = sin(b.v[0] * %.9f); }
"

static var enabled := RenderingServer.get_rendering_device() != null  # false in headless runs and on Compatibility
static var total := 0
static var done := 0
static var cfg_path := CFG  # tests use their own
static var _thread: Thread
static var _started := false
static var _cold := false  # nothing kept yet: wait for each shader
static var _looking := false  # the ShaderView is up
static var _keep: Array[Shader] = []  # a freed shader would be compiled again


static func start() -> void:
	if not enabled or _started:
		return
	_started = true
	_cold = first_time()
	var tree := Engine.get_main_loop() as SceneTree
	for path in paths(RenderingServer.get_current_rendering_method()):
		var s := load(path) as Shader  # here, not on the thread: a load there can wait for the main thread
		if s != null:
			_keep.append(s)
	total = _keep.size()
	if _cold and tree != null and ShaderView.wanted(Graphics.preset, RenderingServer.get_current_rendering_method()):
		_view(tree)
	else:
		_go(_keep)


## First a few frames of a tiny view that asks for the motion variants: every shader after it is compiled in those too.
static func _view(tree: SceneTree) -> void:
	_looking = true
	var v := ShaderView.make()
	tree.root.add_child(v)
	for i in ShaderView.FRAMES:
		await tree.process_frame
	v.queue_free()
	_looking = false
	_go(_keep)


static func settle() -> void:
	if enabled and _cold and not busy():
		_go([])


static func _go(list: Array[Shader]) -> void:
	_thread = Thread.new()
	_thread.start(_run.bind(list, _cold), Thread.PRIORITY_LOW)


## The shader files a flight can use on `renderer`: volumetric fog exists on Forward+ only.
static func paths(renderer: String) -> Array[String]:
	var out: Array[String] = []
	for d in DIRS:
		for f in ResourceLoader.list_directory(d):
			if f.ends_with(".gdshader") and (renderer == "forward_plus" or not f.begins_with("vfog_")):
				out.append("%s/%s" % [d, f])
	return out


static func busy() -> bool:
	if _looking:
		return true
	if _thread == null:
		return false
	if _thread.is_alive():
		return true
	_thread.wait_to_finish()
	_thread = null
	return false


static func progress() -> float:
	return float(done) / total if total > 0 else 1.0


## On the thread. get_rid() hands the code over.
static func _run(list: Array[Shader], wait: bool) -> void:
	var rd := RenderingServer.create_local_rendering_device() if wait else null
	for s in list:
		s.get_rid()
		_wait_for_driver(rd)
		done += 1
	if list.is_empty():
		_wait_for_driver(rd)
	if rd != null:
		rd.free()


## Builds a tiny pipeline the driver has never seen (a new number in it each time) and drops it. No device: no wait.
static func _wait_for_driver(rd: RenderingDevice) -> void:
	if rd == null:
		return
	var src := RDShaderSource.new()
	src.source_compute = PROBE % randf()
	var sh := rd.shader_create_from_spirv(rd.shader_compile_spirv_from_source(src, false))
	if not sh.is_valid():
		return
	var p := rd.compute_pipeline_create(sh)
	if p.is_valid():
		rd.free_rid(p)
	rd.free_rid(sh)


## What the driver's kept shaders depend on.
static func key() -> String:
	return "|".join([str(ProjectSettings.get_setting("application/config/version", "")), Engine.get_version_info().string,
		RenderingServer.get_current_rendering_method(), RenderingServer.get_video_adapter_name(), RenderingServer.get_video_adapter_api_version()])


static func first_time() -> bool:
	return enabled and not (key() in _keys())


static func _keys() -> Array:
	var cf := ConfigFile.new()
	return cf.get_value("warm", "keys", []) if cf.load(cfg_path) == OK else []


## A flight has loaded: its shaders are kept from now on. The last few are remembered (both renderers, an older version).
static func mark_warm() -> void:
	_cold = false
	if not Session.interactive() or not first_time():
		return
	var keys := _keys()
	keys.append(key())
	var cf := ConfigFile.new()
	cf.set_value("warm", "keys", keys.slice(-4))
	cf.save(cfg_path)
