class_name BenchProbe
extends RefCounted
## Frame-time measurement for tools/bench.sh (through tests/debug_showcase.gd --bench=<s>). Everything in ms.
## Vsync is switched off while measuring (DisplayServer, Engine.max_fps = 0); bench.sh also passes --disable-vsync, but on macOS
## 4.7.2 that flag is ignored when another option follows it, so the run-time switch is what counts.
## GPU: the viewport's render-time query (RenderingServer.viewport_get_measured_render_time_gpu). Godot 4.7's Metal driver has no
## timestamp queries, so on macOS / Metal the GPU columns are "n/a"; bench.sh DRIVER=vulkan (MoltenVK) gives real GPU times.
## CPU: main-thread work per frame: from the first physics / process step of a frame to the start of drawing (scripts, physics,
## property tree) plus the renderer's CPU time for viewport and frame setup (viewport_get_measured_render_time_cpu,
## get_frame_setup_time_cpu). Waiting for vsync or the GPU is not counted. (Performance TIME_PROCESS is not usable: it is the
## worst frame of the last second, waits included.)

## Per-frame timestamps, written by the signal handlers below (main thread).
class _Clock:
	var frame_start := -1  # usec, first physics / process step of the frame being built
	var game_us: Array[float] = []  # per frame: frame_start .. frame_pre_draw

	func on_step() -> void:
		if frame_start < 0:
			frame_start = Time.get_ticks_usec()

	func on_pre_draw() -> void:
		if frame_start >= 0:
			game_us.append(float(Time.get_ticks_usec() - frame_start))
		frame_start = -1


## Samples `secs` seconds of frames after `warm` frames of warm-up; returns
## {frames, fps, ms_avg, ms_p95, ms_p99, gpu_avg, gpu_p95 (-1 = not available), cpu_avg, objects, draws, prims}: the last three are
## the main viewport's visible objects, draw calls and primitives per frame (averages; shadow passes not counted).
static func measure(n: Node, secs: float, warm := 30) -> Dictionary:
	var vp := n.get_viewport()
	var rid := vp.get_viewport_rid()
	var tree := n.get_tree()
	var vsync := DisplayServer.window_get_vsync_mode()
	var cloud_rid := _cloud_march_rid(vp)  # the cloud march renders in its own SubViewport: not in the main viewport's GPU time
	if cloud_rid.is_valid():
		RenderingServer.viewport_set_measure_render_time(cloud_rid, true)
	var cloud_gpu: Array[float] = []
	var max_fps := Engine.max_fps
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	RenderingServer.viewport_set_measure_render_time(rid, true)
	for i in warm:
		await tree.process_frame
	var clock := _Clock.new()
	tree.physics_frame.connect(clock.on_step)
	tree.process_frame.connect(clock.on_step)
	RenderingServer.frame_pre_draw.connect(clock.on_pre_draw)
	var ft: Array[float] = []
	var gpu: Array[float] = []
	var cpu: Array[float] = []
	var passes := {}  # GPU ms of the edge filter / tonemap passes (tests/bench_passes.gd)
	var info := [0.0, 0.0, 0.0]  # objects, draw calls, primitives (summed, averaged below)
	var start := Time.get_ticks_usec()
	var last := start
	while float(Time.get_ticks_usec() - start) < secs * 1e6:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		ft.append(float(now - last) / 1000.0)
		last = now
		gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(rid))
		if cloud_rid.is_valid():
			cloud_gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(cloud_rid))
		BenchPasses.sample(passes)
		var game: float = clock.game_us.back() / 1000.0 if not clock.game_us.is_empty() else 0.0
		cpu.append(game + RenderingServer.viewport_get_measured_render_time_cpu(rid) + RenderingServer.get_frame_setup_time_cpu())
		for k in 3:
			info[k] += RenderingServer.viewport_get_render_info(rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE,
				[RenderingServer.VIEWPORT_RENDER_INFO_OBJECTS_IN_FRAME, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME,
				RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME][k])
	tree.physics_frame.disconnect(clock.on_step)
	tree.process_frame.disconnect(clock.on_step)
	RenderingServer.frame_pre_draw.disconnect(clock.on_pre_draw)
	RenderingServer.viewport_set_measure_render_time(rid, false)
	if cloud_rid.is_valid():
		RenderingServer.viewport_set_measure_render_time(cloud_rid, false)
	DisplayServer.window_set_vsync_mode(vsync)
	Engine.max_fps = max_fps
	ft.remove_at(0)  # the first sample started mid-frame
	var total := 0.0
	for v in ft:
		total += v
	var has_gpu := gpu.any(func(v: float) -> bool: return v > 0.0)
	return {"frames": ft.size(), "fps": ft.size() / maxf(total / 1000.0, 1e-3), "ms_avg": _mean(ft), "ms_p95": _pct(ft, 0.95),
		"ms_p99": _pct(ft, 0.99), "gpu_avg": _mean(gpu) if has_gpu else -1.0, "gpu_p95": _pct(gpu, 0.95) if has_gpu else -1.0,
		"cpu_avg": _mean(cpu), "objects": info[0] / maxf(ft.size() + 1, 1.0), "draws": info[1] / maxf(ft.size() + 1, 1.0),
		"prims": info[2] / maxf(ft.size() + 1, 1.0), "passes": BenchPasses.text(passes),
		"cloud_gpu": _mean(cloud_gpu) if cloud_gpu.any(func(v: float) -> bool: return v > 0.0) else -1.0}


