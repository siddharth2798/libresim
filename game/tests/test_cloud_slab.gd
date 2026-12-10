extends RefCounted
## Taller cumulus (docs/CLOUD-PLAN.md C2): on the 3D path cumulus and cumulonimbus draw a 2.5 km slab in which each cell
## has its own top (CloudShape.top_m, most low, a few tall); the 900 m slab keeps C1's shape (tests/test_cloud_shape.gd
## compares it with C1's formula); the physics (density_deep) uses the same cells up to 2.5 km.

const BASE := 1000.0


func test_slab_per_kind_and_path() -> String:
	var cases := [[CloudField.CUMULUS, true, CloudField.CU_DEPTH], [CloudField.CUMULONIMBUS, true, CloudField.CU_DEPTH],
		[CloudField.CUMULUS, false, CloudField.THICK], [CloudField.STRATIFORM, true, CloudField.THICK],
		[CloudField.CLEAR, true, CloudField.THICK], ["", true, CloudField.THICK]]
	for c in cases:
		if not is_equal_approx(CloudField.slab_m(c[0], c[1]), c[2]):
			return "slab_m(%s, %s) = %s, want %s" % [c[0], c[1], CloudField.slab_m(c[0], c[1]), c[2]]
	return ""


func test_cell_tops_are_bounded_and_mostly_low() -> String:
	for slab in [900.0, 1600.0, 2500.0]:
		for b in [0.0, 0.25, 0.5, 0.75, 1.0]:
			for core in [0.0, 0.7, 1.0]:
				var t := CloudShape.top_m(b, 0.5, slab, core)
				if t < CloudShape.TOP_MIN_M - 1e-3 or t > slab + 1e-3:
					return "top %.0f m outside %.0f..%.0f (b %s, core %s)" % [t, CloudShape.TOP_MIN_M, slab, b, core]
		if not is_equal_approx(CloudShape.top_m(1.0, 0.5, slab, 1.0), slab):
			return "the highest field value over the strongest core must reach the slab top (%s)" % slab
	if not is_equal_approx(CloudShape.top_m(0.6, 0.5, 900.0, 1.0), CloudShape.top_m(0.6, 0.5, 900.0, 0.0)):
		return "the 900 m slab ignores the core (C1 unchanged)"
	if CloudShape.top_m(0.6, 0.5, 2500.0, 0.95) < CloudShape.top_m(0.6, 0.5, 2500.0, 0.3) + 500.0:
		return "in a deep slab a strong core must grow a clearly taller cell"
	if CloudShape.top_m(0.5, 0.5, 2500.0) > 1100.0:
		return "the median cell of a 2.5 km slab tops out at %.0f m: most cells must stay low" % CloudShape.top_m(0.5, 0.5, 2500.0)
	if not is_equal_approx(CloudShape.top_m(0.3, 1.0, 2500.0), 2500.0):
		return "a cumulonimbus deck (cover 1) keeps one flat top"
	return ""


## Share of cloudy columns (cloud 150 m above the base) whose cloud reaches `at_m`.
static func _reach(slab: float, at_m: float, cover := 0.5) -> Vector2:
	var low := 0
	var reach := 0
	for x in range(0, 18000, 300):
		for y in range(0, 18000, 300):
			if CloudField.density(Vector3(x, y, BASE + 150.0), BASE, cover, Vector2.ZERO, Vector2.ZERO, true, slab) > 0.05:
				low += 1
				if CloudField.density(Vector3(x, y, BASE + at_m), BASE, cover, Vector2.ZERO, Vector2.ZERO, true, slab) > 0.05:
					reach += 1
	return Vector2(low, reach)


func test_a_deep_slab_adds_a_few_tall_cells() -> String:
	var thin := _reach(CloudField.THICK, 850.0)
	var deep := _reach(CloudField.CU_DEPTH, 850.0)
	var tall := _reach(CloudField.CU_DEPTH, 1800.0)
	if thin.x < 50:
		return "too few cloudy columns (%d)" % thin.x
	if absf(deep.x - thin.x) > thin.x * 0.1:  # the same cells: tops shift a little with the slab, so the domes near the base do too
		return "the bases must be about the same cells in both slabs (%d vs %d cloudy columns)" % [deep.x, thin.x]
	if tall.y == 0:
		return "no cell of the 2.5 km slab reaches 1800 m"
	if tall.y > tall.x * 0.25:
		return "%d of %d cells reach 1800 m: tall cells must be the few" % [tall.y, tall.x]
	if _reach(CloudField.THICK, 1800.0).y != 0:
		return "the 900 m slab cannot hold cloud at 1800 m"
	return ""


