extends RefCounted
## Cloud shape C1 (docs/CLOUD-PLAN.md): 3D erosion noise, curl warp, per-cell tops and wind shear, in the shader
## (world/cloud_density.gdshaderinc) and its CPU twin (CloudField.density, world/cloud_shape.gd). Rendering cannot be
## checked on the dummy renderer, so these check the structure: the shader's numbers equal the script's, the twin
## equals the formula written out here, the preset key and which presets take the 3D path. The GPU side of the twin
## is checked by the muted probe tests/debug_cloud_parity.tscn.

const INC := "res://world/cloud_density.gdshaderinc"


static func _shader_const(src: String, name: String) -> float:
	var re := RegEx.create_from_string("const float " + name + " = ([0-9.eE+-]+);")
	var m := re.search(src)
	return float(m.get_string(1)) if m != null else NAN


func test_shader_constants_twin_the_script() -> String:
	var src := FileAccess.get_file_as_string(INC)
	if src == "":
		return "cannot read " + INC
	if not is_equal_approx(CloudShape.TOP_MIN_M, CloudShape.TOP_MIN * CloudShape.SLAB_REF_M):
		return "TOP_MIN_M must be TOP_MIN of the 900 m slab"
	var want := {"CURL_M": CloudShape.CURL_M, "TOP_MIN_M": CloudShape.TOP_MIN_M, "EROSION": CloudShape.EROSION,
		"SLAB_REF_M": CloudShape.SLAB_REF_M, "TOP_POW_M": CloudShape.TOP_POW_M, "BASE_RAMP_M": CloudShape.BASE_RAMP_M,
		"CORE_W": CloudShape.CORE_W, "CORE_LO": CloudShape.CORE_LO, "CORE_HI": CloudShape.CORE_HI,
		"EROSION_3D": CloudShape.EROSION_3D, "SHARP_3D": CloudShape.SHARP_3D,
		"DETAIL_M": CloudShape.DETAIL_M, "TILE_M": CloudField.TILE_M}
	for k in want:
		var v := _shader_const(src, k)
		if not is_equal_approx(v, float(want[k])):
			return "shader %s = %s, script %s" % [k, v, want[k]]
	var texel := _shader_const(src, "DETAIL_TEXEL")
	if absf(texel - CloudShape.DETAIL_M / CloudShape.DETAIL_N) > 0.1:
		return "shader DETAIL_TEXEL %s is not DETAIL_M / DETAIL_N" % texel
	if not is_equal_approx(CloudShape.TILE_M, CloudField.TILE_M):
		return "CloudShape.TILE_M must be CloudField.TILE_M"
	for u in ["shape_3d", "shear", "shape_tex", "detail_3d"]:
		if not src.contains("uniform") or not src.contains(" " + u):
			return "the include lacks the uniform " + u
	var vol := FileAccess.get_file_as_string("res://world/volumetric_clouds.gdshader")
	if not vol.contains('#include "res://world/cloud_density.gdshaderinc"') or vol.contains("float density("):
		return "the raymarch must take density() from the shared include, not keep its own copy"
	return ""


func test_shear_is_zero_when_the_winds_match_and_leans_downwind() -> String:
	if CloudShape.shear(Vector2(5, -3), Vector2(5, -3)) != Vector2.ZERO:
		return "same wind at the surface and aloft must give no lean"
	var s := CloudShape.shear(Vector2(2, 0), Vector2(6, 0))  # stronger westerly flow aloft: tops lean east
	if s.x <= 0.0 or absf(s.y) > 1e-6:
		return "lean must point downwind of the difference, got %s" % s
	if not is_equal_approx(s.x, 4.0 * CloudShape.SHEAR_S):
		return "lean %s is not SHEAR_S x the wind difference" % s
	if CloudShape.shear(Vector2.ZERO, Vector2(80, 60)).length() > CloudShape.SHEAR_MAX + 1e-3:
		return "lean must be capped at SHEAR_MAX"
	# shear_now reads the weather: wind FROM 270 at 10 kt and FROM 270 at 30 kt aloft blows east, tops lean east
	var keys := ["weather/wind_dir_deg", "weather/wind_kt", "weather/aloft_dir_deg", "weather/aloft_kt"]
	var old := keys.map(func(k): return Props.get_v(k, null))
	for i in keys.size():
		Props.set_v(keys[i], [270.0, 10.0, 270.0, 30.0][i])
	var now := CloudShape.shear_now()
	for i in keys.size():  # restore, erasing what was not set before (a null value breaks Props.get_f)
		if old[i] == null:
			Props.erase(keys[i])
		else:
			Props.set_v(keys[i], old[i])
	if now.x <= 0.0 or absf(now.y) > 1e-3:
		return "westerly shear must lean the tops east, got %s" % now
	return ""


