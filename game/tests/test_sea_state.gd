extends RefCounted
## The sea follows the wind (world/sea_state.gd, world/weather_fx.gd, the water in terrain.gdshader / terrain_water.gdshaderinc):
## the state maps wind and gust to 0..1, the shader scales are 1 at the default 8 kt (that look is unchanged), WeatherFx
## slews the state and writes the shader global only when it moved, and the shader constants twin the script's.

const DIR := "res://world/"

var _saved := {}


func teardown() -> void:
	for k in _saved:
		if _saved[k] == null:
			Props._p.erase(k)
		else:
			Props.set_v(k, _saved[k])
	_saved.clear()
	RenderingServer.global_shader_parameter_set("sea_state", SeaState.REF_STATE)  # the project default


func _prop(k: String, v: Variant) -> void:
	if not _saved.has(k):
		_saved[k] = Props.get_v(k) if Props.has(k) else null
	Props.set_v(k, v)


func _text(path: String) -> String:
	return FileAccess.get_file_as_string(path)


func test_state_is_monotone_bounded_and_anchored() -> String:
	if SeaState.state(0.0) != 0.0:
		return "no wind must be a glass sea (0), got %f" % SeaState.state(0.0)
	var prev := -1.0
	for kt in 61:
		var s := SeaState.state(float(kt))
		if s < 0.0 or s > 1.0:
			return "state(%d kt) = %f is outside 0..1" % [kt, s]
		if s < prev:
			return "state falls from %f to %f at %d kt" % [prev, s, kt]
		prev = s
	if SeaState.state(-5.0) != 0.0:
		return "a negative wind setting is no wind"
	if absf(SeaState.state(SeaState.REF_KT) - SeaState.REF_STATE) > 1e-4:
		return "state at the default wind %.0f kt is %f, REF_STATE says %f (the shader's SEA_REF)" % [SeaState.REF_KT, SeaState.state(SeaState.REF_KT), SeaState.REF_STATE]
	if SeaState.state(40.0) < 0.9 or SeaState.state(40.0) >= 1.0:
		return "a 40 kt sea should be near full but never past it: %f" % SeaState.state(40.0)
	return ""


func test_gust_raises_it_a_little() -> String:
	var calm := SeaState.state(8.0, 0.0)
	var gusty := SeaState.state(8.0, 30.0)
	if gusty <= calm + 0.02:
		return "a 30 kt gust over 8 kt should roughen the sea (%f vs %f)" % [gusty, calm]
	if gusty >= SeaState.state(30.0):
		return "a gust must roughen the sea less than a steady wind of the gust speed"
	if SeaState.state(8.0, 5.0) != calm or SeaState.state(8.0, 8.0) != calm:
		return "a gust at or under the mean wind changes nothing"
	return ""


func test_scale_is_one_at_the_default_wind_and_spans_its_range() -> String:
	for pair in [SeaState.WAVE, SeaState.RIPPLE, SeaState.FOAM, SeaState.GLINT]:
		var lh: Vector2 = pair
		if not (lh.x < 1.0 and lh.y > 1.0):
			return "%s must go below 1 in a calm sea and above 1 in a rough one" % lh
		if SeaState.scale(SeaState.REF_STATE, lh) != 1.0:
			return "the default 8 kt look must be exactly the old one (scale %f)" % SeaState.scale(SeaState.REF_STATE, lh)
		if absf(SeaState.scale(0.0, lh) - lh.x) > 1e-6 or absf(SeaState.scale(1.0, lh) - lh.y) > 1e-6:
			return "the scale reaches lo at 0 and hi at 1"
		var prev := 0.0
		for i in 101:
			var v := SeaState.scale(float(i) / 100.0, lh)
			if v < prev:
				return "the scale falls at state %d %%" % i
			prev = v
	return ""


func test_slew_takes_the_first_value_and_converges() -> String:
	if SeaState.slew(-1.0, 0.7, 0.016) != 0.7:
		return "the first value is taken directly (a flight opens at its sea, it does not build up)"
	var cur := SeaState.state(8.0)
	var target := SeaState.state(40.0)
	var t := 0.0
	var last := cur
	while cur != target and t < 600.0:
		cur = SeaState.slew(cur, target, 1.0 / 60.0)
		if cur < last or cur > target:
			return "the slew must rise steadily without overshoot"
		last = cur
		t += 1.0 / 60.0
	if cur != target:
		return "the slew never arrived"
	if t < 20.0 or t > SeaState.SLEW_S:
		return "8 -> 40 kt should build over about half a minute, took %.1f s" % t
	if SeaState.slew(0.9, 0.2, 1.0) >= 0.9:
		return "the sea eases down too"
	return ""