func test_physics_uses_the_drawn_cells_up_to_the_slab_top() -> String:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i in 300:
		var p := Vector3(rng.randf_range(0, 18000), rng.randf_range(0, 18000), BASE + rng.randf() * CloudField.CU_DEPTH)
		var want := CloudField.density(p, BASE, 0.5, Vector2.ZERO, Vector2(80, 0), true, CloudField.CU_DEPTH)
		var got := CloudField.density_deep(p, BASE, 0.5, Vector2.ZERO, CloudField.CUMULUS, Vector2(80, 0))
		if absf(got - want) > 1e-6:
			return "cumulus physics %.4f vs the drawn 2.5 km cells %.4f at %s" % [got, want, p]
	var above := Vector3(5000, 5000, BASE + CloudField.CU_DEPTH + 100.0)
	if CloudField.density_deep(above, BASE, 0.5, Vector2.ZERO, CloudField.CUMULUS) != 0.0:
		return "no cumulus above its 2.5 km slab"
	# cumulonimbus: continuous at the slab top, its tower above it (physics only until C3)
	var hits := 0
	for x in range(0, 18000, 500):
		var under := CloudField.density_deep(Vector3(x, 4000, BASE + CloudField.CU_DEPTH - 0.5), BASE, 1.0, Vector2.ZERO, CloudField.CUMULONIMBUS)
		var over := CloudField.density_deep(Vector3(x, 4000, BASE + CloudField.CU_DEPTH + 0.5), BASE, 1.0, Vector2.ZERO, CloudField.CUMULONIMBUS)
		if absf(under - over) > 0.02:
			return "cumulonimbus jumps at the slab top (%.3f / %.3f)" % [under, over]
		if CloudField.density_deep(Vector3(x, 4000, 6000.0), BASE, 1.0, Vector2.ZERO, CloudField.CUMULONIMBUS) > 0.05:
			hits += 1
	return "" if hits > 0 else "the cumulonimbus tower above the slab is gone"


func test_layer_draws_the_deep_slab_only_on_the_3d_path() -> String:
	var layer := CloudLayer.new()
	layer.steps = 24
	layer._ready()
	CloudShape.ensure()
	layer.kind = CloudField.CUMULUS
	layer.update_layer(Vector3.ZERO, BASE, 0.5, Vector2.ZERO, Vector3.UP, Color.WHITE, Color.GRAY)
	var flat: float = layer._mat.get_shader_parameter("cloud_thick")
	layer.detail_3d = true
	layer.update_layer(Vector3.ZERO, BASE, 0.5, Vector2.ZERO, Vector3.UP, Color.WHITE, Color.GRAY)
	var deep: float = layer._mat.get_shader_parameter("cloud_thick")
	var p := Vector3(4321.0, 1234.0, BASE + 1500.0)
	var twin := absf(layer.density_at(p) - CloudField.density(p, BASE, 0.5, Vector2.ZERO, layer.shear, true, CloudField.CU_DEPTH))
	layer.kind = CloudField.STRATIFORM
	layer.update_layer(Vector3.ZERO, BASE, 0.5, Vector2.ZERO, Vector3.UP, Color.WHITE, Color.GRAY)
	var deck: float = layer._mat.get_shader_parameter("cloud_thick")
	layer.free()
	if not is_equal_approx(flat, CloudField.THICK):
		return "the 2D path (Low, Medium, fallback) keeps the 900 m slab, got %s" % flat
	if not is_equal_approx(deep, CloudField.CU_DEPTH):
		return "cumulus on the 3D path draws the 2.5 km slab, got %s" % deep
	if not is_equal_approx(deck, CloudField.THICK):
		return "a stratiform deck stays 900 m, got %s" % deck
	return "" if twin < 1e-6 else "CloudLayer.density_at must follow the deep slab it draws"


