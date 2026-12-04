extends Node
## Cloud parity probe (docs/CLOUD-PLAN.md C0): the shader's density() (world/cloud_density.gdshaderinc, the same function
## the raymarch uses) evaluated on the GPU at fixed points, read back and compared with the CPU twin CloudField.density.
## Catches drift between the cloud on screen and the cloud the aircraft meets. Needs a GPU, so it is not part of
## tools/test_all.sh; muted like every run:
##   godot --audio-driver Dummy --path game res://tests/debug_cloud_parity.tscn [--rendering-method mobile]
## Prints one PARITY line per shape path (2D: Low / Medium / fallback, 3D: High and up) and exits 1 when a point
## differs by more than TOL (8-bit textures are filtered with limited precision on the GPU).

const N := 96
const TOL := 0.02  # measured max 0.001 on Forward+, Mobile and Compatibility (Apple M5 Max, Metal)
const BASE := 1000.0
const COVER := 0.6
const DRIFT := Vector2(1234.5, -876.0)
const SHEAR := Vector2(180.0, 60.0)

var _vp: SubViewport
var _mat: ShaderMaterial


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var lo := CloudLayer._noise(256, 0.012, 4, 1)
	var hi := CloudLayer._noise(256, 0.03, 3, 2)
	CloudShape.start()
	var t := 0.0
	while (lo.get_image() == null or hi.get_image() == null or not CloudShape.is_ready()) and t < 10.0:
		await get_tree().process_frame
		t += get_process_delta_time()
	var tex := CloudShape.textures()
	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://tests/cloud_parity.gdshader")
	var params := {"noise_lo": lo, "noise_hi": hi, "shape_tex": tex[0], "detail_3d": tex[1], "cloud_base": BASE,
		"cloud_thick": CloudField.THICK, "coverage": COVER, "wind_offset": DRIFT, "shear": SHEAR}
	for k in params:
		_mat.set_shader_parameter(k, params[k])
	_vp = SubViewport.new()
	_vp.size = Vector2i(N, 1)
	_vp.use_hdr_2d = true
	_vp.transparent_bg = true
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var rect := ColorRect.new()
	rect.size = Vector2(N, 1)
	rect.material = _mat
	_vp.add_child(rect)
	add_child(_vp)
	var bad := false
	# the 2D path (900 m), the 3D path in the 900 m slab and in cumulus's 2.5 km slab (C2, CloudField.slab_m)
	for cfg in [[false, CloudField.THICK], [true, CloudField.THICK], [true, CloudField.CU_DEPTH]]:
		var pts := _points(cfg[1])
		_mat.set_shader_parameter("pts", PackedVector3Array(pts))
		_mat.set_shader_parameter("shape_3d", 1.0 if cfg[0] else 0.0)
		_mat.set_shader_parameter("cloud_thick", cfg[1])
		for i in 4:
			await RenderingServer.frame_post_draw
		bad = _compare(_vp.get_texture().get_image(), pts, cfg[0], cfg[1]) or bad
	_vp.queue_free()
	await get_tree().process_frame
	get_tree().quit(1 if bad else 0)


## N fixed points in one tile: half where the CPU twin says cloud (so the comparison is not all zeros), the rest anywhere.
func _points(slab: float) -> Array[Vector3]:
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var out: Array[Vector3] = []
	var tries := 0
	while out.size() < N and tries < 20000:
		tries += 1
		var p := Vector3(rng.randf() * 9000.0, rng.randf() * 9000.0, BASE + rng.randf() * slab)
		if out.size() < N / 2 and CloudField.density(p, BASE, COVER, DRIFT, SHEAR, true, slab) < 0.05:
			continue
		out.append(p)
	return out


func _compare(img: Image, pts: Array[Vector3], detailed: bool, slab: float) -> bool:
	var worst := 0.0
	var sum := 0.0
	var lit := 0
	var g_err := 0.0
	for i in N:
		var c := img.get_pixel(i, 0)
		var cpu := CloudField.density(pts[i], BASE, COVER, DRIFT, SHEAR, detailed, slab)
		var e := absf(c.r - cpu)
		worst = maxf(worst, e)
		sum += e
		lit += 1 if cpu > 0.05 else 0
		g_err = maxf(g_err, absf(c.g - 0.5))
	var path := ("3d" if detailed else "2d") + "_%d" % roundi(slab)
	print("PARITY path=%s renderer=%s points=%d with_cloud=%d max_err=%.4f mean_err=%.4f readback_err=%.4f tol=%.2f" % [
		path, RenderingServer.get_current_rendering_method(), N, lit, worst, sum / N, g_err, TOL])
	return worst > TOL or g_err > 0.01
