extends Node
## The A320's look-ahead callouts: terrain ahead (common/terrain_ahead.gd) and windshear (common/windshear.gd), reactive and
## radar, the latter in the sim's own storm cells. The other callouts: test_gpws.gd.

const DT := 1.0 / 30.0


func test_terrain_ahead() -> String:
	var ridge := func(e: float, _n: float) -> float: return 900.0 if e > 5000.0 else 0.0
	var none := Vector3(NAN, NAN, 0.0)
	var east := PI / 2.0
	if TerrainAhead.look(Vector3(0, 0, 600), 100.0, east, 0.0, 0.0, ridge, none) != TerrainAhead.CAUTION:
		return "a ridge 50 s ahead is a caution"
	if TerrainAhead.look(Vector3(2500, 0, 600), 100.0, east, 0.0, 0.0, ridge, none) != TerrainAhead.WARNING:
		return "a ridge 25 s ahead is a warning"
	if TerrainAhead.look(Vector3(0, 0, 1200), 100.0, east, 0.0, 0.0, ridge, none) != TerrainAhead.CLEAR:
		return "300 m over the ridge is clear"
	if TerrainAhead.look(Vector3(2500, 0, 600), 100.0, east, deg_to_rad(9.0), 0.0, ridge, none) != TerrainAhead.CLEAR:
		return "a steep turn away is clear"
	var flat := func(_e: float, _n: float) -> float: return 500.0
	return "" if TerrainAhead.look(Vector3(0, 0, 650), 72.0, east, 0.0, -3.6, flat, Vector3(3000, 0, 500)) == TerrainAhead.CLEAR else "a normal approach meets the runway, not terrain"


## Flies through `wind_at(metres flown)`; true when the reactive warning came on.
func _through(wind_at: Callable, ra := 500.0, conf := 3) -> bool:
	var w := Windshear.new()
	var x := 0.0
	var hit := false
	while x < 9000.0:
		x += 72.0 * DT
		hit = w.step(ra, false, false, conf, wind_at.call(x), 0.0, 72.0, DT) or hit
	return hit


func test_windshear_reactive() -> String:
	var burst := func(x: float) -> Vector3:  # the sim's own full-strength microburst, flown through the middle
		var r := x - 4500.0
		var k := absf(r) / 1100.0
		return Vector3(signf(r) * 13.0 * k * exp(1.0 - k), 0.0, 8.0 * exp(-k * k))
	if not _through(burst):
		return "a full-strength microburst must give WINDSHEAR"
	if _through(burst, 2000.0) or _through(burst, 500.0, 0):
		return "not above 1,300 ft, nor clean"
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var gusty := func(x: float) -> Vector3:  # 20 kt gusting 35, rough air
		return Vector3(-10.3 - 7.7 * sin(x / 260.0) + rng.randfn(0.0, 1.5), rng.randfn(0.0, 1.5), rng.randfn(0.0, 1.5))
	return "" if not _through(gusty) else "a gusty day is not windshear"


func test_windshear_in_the_sims_own_storm_cells() -> String:
	var hit := 0
	var seen := 0
	var cells := 0
	for i in range(-6, 7):
		for j in range(-6, 7):
			var cl := CloudStorm.cell(i, j, 1.0, 7)
			if not cl.on:
				continue
			cells += 1
			var c := CloudStorm.center_at(cl, 0.0, Vector2.ZERO)
			var air := func(p: Vector2) -> Vector3: return CloudStorm.sample(Vector3(p.x, p.y, 150.0), 150.0, 0.0, Vector2.ZERO, 1.0, 400.0).wind
			if _through(func(x: float) -> Vector3: return air.call(c + Vector2(0.0, x - 4500.0))):
				hit += 1
			if Windshear.ahead(c - Vector2(0.0, 3500.0), 0.0, 72.0, false, air) != Windshear.CLEAR:
				seen += 1
	return "" if cells > 5 and hit > cells * 0.7 and seen > cells * 0.7 else "%d cells flown through at 500 ft: %d WINDSHEAR, %d seen ahead" % [cells, hit, seen]


func test_windshear_radar() -> String:
	var air := func(at: float) -> Callable: return func(p: Vector2) -> Vector3:
		var r := p.y - at
		var k := absf(r) / 1100.0
		return Vector3(signf(r) * 13.0 * k * exp(1.0 - k), 0.0, 8.0 * exp(-k * k))
	if Windshear.ahead(Vector2.ZERO, 0.0, 72.0, false, air.call(2500.0)) != Windshear.WARNING:
		return "shear 1.3 NM ahead on the approach: GO AROUND"
	if Windshear.ahead(Vector2.ZERO, 0.0, 72.0, false, air.call(5000.0)) != Windshear.CAUTION:
		return "shear 2.7 NM ahead on the approach: MONITOR RADAR DISPLAY"
	if Windshear.ahead(Vector2.ZERO, 0.0, 40.0, true, air.call(5000.0)) != Windshear.WARNING:
		return "on the take-off roll it is a warning out to 3 NM"
	return "" if Windshear.ahead(Vector2.ZERO, 0.0, 72.0, false, func(_p): return Vector3.ZERO) == Windshear.CLEAR else "calm air"
