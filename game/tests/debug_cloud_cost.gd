extends Node
## Cloud density cost probe (docs/CLOUD-PLAN.md C0 question "cost of density() per step"): a full-window pass that calls
## the raymarch's density() CALLS times per pixel, measured in the same process as an empty loop, the 2D shape (Low,
## Medium, fallback) and the C1 3D shape, interleaved (A, B, C, A, B, C, ...) so a drifting clock or another program
## on the GPU hits every variant alike. Frame time with vsync off; Metal has no GPU timestamps, so this is the whole
## frame, which here is almost only this pass. Muted, needs a window (not part of tools/test_all.sh):
##   godot --audio-driver Dummy --path game --resolution 1920x1080 res://tests/debug_cloud_cost.tscn [--rendering-method mobile]
## Prints COST lines: ms per frame per variant and ns per density() call per pixel-step.

const CALLS := 384  # far more than a march's 10..64 steps, so the pass outweighs the ~5 ms frame floor of Forward+ / Mobile
const ROUNDS := 6
const SECS := 1.5
const VARIANTS := [["loop", 0.0, 0.0], ["2d", 1.0, 0.0], ["3d", 1.0, 1.0]]  # name, run, shape_3d

var _mat: ShaderMaterial


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var lo := CloudLayer._noise(256, 0.012, 4, 1)
	var hi := CloudLayer._noise(256, 0.03, 3, 2)
	CloudShape.start()
	while lo.get_image() == null or hi.get_image() == null or not CloudShape.is_ready():
		await get_tree().process_frame
	var tex := CloudShape.textures()
	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://tests/cloud_cost.gdshader")
	var params := {"noise_lo": lo, "noise_hi": hi, "shape_tex": tex[0], "detail_3d": tex[1], "cloud_base": 1000.0,
		"cloud_thick": CloudField.THICK, "coverage": 0.6, "shear": Vector2(150.0, 40.0), "calls": CALLS}
	for k in params:
		_mat.set_shader_parameter(k, params[k])
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.material = _mat
	add_child(rect)
	await get_tree().create_timer(1.0).timeout  # shader compile, warm-up
	var sums := [0.0, 0.0, 0.0]
	for r in ROUNDS:
		for v in VARIANTS.size():
			_mat.set_shader_parameter("run", VARIANTS[v][1])
			_mat.set_shader_parameter("shape_3d", VARIANTS[v][2])
			for i in 5:
				await RenderingServer.frame_post_draw  # settle on the new variant
			var t0 := Time.get_ticks_usec()
			var n := 0
			while Time.get_ticks_usec() - t0 < SECS * 1e6:
				await RenderingServer.frame_post_draw
				n += 1
			sums[v] += (Time.get_ticks_usec() - t0) / 1000.0 / n
	var px := float(get_viewport().get_visible_rect().size.x * get_viewport().get_visible_rect().size.y)
	var ms: Array = sums.map(func(s): return s / ROUNDS)
	print("COST renderer=%s size=%s calls=%d loop_ms=%.3f d2_ms=%.3f d3_ms=%.3f ns_per_call_2d=%.4f ns_per_call_3d=%.4f" % [
		RenderingServer.get_current_rendering_method(), get_viewport().get_visible_rect().size, CALLS, ms[0], ms[1], ms[2],
		(ms[1] - ms[0]) * 1e6 / (px * CALLS), (ms[2] - ms[0]) * 1e6 / (px * CALLS)])
	rect.queue_free()
	await get_tree().process_frame
	get_tree().quit()
