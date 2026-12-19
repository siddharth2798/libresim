extends RefCounted
## Rolling up a sloping runway (Leh 07 climbs about 3 %): the struts' dampers see the speed into the ground surface
## (GearGround.ground_rate), not the vertical speed. Before, at 50 kt up 3 % the wheels rise 0.8 m/s, the dampers read
## that as the struts extending and pulled the aircraft down: the Cessna sank 0.37 m deeper than on level ground and its
## propeller struck the runway.


## Lowest CG height over the ground while rolling for `seconds` at `mps`, heading north, on ground(n, e).
func _lowest(ground: Callable, mps: float, seconds: float) -> float:
	var f := FDM.new(AircraftDef.load_def("c172"))
	f.ground_height = ground
	f.set_on_ground(0.0, 0.0, 0.0)
	for i in 240:  # settle at rest
		f.step(1.0 / 120.0)
	f.v_b = Vector3(mps, 0.0, 0.0)
	var low := 1e9
	for i in int(seconds * 120.0):
		f.step(1.0 / 120.0)
		if i > 120:  # past the first second: the struts have found their load
			low = minf(low, -f.pos_d - ground.call(f.pos_n, f.pos_e))
	return low


func test_rolling_up_a_slope_keeps_the_struts_where_level_ground_has_them() -> String:
	var level := _lowest(func(_n: float, _e: float) -> float: return 0.0, 26.0, 4.0)
	var uphill := _lowest(func(n: float, _e: float) -> float: return 0.03 * n, 26.0, 4.0)
	var downhill := _lowest(func(n: float, _e: float) -> float: return -0.03 * n, 26.0, 4.0)
	print("    CG over the ground at 50 kt: level %.3f m, up 3 %% %.3f m, down 3 %% %.3f m" % [level, uphill, downhill])
	if absf(uphill - level) > 0.05 or absf(downhill - level) > 0.05:
		return "rolling on a 3 %% slope the CG rides %.3f / %.3f m over the ground, on level ground %.3f m (sinks into an uphill runway)" % [uphill, downhill, level]
	return ""


func test_the_ground_rate_is_the_slope_times_the_speed() -> String:
	var g := func(n: float, e: float) -> float: return 0.03 * n + 0.01 * e
	var p := Vector3(1711976.8, 381158.1, -3220.0)  # far from the origin, as at Leh: float32 positions
	var gd: float = -g.call(float(p.x), float(p.y))
	var r := GearGround.ground_rate(g, p, gd, Vector2(30.0, 0.0))
	if absf(r - (-0.9)) > 0.01:
		return "north at 30 m/s up a 3 %% slope the surface rises 0.9 m/s (down coordinate -0.9), got %.3f" % r
	if GearGround.ground_rate(g, p, gd, Vector2.ZERO) != 0.0:
		return "standing still the surface does not move"
	return ""
