extends RefCounted
## Adaptive cloud stepping (docs/CLOUD-PLAN.md C2): the shader's march (world/cloud_march.gdshaderinc) and its GDScript
## twin CloudMarch share their numbers; the schedule keeps the preset's budget, reaches the end of the ray, spends no
## full samples in clear air and steps finely inside cloud. Pictures are checked with muted captures (USAGE).

const INC := "res://world/cloud_march.gdshaderinc"


static func _const(src: String, name: String) -> String:
	var m := RegEx.create_from_string("const (?:float|int) " + name + " = ([0-9.eE+-]+);").search(src)
	return m.get_string(1) if m != null else ""


func test_shader_numbers_twin_the_script() -> String:
	var src := FileAccess.get_file_as_string(INC)
	if src == "":
		return "cannot read " + INC
	var want := {"FINE_K": CloudMarch.FINE_K, "FINE_MIN": CloudMarch.FINE_MIN, "FINE_DIV": CloudMarch.FINE_DIV, "EMPTY_RUN": CloudMarch.EMPTY_RUN,
		"SKIP_MARGIN": CloudMarch.SKIP_MARGIN, "FAR_SHARE": CloudMarch.FAR_SHARE}
	for k in want:
		var v := _const(src, k)
		if v == "" or not is_equal_approx(float(v), float(want[k])):
			return "shader %s = '%s', script %s" % [k, v, want[k]]
	var vol := FileAccess.get_file_as_string("res://world/volumetric_clouds.gdshader")
	if not vol.contains('#include "res://world/cloud_march.gdshaderinc"') or not vol.contains("march(ro, rd, kc, t0, t1"):
		return "the raymarch must march through cloud_march.gdshaderinc"
	if vol.contains("for (int i = 0; i < (t1 > t0 ? steps : 0)"):
		return "the old fixed loop must not stay beside the shared march"
	return ""


## A cloud between c0 and c1 (m along the ray) of density dv; the probe sees it with a margin of `pad` metres.
static func _cloud(c0: float, c1: float, dv: float, pad := 60.0) -> Array:
	var maybe := func(t: float) -> bool: return t > c0 - pad and t < c1 + pad
	var dens := func(t: float, _dt: float) -> float: return dv if t > c0 and t < c1 else 0.0
	return [maybe, dens]


func test_clear_air_costs_no_full_samples() -> String:
	var none := func(_t: float) -> bool: return false
	var zero := func(_t: float, _dt: float) -> float: return 0.0
	var r := CloudMarch.run(none, zero, 0.0, 20000.0, 24, 0.5, 60000.0, true)  # all before the far veil (0.55 x 60 km)
	if r.full != 0:
		return "clear air took %d full samples" % r.full
	if r.probes > 25:
		return "clear air took %d probes for 24 steps" % r.probes
	var f := CloudMarch.run(none, zero, 0.0, 20000.0, 24, 0.5, 25000.0, false)
	return "" if f.full == 24 else "the fixed march must take its 24 samples (%d)" % f.full


func test_budget_is_kept_and_the_ray_is_finished() -> String:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for n in 200:
		var t1 := rng.randf_range(500.0, 40000.0)
		var c0 := rng.randf_range(0.0, t1)
		var c1 := c0 + rng.randf_range(50.0, 6000.0)
		var steps: int = [10, 16, 24, 40, 64][n % 5]
		var cl := _cloud(c0, c1, rng.randf_range(0.02, 0.15))
		var r := CloudMarch.run(cl[0], cl[1], 0.0, t1, steps, rng.randf(), 25000.0, true)
		if r.full > steps:
			return "%d full samples for a budget of %d" % [r.full, steps]
		if r.probes > 4 * steps + 40:
			return "%d probes for %d steps" % [r.probes, steps]
		var s: Array = r.samples
		var end: float = (s[-1].x + s[-1].y) if not s.is_empty() else INF
		if r.trans >= 0.03 and not s.is_empty() and end < minf(t1, c1) - 1.0:
			return "the march stopped at %.0f m before the cloud's far side %.0f / ray end %.0f (steps %d)" % [end, c1, t1, steps]
		for v in s:  # a point sample stands for at most ~2 fixed steps (kilometre-long ones smeared cloud into bands)
			if v.y > 2.0 * t1 / steps + 0.01:
				return "a step of %.0f m is longer than twice the fixed step %.0f" % [v.y, t1 / steps]
	return ""