static func _const(src: String, name: String) -> float:
	var m := RegEx.create_from_string("const float " + name + " = ([0-9.eE+-]+);").search(src)
	return float(m.get_string(1)) if m != null else NAN


func test_one_shadow_projection_with_a_tall_plane() -> String:
	var inc := FileAccess.get_file_as_string("res://world/cloud_shadow.gdshaderinc")
	var want := {"SHADOW_REF_M": CloudShape.SLAB_REF_M, "SHADOW_TALL_SPAN_M": CloudShape.TOP_POW_M,
		"SHADOW_CORE_LO": CloudShape.CORE_LO, "SHADOW_CORE_HI": CloudShape.CORE_HI, "SHADOW_LOW_M": 360.0}
	for k in want:
		if not is_equal_approx(_const(inc, k), float(want[k])):
			return "cloud_shadow.gdshaderinc %s = %s, want %s" % [k, _const(inc, k), want[k]]
	if _const(inc, "SHADOW_TALL_M") <= _const(inc, "SHADOW_LOW_M") or _const(inc, "SHADOW_TALL_M") >= CloudField.CU_DEPTH:
		return "the tall shadow plane must sit inside the tall cells, above the low plane"
	if not inc.contains("cloud_shadow.w - SHADOW_REF_M"):
		return "the tall plane must follow the drawn slab (cloud_shadow.w), off at 900 m"
	for path in ["res://world/terrain.gdshader", "res://world/terrain_water.gdshaderinc", "res://world/vfog_air.gdshader"]:
		var src := FileAccess.get_file_as_string(path)
		if not src.contains("cloud_shade(") or src.contains("cloud_shadow.x + 360.0"):
			return "%s must take the shadow from cloud_shade(), not its own copy" % path
	return ""


func test_shadow_global_carries_the_drawn_slab() -> String:
	var layer := CloudLayer.new()
	layer.steps = 24
	layer._ready()
	CloudShape.ensure()
	layer.kind = CloudField.CUMULUS
	var sun := Color(1.0, 0.95, 0.9)
	layer.update_layer(Vector3.ZERO, BASE, 0.5, Vector2.ZERO, Vector3.UP, sun, Color.GRAY)
	var flat := layer.shadow.w
	layer.detail_3d = true
	layer.update_layer(Vector3.ZERO, BASE, 0.5, Vector2.ZERO, Vector3.UP, sun, Color.GRAY)
	var deep := layer.shadow.w
	layer.free()
	if not is_equal_approx(flat, CloudField.THICK) or not is_equal_approx(deep, CloudField.CU_DEPTH):
		return "cloud_shadow.w must be the drawn slab (900 on the 2D path, 2500 for tall cumulus), got %s / %s" % [flat, deep]
	return ""


func test_height_shading_follows_the_cell() -> String:
	var dens := FileAccess.get_file_as_string("res://world/cloud_density.gdshaderinc")
	var march := FileAccess.get_file_as_string("res://world/cloud_march.gdshaderinc")
	if not dens.contains("float density_h(vec3 p, float step_m, out float cell_h)") or not dens.contains("cell_h = clamp(hn, 0.0, 1.0);"):
		return "density_h must report the height within the cell's own top on the 3D path"
	if not dens.contains("return density_h(p, step_m, cell_h);"):
		return "density() must be density_h() (one shape)"
	if not march.contains("density_h(p, dt, cell_h)") or not march.contains("float h = mix(cell_h, clamp(h_slab, 0.0, 1.0), far_w);"):
		return "the march must shade by the cell's own height (the slab share only in the far veil)"
	return ""


func test_shader_takes_the_cell_top_in_metres() -> String:
	var src := FileAccess.get_file_as_string("res://world/cloud_density.gdshaderinc")
	if not src.contains("float cell_top(float b, float cov, float slab_m, float core)") or not src.contains("hm / (cell_top(s.b, coverage, cloud_thick, core)"):
		return "density() must divide the height in metres by the cell's own top in the drawn slab"
	return ""
