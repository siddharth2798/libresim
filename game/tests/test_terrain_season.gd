extends RefCounted
## The gentle seasonal ground colour (world/terrain_season.gd, terrain_season.gdshaderinc, WeatherFx): the same year curve as
## the trees (TreeLook.dryness), no shift at the imagery's season, a small bounded luminance-preserving shift, vegetated
## land only, written to the shader global only when it moved, shader constants twin the script's.

const DIR := "res://world/"

var _saved := {}


func teardown() -> void:
	for k in _saved:
		if _saved[k] == null:
			Props._p.erase(k)
		else:
			Props.set_v(k, _saved[k])
	_saved.clear()
	RenderingServer.global_shader_parameter_set("season_shift", 0.0)  # the project default


func _text(path: String) -> String:
	return FileAccess.get_file_as_string(path)


func test_global_declared_at_the_old_look() -> String:
	var g = ProjectSettings.get_setting("shader_globals/season_shift", null)
	if g == null:
		return "project.godot [shader_globals] has no season_shift (scenes without the publisher, and every shader compile, need it)"
	if str(g.get("type")) != "float" or absf(float(g.get("value"))) > 1e-9:
		return "season_shift must be a float defaulting to 0 (the imagery's look), got %s" % str(g)
	var s := load(DIR + "terrain.gdshader") as Shader
	if s == null or s.get_shader_uniform_list().is_empty():
		return "terrain.gdshader did not compile with the season include"
	return ""


func test_shader_include_present_bounded_and_small_call_site() -> String:
	var main := _text(DIR + "terrain.gdshader")
	var inc := _text(DIR + "terrain_season.gdshaderinc")
	if main.count("\n") + 1 > 300:
		return "terrain.gdshader is over 300 lines (%d)" % (main.count("\n") + 1)
	if inc.is_empty() or inc.count("\n") + 1 > 60:
		return "terrain_season.gdshaderinc is missing or not small (%d lines)" % (inc.count("\n") + 1)
	if not _text(DIR + "terrain_landcover.gdshaderinc").contains('#include "res://world/terrain_season.gdshaderinc"') \
			or main.count("terrain_season(") != 1:
		return "terrain_landcover.gdshaderinc must include the season file (terrain.gdshader is full) and terrain.gdshader call terrain_season once"
	if main.split("\n").size() >= 300:
		return "terrain.gdshader is 300 lines or more (the detail and bump tests say the same)"
	if not inc.contains("global uniform float season_shift;"):
		return "season_shift is not declared in the include"
	for bad in ["OS.get_name", "GL_VENDOR", "texture(", "textureLod(", "texelFetch("]:
		if inc.contains(bad):
			return "the season code must not read textures or check vendors (%s): it reuses the fragment's samples" % bad
	return ""


func test_shader_constants_twin_the_script() -> String:
	var inc := _text(DIR + "terrain_season.gdshaderinc")
	var floats := {"SEASON_MIX_STRAW": TerrainSeason.MAX_MIX_STRAW, "SEASON_MIX_GREEN": TerrainSeason.MAX_MIX_GREEN}
	for n in floats:
		var r := RegEx.new()
		r.compile("const float %s = ([0-9.]+);" % n)
		var m := r.search(inc)
		if m == null or absf(float(m.get_string(1)) - float(floats[n])) > 1e-6:
			return "%s in the shader must equal the script's constant" % n
	var vecs := {"SEASON_STRAW": TerrainSeason.STRAW, "SEASON_GREEN": TerrainSeason.GREEN, "SEASON_LUMA": TerrainSeason.LUMA}
	for n in vecs:
		var r := RegEx.new()
		r.compile("const vec3 %s = vec3\\(([0-9.]+), ([0-9.]+), ([0-9.]+)\\);" % n)
		var m := r.search(inc)
		var want: Vector3 = vecs[n]
		if m == null or absf(float(m.get_string(1)) - want.x) > 1e-6 or absf(float(m.get_string(2)) - want.y) > 1e-6 \
				or absf(float(m.get_string(3)) - want.z) > 1e-6:
			return "%s in the shader must equal the script's constant" % n
	var r := RegEx.new()
	r.compile("float\\[12\\]\\(([^)]*)\\)")
	var m := r.search(inc)
	if m == null:
		return "SEASON_VEG not found"
	var parts := m.get_string(1).split(",")
	if parts.size() != TerrainSeason.CLASS_VEG.size():
		return "SEASON_VEG has %d entries" % parts.size()
	for i in parts.size():
		if absf(float(parts[i]) - float(TerrainSeason.CLASS_VEG[i])) > 1e-6:
			return "SEASON_VEG[%d] differs from TerrainSeason.CLASS_VEG" % i
	return ""


func test_only_vegetated_classes_show_the_season() -> String:
	# WorldCover: 1 tree, 2 shrub, 3 grass, 4 crop are vegetated; 5 built-up, 6 bare, 7 snow, 8 water, 9 wetland, 10 mangrove, 11 moss are not
	for k in TerrainSeason.CLASS_VEG.size():
		var v: float = TerrainSeason.CLASS_VEG[k]
		var vegetated := k >= 1 and k <= 4
		if vegetated != (v > 0.0) or v < 0.0 or v > 1.0:
			return "class %d: share %.2f, vegetated = %s" % [k, v, vegetated]
	return ""


