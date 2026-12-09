extends RefCounted
## Cloud behaviour through the day (docs/CLOUD-PLAN.md C4): CloudCycle's cover, base and cell life, and their use by the
## physics and the shader.

const LAT := 18.9  # Mumbai
const LON := 72.9


static func _cover_at(h: float, cover := 0.5, conv := 0.7) -> float:
	return CloudCycle.cover_eff(cover, conv, CloudCycle.heat_lag_at(h, 45.0, LAT, LON))


func test_lcl() -> String:
	if not is_equal_approx(CloudCycle.lcl_agl_m(30.0, 20.0), 1250.0) or CloudCycle.lcl_agl_m(20.0, 22.0) != 0.0:
		return "LCL is 125 m per degree of spread, never below the ground"
	return ""


func test_cover_follows_the_day_and_never_exceeds_the_setting() -> String:
	var night := _cover_at(3.0)
	var morning := _cover_at(9.0)
	var afternoon := _cover_at(15.0)
	if not (afternoon > morning and morning > night - 1e-6):
		return "cumulus cover must build through the day (03:00 %.2f, 09:00 %.2f, 15:00 %.2f)" % [night, morning, afternoon]
	if absf(night - 0.5 * (1.0 - CloudCycle.DEPTH * 0.7)) > 0.01:
		return "at night a convective sky keeps 1 - DEPTH x convection of its cover (%.3f)" % night
	var prev := _cover_at(0.0)
	for i in range(1, 24 * 12 + 1):
		var c := _cover_at(i / 12.0)
		if c > 0.5 + 1e-6:
			return "the setting is the most cover a day reaches (%.3f at %.2f h)" % [c, i / 12.0]
		if absf(c - prev) > 0.02:
			return "cover jumps by %.3f in 5 minutes at %.2f h" % [absf(c - prev), i / 12.0]
		prev = c
	if not is_equal_approx(_cover_at(3.0, 0.5, 0.0), 0.5) or not is_equal_approx(_cover_at(3.0, 0.95, 0.7), 0.95):
		return "still air and decks do not cycle"
	return ""


func test_base_rises_in_the_afternoon() -> String:
	var lag_m := CloudCycle.heat_lag_at(8.0, 45.0, LAT, LON)
	var lag_a := CloudCycle.heat_lag_at(15.0, 45.0, LAT, LON)
	var m := CloudCycle.base_eff_m(900.0, 0.5, 0.7, lag_m)
	var a := CloudCycle.base_eff_m(900.0, 0.5, 0.7, lag_a)
	if a <= m:
		return "convective bases rise through the day (%.0f -> %.0f m)" % [m, a]
	if a - 900.0 > CloudCycle.lcl_agl_m(CloudCycle.SPREAD_RISE_C, 0.0) + 1e-3:
		return "the rise is at most the LCL of the afternoon spread"
	return "" if is_equal_approx(CloudCycle.base_eff_m(900.0, 0.5, 0.0, lag_a), 900.0) else "still air keeps its base"


func test_cells_grow_and_decay_on_the_storm_clock() -> String:
	var src := FileAccess.get_file_as_string("res://world/cloud_density.gdshaderinc")
	if not src.contains("const float LIFE_S = %.1f;" % CloudCycle.LIFE_S) or not src.contains("life_t / LIFE_S + s.a"):
		return "the shader must use CloudCycle.LIFE_S and the shape map's alpha as each cell's phase"
	var base := 1000.0
	var tops := []
	for t in [0.0, CloudCycle.LIFE_S * 0.25, CloudCycle.LIFE_S * 0.5, CloudCycle.LIFE_S * 0.75]:
		var reach := 0
		for x in range(0, 18000, 400):
			for y in range(0, 18000, 400):
				if CloudField.density(Vector3(x, y, base + 700.0), base, 0.5, Vector2.ZERO, Vector2.ZERO, true, 900.0, Vector2(t, 0.35)) > 0.05:
					reach += 1
		tops.append(reach)
	if tops.max() == tops.min():
		return "with a life cycle, how many cells reach 700 m must change over a life (%s)" % [tops]
	var p := Vector3(4321.0, 1234.0, base + 400.0)
	if CloudField.density(p, base, 0.5, Vector2.ZERO, Vector2.ZERO, true, 900.0, Vector2(500.0, 0.0)) != CloudField.density(p, base, 0.5, Vector2.ZERO):
		return "amplitude 0 is the shape without a cycle"
	return ""


func test_physics_uses_the_effective_cloud_and_the_slider_kind() -> String:
	var keys := ["weather/cloud_cover", "weather/convection", "weather/time_h", "weather/cloud_base_ft", "environment/sun_elev_deg"]
	var old := keys.map(func(k): return Props.get_v(k, null))
	Props.set_v("weather/cloud_cover", 0.5)
	Props.set_v("weather/convection", 0.7)
	Props.set_v("weather/time_h", 3.0)
	Props.set_v("weather/cloud_base_ft", 3000.0)
	var c := CloudPhysics.conditions()
	var want_cover := CloudCycle.cover_now()
	var want_base := CloudCycle.base_now_m()
	for i in keys.size():  # restore, erasing what was not set before (a null value breaks Props.get_f)
		if old[i] == null:
			Props.erase(keys[i])
		else:
			Props.set_v(keys[i], old[i])
	if not is_equal_approx(float(c.cover), want_cover) or float(c.cover) >= 0.5:
		return "the physics flies the night's reduced cover (%.3f, want %.3f)" % [c.cover, want_cover]
	if not is_equal_approx(float(c.base_m), want_base):
		return "the physics uses the effective base"
	if float(c.life_amp) <= 0.0:
		return "a convective sky has a cell life"
	return ""