## The cloud march's SubViewport (CloudUpscale, half / quarter resolution) under the camera of viewport vp, if any.
static func _cloud_march_rid(vp: Viewport) -> RID:
	var cam := vp.get_camera_3d()
	if cam == null:
		return RID()
	var layer := cam.get_node_or_null("CloudLayer") as CloudLayer
	if layer == null or layer._up == null or layer._up._march == null:
		return RID()
	return layer._up._march.get_viewport_rid()


## One line for the log, parsed by tools/bench.sh ("n/a" where the GPU time is not available).
## Ends with what the main viewport drew with: 3D scale, edge filter (core/screen_aa.gd), TAA, MSAA.
static func line(scene: String, preset: String, renderer: String, r: Dictionary) -> String:
	var vp := (Engine.get_main_loop() as SceneTree).root
	return "BENCH scene=%s preset=%s renderer=%s driver=%s fps=%.1f ms_avg=%.2f ms_p95=%.2f ms_p99=%.2f gpu_avg=%s gpu_p95=%s cpu_avg=%.2f frames=%d objects=%d draws=%d prims=%d scale=%.2f aa=%s taa=%s msaa=%d passes=%s cloud_gpu=%s" % [
		scene, preset, renderer, RenderingServer.get_current_rendering_driver_name(), r.fps, r.ms_avg, r.ms_p95, r.ms_p99,
		_ms(r.gpu_avg), _ms(r.gpu_p95), r.cpu_avg, r.frames, int(r.get("objects", 0)), int(r.get("draws", 0)), int(r.get("prims", 0)),
		vp.scaling_3d_scale, ScreenAA.MODES.find_key(vp.screen_space_aa), vp.use_taa, vp.msaa_3d, r.get("passes", "n/a"), _ms(r.get("cloud_gpu", -1.0))]


static func _ms(v: float) -> String:
	return "n/a" if v < 0.0 else "%.2f" % v


static func _mean(a: Array[float]) -> float:
	if a.is_empty():
		return 0.0
	var s := 0.0
	for v in a:
		s += v
	return s / a.size()


static func _pct(a: Array[float], p: float) -> float:
	if a.is_empty():
		return 0.0
	var b := a.duplicate()
	b.sort()
	return b[clampi(int(p * (b.size() - 1)), 0, b.size() - 1)]