func test_curve_is_the_tree_dryness_curve() -> String:
	var ref := TreeLook.dryness(TerrainSeason.IMAGERY_DAY)
	for d in [0.0, 30.0, 90.0, 121.0, 158.0, 200.0, 225.0, 260.0, 300.0, 340.0, 364.0]:
		var dry := TreeLook.dryness(d)
		var a := TerrainSeason.amount(d)
		if (dry > ref) != (a > 0.0) and absf(dry - ref) > 1e-6:
			return "day %d: dryness %.2f (imagery %.2f) but the season amount is %.2f: it must follow the tree curve" % [d, dry, ref, a]
	if TerrainSeason.amount(121.0) < 0.99 or TerrainSeason.amount(230.0) > -0.99:
		return "the driest day must be +1 (%f) and the greenest -1 (%f)" % [TerrainSeason.amount(121.0), TerrainSeason.amount(230.0)]
	if not (TerrainSeason.amount(150.0) > 0.0 and TerrainSeason.amount(225.0) < 0.0 and TerrainSeason.amount(300.0) < 0.0):
		return "late May must be straw, August and October green"
	for d in 365:
		if absf(TerrainSeason.amount(float(d + 1)) - TerrainSeason.amount(float(d))) > 0.12:
			return "the amount jumps at day %d" % d
	var src := _text(DIR + "terrain_season.gd")
	if src.contains("DRY_YEAR") or not src.contains("TreeLook.dryness("):
		return "terrain_season.gd must call TreeLook.dryness, not carry a second curve"
	return ""


func test_identity_at_the_imagery_season() -> String:
	var a := TerrainSeason.amount(TerrainSeason.IMAGERY_DAY)
	if absf(a) > 1e-6:
		return "the imagery's own day must not shift the ground (%f)" % a
	var c := Color(0.31, 0.42, 0.18)
	var o := TerrainSeason.tint(c, a, 1.0)
	if absf(o.r - c.r) + absf(o.g - c.g) + absf(o.b - c.b) > 1e-6:
		return "a zero amount must return the colour unchanged"
	return ""


func test_shift_is_small_and_keeps_luminance() -> String:
	var worst := 0.0
	for col in [Color(0.31, 0.42, 0.18), Color(0.5, 0.45, 0.25), Color(0.2, 0.3, 0.15), Color(0.7, 0.65, 0.5), Color(0.1, 0.1, 0.1)]:
		var lum: float = TerrainSeason.LUMA.dot(Vector3(col.r, col.g, col.b))
		for amt in [-1.0, -0.5, 0.5, 1.0]:
			var o := TerrainSeason.tint(col, amt, 1.0)
			var lo: float = TerrainSeason.LUMA.dot(Vector3(o.r, o.g, o.b))
			if absf(lo - lum) > 0.002:
				return "luminance moved %.4f -> %.4f (amount %.1f)" % [lum, lo, amt]
			var rel := maxf(maxf(absf(o.r - col.r), absf(o.g - col.g)), absf(o.b - col.b)) / maxf(lum, 0.05)
			worst = maxf(worst, rel)
			var half := TerrainSeason.tint(col, amt, 0.0)
			if absf(half.r - col.r) + absf(half.g - col.g) + absf(half.b - col.b) > 1e-6:
				return "non-vegetated land (veg 0) must not change"
	if TerrainSeason.MAX_MIX_STRAW > 0.15 or TerrainSeason.MAX_MIX_GREEN > 0.15:
		return "the largest mix must stay at or under 15 %"
	if worst > 0.12:
		return "the largest per-channel shift is %.3f of the luminance, a repaint rather than a tint" % worst
	return ""


func test_publisher_writes_only_when_it_moved() -> String:
	var s := TerrainSeason.new()
	for i in 600:  # ten seconds at 60 fps, the date does not move
		s.step(225.0)
	if s.writes != 1:
		return "a fixed date writes once, not every frame (%d writes)" % s.writes
	s.step(225.0 + 0.001)  # under a step
	if s.writes != 1:
		return "a change far under a step must not write (%d)" % s.writes
	var writes := 0
	var last := TerrainSeason.amount(225.0)
	for i in 3000:  # 300 days in 0.1 day steps: the curve goes from August through the dry season
		var d := 225.0 + float(i) * 0.1
		var before := s.writes
		s.step(d)
		if s.writes > before:
			writes += 1
			if absf(TerrainSeason.amount(d) - last) > TerrainSeason.STEP + 0.01:
				return "a write skipped %.3f" % absf(TerrainSeason.amount(d) - last)
			last = TerrainSeason.amount(d)
	if writes > 1000:
		return "too many writes (%d) for 3000 small date steps" % writes
	var after := s.writes
	for i in 500:
		s.step(525.0)
	if s.writes > after + 1:
		return "an arrived date kept writing (%d more)" % (s.writes - after)
	return ""


func test_weather_fx_publishes_the_season() -> String:
	if not _text(DIR + "weather_fx.gd").contains("season.step("):
		return "WeatherFx must publish season_shift through TerrainSeason.step"
	var fx := WeatherFx.new()
	fx.season.step(225.0)
	var w := fx.season.writes
	fx.free()
	if w != 1:
		return "the publisher on WeatherFx wrote %d times for one step" % w
	return ""  # (the dummy renderer keeps no global to read back: the write count above is what is checked)