func test_per_cell_top_is_bounded_and_even_decks_stay_flat() -> String:
	for cover in [0.2, 0.5, 0.79]:
		for b in [0.0, 0.3, 1.0]:
			var t := CloudShape.top_of(b, cover)
			if t < CloudShape.TOP_MIN - 1e-6 or t > 1.0 + 1e-6:
				return "top %s outside TOP_MIN..1 (b %s, cover %s)" % [t, b, cover]
	if not is_equal_approx(CloudShape.top_of(0.0, 0.5), CloudShape.TOP_MIN):
		return "the lowest field value must give the lowest top"
	if not is_equal_approx(CloudShape.top_of(0.0, 1.0), 1.0):
		return "an overcast deck keeps one flat top (the slab top)"
	return ""


## The CPU twin written out again from the plan: if CloudField.density drifts from it, the shader (which follows the
## same text) and the physics disagree.
static func _reference(p: Vector3, base: float, cover: float, drift: Vector2, shear: Vector2) -> float:
	var h := (p.z - base) / CloudField.THICK
	if h < 0.0 or h > 1.0:
		return 0.0
	var en := Vector2(p.x, p.y) - shear * h + drift
	var q := en / 9000.0
	var s := CloudShape.shape_at(q)
	var w := Vector2(s.x, s.y) * (220.0 * (0.5 + 0.5 * h))
	var cov := CloudField.lo(q + w / 9000.0) - (1.0 - cover) * 0.82
	var hn := h / CloudShape.top_of(s.z, cover)
	var dome := cov * 2.6 - hn * hn * 1.1 - (1.0 - smoothstep(0.0, 0.1, h)) * 0.4
	var detail := CloudShape.detail_at(Vector3(en.x + w.x, en.y + w.y, p.z) / 1500.0)
	return clampf((dome + 0.24 - (1.0 - detail) * 0.8) * 4.0, 0.0, 1.0)


func test_cpu_density_matches_the_reference_on_fixed_points() -> String:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var base := 1200.0
	var lit := 0
	for i in 400:
		var p := Vector3(rng.randf_range(-20000, 20000), rng.randf_range(-20000, 20000), base + rng.randf() * 900.0)
		var dr := Vector2(rng.randf_range(-5000, 5000), rng.randf_range(-5000, 5000))
		var sh := Vector2(rng.randf_range(-300, 300), rng.randf_range(-300, 300))
		var got := CloudField.density(p, base, 0.6, dr, sh)
		var want := _reference(p, base, 0.6, dr, sh)
		if absf(got - want) > 1e-5:
			return "density at %s: twin %s, reference %s" % [p, got, want]
		lit += 1 if got > 0.05 else 0
	if lit < 40:
		return "only %d of 400 points in cloud: the check is too weak" % lit
	return ""


func test_shape_is_three_dimensional_and_cells_differ_in_height() -> String:
	# the 3D noise changes with height in a way the 2D lookup (a fixed slant per height) cannot: along a vertical line
	# its values must vary, and they must not repeat the base's
	var same := 0
	for i in 64:
		var u := Vector3(i * 0.013, i * 0.029, 0.0)
		if absf(CloudShape.detail_at(u) - CloudShape.detail_at(u + Vector3(0, 0, 0.37))) < 0.02:
			same += 1
	if same > 16:
		return "3D detail barely changes with height (%d of 64 equal)" % same
	# per-cell tops: of the columns in cloud at 20 % of the slab, fewer reach 80 % than with one flat top (old shape)
	var base := 1000.0
	var reach := [0, 0]
	var low := [0, 0]
	for x in range(0, 18000, 300):
		for y in range(0, 18000, 300):
			for k in 2:
				var d_lo := CloudField.density(Vector3(x, y, base + 180.0), base, 0.5, Vector2.ZERO, Vector2.ZERO, k == 1)
				if d_lo > 0.05:
					low[k] += 1
					if CloudField.density(Vector3(x, y, base + 720.0), base, 0.5, Vector2.ZERO, Vector2.ZERO, k == 1) > 0.05:
						reach[k] += 1
	if low[0] < 50 or low[1] < 50:
		return "too few cloudy columns to compare (%s)" % [low]
	var share_old: float = float(reach[0]) / float(low[0])
	var share_new: float = float(reach[1]) / float(low[1])
	if share_new > share_old * 0.85:
		return "per-cell tops: %.2f of the columns reach 80 %% (flat top %.2f); some cells must stop lower" % [share_new, share_old]
	return ""


