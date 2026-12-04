extends RefCounted
## Interleaved A/B of the cloud march for tests/debug_showcase.gd: `--cloud-ab=<s>` flips CloudLayer.adaptive
## (fixed / adaptive stepping, docs/CLOUD-PLAN.md C2) on the settled scene, ROUNDS times each, s seconds a turn, so
## clock drift and other programs on the GPU hit both alike. GPU time is read from the main viewport AND from the
## cloud march's own SubViewport (CloudUpscale, half / quarter resolution): the main viewport's time alone (BenchProbe)
## does not contain the march. GPU times need a driver with timestamps (DRIVER=vulkan on macOS); Metal reads -1.
## Prints one CLOUDAB line: frame ms, main GPU ms and march GPU ms for each variant.

const ROUNDS := 4


static func _arg(name: String, default: float) -> float:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(name + "="):
			return float(a.substr(name.length() + 1))
	return default


static func secs() -> float:
	return _arg("--cloud-ab", 0.0)


## --cloud-ab=<s> or --cloud-adaptive=0|1 (the picture with one stepping, for before / after shots).
static func wanted() -> bool:
	return secs() > 0.0 or _arg("--cloud-adaptive", -1.0) >= 0.0


static func run(s: Node, f: Node, scene: String, sec: float) -> void:
	var cam := f.get_viewport().get_camera_3d()
	var layer := cam.get_node_or_null("CloudLayer") as CloudLayer
	if layer == null:
		push_error("cloud A/B: no CloudLayer on the camera")
		return
	var force := _arg("--cloud-adaptive", -1.0)
	if sec <= 0.0:
		layer.adaptive = force > 0.5
		for i in 30:
			await RenderingServer.frame_post_draw  # the temporal history settles on the new stepping
		return
	var main_rid := f.get_viewport().get_viewport_rid()
	var march: SubViewport = layer._up._march if layer._up != null else null
	var rids: Array[RID] = [main_rid]
	if march != null:
		rids.append(march.get_viewport_rid())
	for r in rids:
		RenderingServer.viewport_set_measure_render_time(r, true)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var acc := [[0.0, 0.0, 0.0, 0], [0.0, 0.0, 0.0, 0]]  # per variant: frame ms, main GPU ms, march GPU ms, frames
	for round in ROUNDS:
		for v in 2:
			layer.adaptive = v == 1
			for i in 10:
				await RenderingServer.frame_post_draw  # the uniform flips with the next update_layer; let history settle
			var start := Time.get_ticks_usec()
			var last := start
			while Time.get_ticks_usec() - start < sec * 1e6:
				await RenderingServer.frame_post_draw
				var now := Time.get_ticks_usec()
				var a: Array = acc[v]
				a[0] += (now - last) / 1000.0
				a[1] += RenderingServer.viewport_get_measured_render_time_gpu(main_rid)
				a[2] += RenderingServer.viewport_get_measured_render_time_gpu(rids[-1]) if march != null else 0.0
				a[3] += 1
				last = now
	for r in rids:
		RenderingServer.viewport_set_measure_render_time(r, false)
	var m := acc.map(func(a: Array) -> Array: return [a[0] / maxi(a[3], 1), a[1] / maxi(a[3], 1), a[2] / maxi(a[3], 1)])
	print("CLOUDAB scene=%s preset=%s renderer=%s steps=%d march_vp=%s fixed_ms=%.3f adaptive_ms=%.3f fixed_gpu=%.3f adaptive_gpu=%.3f fixed_march_gpu=%.3f adaptive_march_gpu=%.3f" % [
		scene, Graphics.preset, Graphics.renderer(), layer.steps, march != null and march.render_target_update_mode != SubViewport.UPDATE_DISABLED,
		m[0][0], m[1][0], m[0][1], m[1][1], m[0][2], m[1][2]])
	# The same sky with each stepping, back to back (separate runs differ by the cloud drift). Strobes and beacon are
	# held lit while the pair is saved: their lights also light the aircraft's skin, so one picture caught in a flash
	# and one between flashes made the aircraft look veiled in a dim overcast (a timing artefact, not cloud).
	var steady = Props.get_v("debug/lights_steady", null)
	Props.set_v("debug/lights_steady", true)
	for v in 2:
		layer.adaptive = v == 1
		for i in 30:
			await RenderingServer.frame_post_draw
		await s.save("_fixed" if v == 0 else "_adaptive")
	Props.set_v("debug/lights_steady", steady if steady != null else false)
	layer.adaptive = force > 0.5 if force >= 0.0 else bool(Graphics.PRESETS[Graphics.preset].get("cloud_adaptive", false))
	for i in 30:
		await RenderingServer.frame_post_draw
