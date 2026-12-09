extends RefCounted
## Lightning inside its cloud (docs/CLOUD-PLAN.md C6): each strike has a place (CloudBolt: in a storm cell, else in the
## deck), lights the cloud around it in the shader, scales the scene-wide flash by its distance, and the thunder takes
## that distance.


func test_strike_place() -> String:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var cells := [{"center": Vector2(10000, 4000), "radius": 2000.0}, {"center": Vector2(-8000, 0), "radius": 1500.0}]
	for i in 50:
		var p := CloudBolt.place(Vector3.ZERO, cells, 1000.0, rng)
		var inside := false
		for c in cells:
			if Vector2(p.x, p.y).distance_to(c.center) <= 0.6 * float(c.radius) + 1e-3:
				inside = true
		if not inside or p.z < 1000.0 + CloudBolt.CELL_Z.x or p.z > 1000.0 + CloudBolt.CELL_Z.y:
			return "a strike must sit inside a storm cell, in its height band (%s)" % p
	for i in 50:
		var q := CloudBolt.place(Vector3(500, 500, 300), [], 1000.0, rng)
		var d := Vector2(q.x - 500, q.y - 500).length()
		if d < CloudBolt.MIN_M - 1e-3 or d > CloudBolt.MAX_M + 1e-3 or q.z < 1000.0 + CloudBolt.DECK_Z.x or q.z > 1000.0 + CloudBolt.DECK_Z.y:
			return "without storm cells a strike sits in the deck %.0f..%.0f m away (%s)" % [CloudBolt.MIN_M, CloudBolt.MAX_M, q]
	return ""


func test_flash_fades_with_distance_and_thunder_takes_it() -> String:
	if not is_equal_approx(CloudBolt.reach(1000.0), 1.0) or not is_equal_approx(CloudBolt.reach(40000.0), 0.25):
		return "the scene flash is full near a strike and a quarter far away"
	var prev := 2.0
	for d in range(0, 40000, 2000):
		var r := CloudBolt.reach(float(d))
		if r > prev + 1e-6:
			return "the flash must not grow with distance"
		prev = r
	var th := Thunder.new()
	var near := th.strike_km(2500.0)
	var far := th.strike_km(60000.0)
	var unknown := th.strike_km(-1.0)
	th.free()
	if not is_equal_approx(near, 2.5) or not is_equal_approx(far, 25.0):
		return "thunder takes the strike's distance (clamped to 25 km): %.1f / %.1f km" % [near, far]
	return "" if unknown >= Thunder.NEAR_KM and unknown <= Thunder.FAR_KM else "unknown distance keeps the old random pick"


func test_the_cloud_is_lit_from_inside() -> String:
	var march := FileAccess.get_file_as_string("res://world/cloud_march.gdshaderinc")
	var tower := FileAccess.get_file_as_string("res://world/cloud_tower.gdshaderinc")
	var m := RegEx.create_from_string("const float BOLT_R = ([0-9.]+);").search(march)
	if m == null or not is_equal_approx(float(m.get_string(1)), CloudBolt.R_M):
		return "the shader's BOLT_R must be CloudBolt.R_M"
	if not march.contains("c += bolt_light(p);") or not tower.contains("+ bolt_light(p);"):
		return "both the deck and the tower marches must add the strike's light"
	var fx := FileAccess.get_file_as_string("res://world/weather_fx.gd")
	if not fx.contains("CloudBolt.place(") or not fx.contains("\"environment/lightning_bolt\"") or not fx.contains("CloudBolt.reach(dist)"):
		return "WeatherFx must place each strike and publish it, the scene flash scaled by its distance"
	var layer := CloudLayer.new()
	layer.steps = 10
	layer._ready()
	layer.bolt = Vector4(100, 200, 3000, 0.8)
	layer.update_layer(Vector3.ZERO, 1000.0, 0.9, Vector2.ZERO, Vector3.UP, Color.WHITE, Color.GRAY)
	var sent = layer._mat.get_shader_parameter("bolt")
	layer.free()
	return "" if sent is Vector4 and (sent as Vector4).is_equal_approx(Vector4(100, 200, 3000, 0.8)) else "CloudLayer must hand the strike to the shader (%s)" % [sent]