func test_wind_shear_moves_the_top_not_the_base() -> String:
	var base := 1000.0
	var sh := Vector2(300.0, 0.0)
	for x in range(0, 9000, 450):
		var p := Vector3(x, 2000.0, base + 1.0)
		if absf(CloudField.density(p, base, 0.6, Vector2.ZERO, sh) - CloudField.density(p, base, 0.6, Vector2.ZERO)) > 0.02:
			return "the base must not move with the shear (x %d)" % x
	var moved := 0
	var h := 800.0 / CloudField.THICK
	for x in range(0, 9000, 150):
		var top := Vector3(x, 2000.0, base + 800.0)
		var leaned := CloudField.density(top + Vector3(sh.x * h, sh.y * h, 0), base, 0.6, Vector2.ZERO, sh)
		if absf(leaned - CloudField.density(top, base, 0.6, Vector2.ZERO)) > 1e-4:
			moved += 1
	return "" if moved == 0 else "at 800 m the sheared cloud must be the unsheared one moved %.0f m downwind (%d differ)" % [sh.x * h, moved]


func test_preset_key_on_every_preset_and_low_keeps_the_2d_path() -> String:
	for p in Graphics.ORDER:
		if not (Graphics.PRESETS[p] as Dictionary).has("cloud_detail_3d"):
			return "preset %s lacks cloud_detail_3d" % p
	if Graphics.PRESETS.low.cloud_detail_3d or Graphics.PRESETS.medium.cloud_detail_3d:
		return "Low and Medium keep the 2D detail path (cost not above baseline)"
	for p in ["high", "ultra", "max"]:
		if not Graphics.PRESETS[p].cloud_detail_3d:
			return "%s must draw the 3D shape" % p
	if CloudLayer.detail_3d_for(Graphics.PRESETS.high, "gl_compatibility"):
		return "the Compatibility fallback keeps the cheap 2D path"
	if not CloudLayer.detail_3d_for(Graphics.PRESETS.high, "forward_plus") or CloudLayer.detail_3d_for(Graphics.PRESETS.low, "mobile"):
		return "detail_3d_for must follow the preset key on Mobile / Forward+"
	return ""


func test_cloud_layer_binds_the_3d_path_only_when_asked() -> String:
	var layer := CloudLayer.new()
	layer.steps = 10
	layer._ready()
	CloudShape.ensure()
	layer.update_layer(Vector3.ZERO, 1000.0, 0.5, Vector2.ZERO, Vector3.UP, Color.WHITE, Color.GRAY)
	var off: float = layer._mat.get_shader_parameter("shape_3d")
	layer.detail_3d = true
	layer.update_layer(Vector3.ZERO, 1000.0, 0.5, Vector2.ZERO, Vector3.UP, Color.WHITE, Color.GRAY)
	var on: float = layer._mat.get_shader_parameter("shape_3d")
	var bound: bool = layer._mat.get_shader_parameter("detail_3d") is ImageTexture3D
	var p := Vector3(1234.0, 567.0, 1300.0)
	var twin := absf(layer.density_at(p) - CloudField.density(p, 1000.0, 0.5, Vector2.ZERO, layer.shear, true))
	layer.free()
	if off != 0.0:
		return "a layer without detail_3d must stay on the 2D path"
	if on != 1.0 or not bound:
		return "detail_3d must bind the 3D noise and switch the shader to it"
	if twin > 1e-6:
		return "CloudLayer.density_at must be the CPU twin of the drawn shape"
	return ""