func test_weather_fx_writes_only_what_changed() -> String:
	_prop("weather/wind_kt", 8.0)
	_prop("weather/gust_kt", 0.0)
	var fx := WeatherFx.new()
	for i in 600:  # 10 s at 60 fps, a steady wind
		fx._sea_step(1.0 / 60.0)
	if fx.sea_writes != 1:
		fx.free()
		return "a steady wind writes the sea state once, not every frame (%d writes in 600 frames)" % fx.sea_writes
	if absf(Props.get_f("environment/sea_state") - SeaState.REF_STATE) > 1e-4:
		fx.free()
		return "the first frame takes the wind's state directly: %f" % Props.get_f("environment/sea_state")
	Props.set_v("weather/wind_kt", 25.0)  # the sea builds
	var last := Props.get_f("environment/sea_state")
	for i in 3600:  # a minute
		fx._sea_step(1.0 / 60.0)
		var now := Props.get_f("environment/sea_state")
		if absf(now - last) > WeatherFx.SEA_STEP + 0.0005:
			fx.free()
			return "a write jumped %f, more than a step" % absf(now - last)
		last = now
	var target := SeaState.state(25.0)
	var writes := fx.sea_writes
	fx.free()
	if writes < 10 or writes > 150:
		return "a build of %.2f should be written in tens of steps, not %d" % [target - SeaState.REF_STATE, writes - 1]
	if last != target:
		return "the build must end on the target exactly (%f vs %f)" % [last, target]
	return ""


func test_weather_fx_no_write_when_nothing_changed_after_arrival() -> String:
	_prop("weather/wind_kt", 15.0)
	_prop("weather/gust_kt", 22.0)
	var fx := WeatherFx.new()
	fx._sea_step(0.016)
	Props.set_v("weather/wind_kt", 15.2)  # under a step: written once on arrival, then silent
	for i in 4000:
		fx._sea_step(1.0 / 60.0)
	var w := fx.sea_writes
	for i in 1000:
		fx._sea_step(1.0 / 60.0)
	var later := fx.sea_writes
	fx.free()
	if w > 3:
		return "a 0.2 kt change took %d writes" % w
	if later != w:
		return "an arrived sea state wrote %d more times" % (later - w)
	return ""


## The shader's constants are twins of the script's (a hand-edited number in one place only would show a different sea).
func test_shader_constants_twin_the_script() -> String:
	var inc := _text(DIR + "terrain_water.gdshaderinc")
	var re := RegEx.new()
	re.compile("const float SEA_REF = ([0-9.]+);")
	var m := re.search(inc)
	if m == null or absf(float(m.get_string(1)) - SeaState.REF_STATE) > 1e-6:
		return "SEA_REF in terrain_water.gdshaderinc must equal SeaState.REF_STATE"
	if absf(SeaState.REF_STATE - SeaState.state(SeaState.REF_KT)) > 1e-4:
		return "REF_STATE is not the state of REF_KT"
	var pairs := {"SEA_WAVE": SeaState.WAVE, "SEA_RIPPLE": SeaState.RIPPLE, "SEA_FOAM": SeaState.FOAM, "SEA_GLINT": SeaState.GLINT}
	for name in pairs:
		var r := RegEx.new()
		r.compile("const vec2 %s = vec2\\(([0-9.]+), ([0-9.]+)\\);" % name)
		var f := r.search(inc)
		if f == null:
			return "%s is not declared in terrain_water.gdshaderinc" % name
		var want: Vector2 = pairs[name]
		if absf(float(f.get_string(1)) - want.x) > 1e-6 or absf(float(f.get_string(2)) - want.y) > 1e-6:
			return "%s in the shader is %s %s, SeaState has %s" % [name, f.get_string(1), f.get_string(2), want]
	return ""


func test_shader_uses_the_sea_state_in_the_four_places() -> String:
	var main := _text(DIR + "terrain.gdshader")
	var inc := _text(DIR + "terrain_water.gdshaderinc")
	if main.count("\n") + 1 > 300:
		return "terrain.gdshader is over 300 lines (%d): new water code goes in terrain_water.gdshaderinc" % (main.count("\n") + 1)
	if not main.contains("sea_scale(SEA_WAVE)") or not main.contains("sea_scale(SEA_RIPPLE)"):
		return "the wave and ripple slopes must follow the sea state"
	if not main.contains("wave_grad(v_en, TIME)") or not main.contains("water_fine_grad(v_en, TIME,"):
		return "the waves must keep scrolling with TIME in the same direction (a wind change must not make them jump)"
	if not inc.contains("sea_scale(SEA_GLINT)"):
		return "the glint spread must follow the sea state"
	if not inc.contains("mix(1.0, sea_scale(SEA_FOAM), surf)"):
		return "foam must follow the sea state, on open water only (rivers and creeks have none: surf and the open gate)"
	if not inc.contains("global uniform float sea_state;"):
		return "the sea_state global is not declared in terrain_water.gdshaderinc"
	for bad in ["OS.get_name", "GL_VENDOR", "RENDERER_"]:
		if inc.contains(bad):
			return "no vendor, OS or renderer check in the sea code (%s)" % bad
	return ""


func test_project_declares_the_global_at_the_default_look() -> String:
	var g = ProjectSettings.get_setting("shader_globals/sea_state", null)
	if g == null:
		return "project.godot [shader_globals] has no sea_state (a scene without WeatherFx, and every shader compile, need it)"
	if str(g.get("type")) != "float" or absf(float(g.get("value")) - SeaState.REF_STATE) > 1e-4:
		return "sea_state must be a float defaulting to the 8 kt look, got %s" % str(g)
	var s := load(DIR + "terrain.gdshader") as Shader
	if s == null or s.get_shader_uniform_list().is_empty():
		return "terrain.gdshader did not compile"
	return ""