func test_inside_cloud_steps_are_fine_and_the_picture_converges() -> String:
	# a 1.5 km cumulus 3 km away on a 20 km ray: 24 fixed steps are 833 m long, so the fixed march sees it in 1-2
	# samples; the adaptive one steps through it at a quarter of that (the budget floor; 1.5 % of the distance nearer)
	var cl := _cloud(3000.0, 4500.0, 0.05)
	var a: Dictionary = CloudMarch.run(cl[0], cl[1], 0.0, 20000.0, 24, 0.37, 25000.0, true)
	var f: Dictionary = CloudMarch.run(cl[0], cl[1], 0.0, 20000.0, 24, 0.37, 25000.0, false)
	var inside := 0
	for v in a.samples:
		if v.x > 3000.0 and v.x < 4500.0:
			inside += 1
			if v.y > 20000.0 / 24.0 / CloudMarch.FINE_DIV + 1.0:
				return "a fine step inside cloud is %.0f m" % v.y
	# near the camera, on a 3 km ray, the first half of the budget steps through a cloud 400 m away at the floor of a
	# quarter fixed step (31 m); the second half widens to reach the end of the ray
	var near := _cloud(400.0, 900.0, 0.05)
	var n: Dictionary = CloudMarch.run(near[0], near[1], 0.0, 3000.0, 24, 0.37, 25000.0, true)
	var fine_near := 0
	for v in n.samples:
		if v.x > 400.0 and v.x < 900.0 and v.y <= 32.0:
			fine_near += 1
	if fine_near < 8:  # 12 samples in the first half, a few before the edge (the bisection lands up to 1/8 step early)
		return "only %d fine (<= 32 m) samples in a cloud 400-900 m away" % fine_near
	if inside < 6:
		return "only %d adaptive samples inside the cloud" % inside
	var exact := exp(-0.05 * 1500.0 * CloudMarch.EXTINCTION)
	var err_a := absf(a.trans - exact)
	var err_f := absf(f.trans - exact)
	if err_a > 0.05 or err_a > err_f:
		return "adaptive transmittance %.3f vs exact %.3f (fixed %.3f)" % [a.trans, exact, f.trans]
	return ""


func test_far_veil_keeps_fixed_steps() -> String:
	var all := func(_t: float) -> bool: return true
	var some := func(_t: float, _dt: float) -> float: return 0.001
	var r := CloudMarch.run(all, some, 20000.0, 25000.0, 24, 0.0, 25000.0, true)
	for v in r.samples:
		if v.x > CloudMarch.FAR_SHARE * 25000.0 and absf(v.y - 5000.0 / 24.0) > 0.01:
			return "beyond the veil start a step is %.1f m, not the fixed %.1f" % [v.y, 5000.0 / 24.0]
	return "" if r.probes == 0 else "no probes in the far veil (%d)" % r.probes


func test_preset_key_and_layer_uniform() -> String:
	for p in Graphics.ORDER:
		if not (Graphics.PRESETS[p] as Dictionary).has("cloud_adaptive"):
			return "preset %s lacks cloud_adaptive" % p
	if Graphics.PRESETS.low.cloud_adaptive or Graphics.PRESETS.medium.cloud_adaptive:
		return "Low and Medium keep the fixed march: adaptive stepping costs more march time (measured +30-100 %)"
	var layer := CloudLayer.new()
	layer.steps = 10
	layer._ready()
	layer.adaptive = true
	layer.update_layer(Vector3.ZERO, 1000.0, 0.5, Vector2.ZERO, Vector3.UP, Color.WHITE, Color.GRAY)
	var on: float = layer._mat.get_shader_parameter("adaptive")
	layer.adaptive = false
	layer.update_layer(Vector3.ZERO, 1000.0, 0.5, Vector2.ZERO, Vector3.UP, Color.WHITE, Color.GRAY)
	var off: float = layer._mat.get_shader_parameter("adaptive")
	layer.free()
	return "" if on == 1.0 and off == 0.0 else "CloudLayer.adaptive must drive the shader's adaptive (%s / %s)" % [on, off]
