extends Node
## What the Leh challenge adds outside the challenge data: the offset air start down the Indus valley (core/air_offset.gd),
## the probe pilots' rule for it (tests/offset_leg.gd), and lying snow above the season's snow line (world/snow_line.gd,
## terrain_snow.gdshaderinc). No data needed: the challenge itself is checked in test_challenge_resolve.gd and test_challenges.gd.

const NM := 1852.0
const OffsetLeg := preload("res://tests/offset_leg.gd")


func teardown() -> void:
	RenderingServer.global_shader_parameter_set("snow_line", SnowLine.NONE_M)  # the project default


func _near(a: float, b: float, tol: float) -> bool:
	return absf(a - b) <= tol


func test_no_offset_starts_on_the_extended_centreline() -> String:
	var q := AirOffset.place(Vector2(100, 200), 90.0, 5.0, {})
	if not q.pos.is_equal_approx(Vector2(100 - 5.0 * NM, 200)) or q.hdg != 90.0:
		return "a plain start is air_nm out on the back course, on the runway heading: %s" % q
	return ""


## Runway 07 at Leh, heading 068.5: the valley start lies left of the final as the pilot sees it (north of the line),
## 26.5 degrees round from the back course, and heads for the join point 1.5 nm out.
func test_offset_start_lies_off_the_line_and_heads_for_the_join() -> String:
	var hdg := 68.5
	var q := AirOffset.place(Vector2.ZERO, hdg, 8.0, {"deg": 26.5, "side": "left", "join_nm": 1.5})
	var bearing := fposmod(rad_to_deg(atan2(q.pos.x, q.pos.y)), 360.0)
	if not _near(bearing, 248.5 + 26.5, 0.01) or not _near(q.pos.length(), 8.0 * NM, 0.5):
		return "start at bearing %.2f, %.0f m: want 275.0, %.0f m" % [bearing, q.pos.length(), 8.0 * NM]
	var fwd := Vector2(sin(deg_to_rad(hdg)), cos(deg_to_rad(hdg)))
	var right := Vector2(fwd.y, -fwd.x)
	if q.pos.dot(right) >= 0.0:
		return "a left offset must lie left of the final (pilot's view), got %.0f m right" % q.pos.dot(right)
	var join := -fwd * 1.5 * NM
	var to: Vector2 = (join - q.pos).normalized()
	var trk := fposmod(rad_to_deg(atan2(to.x, to.y)), 360.0)
	if not _near(trk, q.hdg, 0.01) or q.hdg <= hdg:
		return "heading %.1f must point at the join point (%.1f) and converge from the left (above %.1f)" % [q.hdg, trk, hdg]
	var r := AirOffset.place(Vector2.ZERO, hdg, 8.0, {"deg": 26.5, "side": "right"})
	return "" if r.pos.dot(right) > 0.0 and r.hdg < hdg else "a right offset is the mirror image"


## Air start on runway 25: the ground 4 nm out on its approach is above the start height, so the aircraft began inside it.
func test_an_air_start_is_lifted_out_of_the_ground() -> String:
	var q := {"pos": Vector2(0.0, -8000.0), "hdg": 0.0}
	if AirOffset.clear_alt(3700.0, q, func(_x: float, _y: float) -> float: return 3300.0) != 3700.0:
		return "clear of the ground the start keeps its height"
	if AirOffset.clear_alt(3700.0, q, func(_x: float, _y: float) -> float: return 4100.0) != 4100.0 + AirOffset.LIFT_M:
		return "a start inside a mountain must be lifted above it"
	if AirOffset.clear_alt(3700.0, q, func(_x: float, y: float) -> float: return 3900.0 if y > -7600.0 else 3300.0) != 3900.0 + AirOffset.LIFT_M:
		return "a ridge just ahead counts too"
	return ""


## Landing only on 07, take-off only on 25 (AIP): with no runway chosen each start takes the end that is open for it.
func test_a_start_without_a_runway_follows_the_one_way_rule() -> String:
	var b := AirportBuilder.new()
	b.data = {"runways": [{"airport": "VILH", "length": 2752.0, "ends": [
		{"ident": "25", "x": 0.0, "y": 0.0, "heading_true": 248.5}, {"ident": "07", "x": -2560.0, "y": -1008.0, "heading_true": 68.5}]}]}
	var got := [b.runway_start("VILH", "", "land").ident, b.runway_start("VILH", "").ident, b.runway_start("VILH", "25", "land").ident]
	b.free()
	return "" if got == ["07", "25", "25"] else "land, take-off, chosen: %s, want 07, 25 and the chosen 25" % [got]


func test_bad_offsets_are_refused() -> String:
	for bad in [[], {"deg": 120.0}, {"side": "up"}, {"deg": 20.0, "join_nm": -1.0}, {"angle": 20.0}]:
		if AirOffset.error(bad) == "":
			return "%s must be refused" % [bad]
	for good in [{}, {"deg": 26.5, "side": "left", "join_nm": 1.5}, {"deg": 10.0}]:
		if AirOffset.error(good) != "":
			return "%s is fine: %s" % [good, AirOffset.error(good)]
	return ""


func test_probe_pilot_flies_the_leg_then_turns_onto_the_line() -> String:
	var off := {"deg": 26.5, "side": "left", "join_nm": 1.5}
	if not is_nan(OffsetLeg.track({}, 68.5, -9000.0, -3000.0, 80.0)):
		return "no offset: the centreline loops fly"
	var far := OffsetLeg.track(off, 68.5, -12000.0, -5000.0, 80.0)  # left of the line, far out: straight for the join point
	var want := 68.5 + rad_to_deg(atan2(5000.0, -1.5 * NM + 12000.0))
	if not _near(far, want, 0.01):
		return "far out it heads for the join point: %.1f, want %.1f" % [far, want]
	var turn := OffsetLeg.track(off, 68.5, -1.5 * NM - 50.0, -200.0, 80.0)  # inside the lead: turning onto the line
	if not (turn > 68.5 and turn < far):
		return "in the turn it cuts toward the line by less than the leg: %.1f (leg %.1f)" % [turn, far]
	if not is_nan(OffsetLeg.track(off, 68.5, -2000.0, -10.0, 80.0)) or not is_nan(OffsetLeg.track(off, 68.5, -300.0, -200.0, 80.0)):
		return "lined up, or over the threshold: the pilots' own loops"
	return ""


func test_snow_line_is_low_in_february_and_high_in_august() -> String:
	if not _near(SnowLine.season_m(45.0), SnowLine.LOW_M, 0.1) or not _near(SnowLine.season_m(45.0 + 182.5), SnowLine.HIGH_M, 0.1):
		return "February %.0f m, August %.0f m" % [SnowLine.season_m(45.0), SnowLine.season_m(227.5)]
	if not (SnowLine.season_m(10.0) < SnowLine.season_m(120.0) and SnowLine.season_m(120.0) < SnowLine.season_m(200.0)):
		return "the line climbs from winter to summer"
	if SnowLine.cover(3250.0, SnowLine.season_m(45.0)) > 0.1 or SnowLine.cover(4000.0, SnowLine.season_m(45.0)) < 1.0:
		return "in February the 3,250 m floor at Leh is all but bare and the 4,000 m ridges are white"
	if not _near(SnowLine.line_m(200.0, 12000.0), 12000.0 * 0.3048, 0.01) or SnowLine.line_m(200.0, 0.0) != SnowLine.season_m(200.0):
		return "a set line (ft) wins over the season's"
	if SnowLine.cover(SnowLine.LOW_M - 2.0 * SnowLine.SNOW_FADE_M, SnowLine.LOW_M) > 0.0 or SnowLine.cover(SnowLine.LOW_M + SnowLine.SNOW_FADE_M, SnowLine.LOW_M) < 1.0:
		return "the band is SNOW_FADE_M either side of the line"
	return "" if SnowLine.season_m(45.0) > 2000.0 else "nothing in the Mumbai-Pune region reaches the line"


func test_snow_line_written_only_when_it_moved() -> String:
	var s := SnowLine.new()
	s.step(40.0, 0.0)
	s.step(40.0, 0.0)
	s.step(40.2, 0.0)  # a fraction of a metre
	if s.writes != 1:
		return "one write for the same line, got %d" % s.writes
	s.step(40.0, 12000.0)  # a set line moves it (the dummy renderer reads no globals back: the count is the check)
	return "" if s.writes == 2 else "a set line is published once: %d writes" % s.writes


func test_snow_shader_twins_the_script_and_is_declared() -> String:
	var g = ProjectSettings.get_setting("shader_globals/snow_line", null)
	if not g is Dictionary or str(g.get("type", "")) != "float" or float(g.get("value", 0.0)) != SnowLine.NONE_M:
		return "project.godot declares snow_line as a float defaulting to %s (no snow): %s" % [SnowLine.NONE_M, g]
	var inc := FileAccess.get_file_as_string("res://world/terrain_snow.gdshaderinc")
	if not inc.contains("global uniform float snow_line;"):
		return "the include declares the global"
	if not inc.contains("const float SNOW_FADE_M = %.1f;" % SnowLine.SNOW_FADE_M):
		return "SNOW_FADE_M differs from snow_line.gd"
	var a := SnowLine.SNOW_ALBEDO
	if not inc.contains("const vec3 SNOW_ALBEDO = vec3(%.2f, %.2f, %.2f);" % [a.x, a.y, a.z]):
		return "SNOW_ALBEDO differs from snow_line.gd"
	var sh := FileAccess.get_file_as_string("res://world/terrain.gdshader")
	if not sh.contains("#include \"res://world/terrain_snow.gdshaderinc\"") or not sh.contains("col = terrain_snow(col, rough, wn, v_alt, v_en, land);"):
		return "terrain.gdshader includes and calls terrain_snow"
	return "" if FileAccess.get_file_as_string("res://world/weather_fx.gd").contains("snow.step(") else "WeatherFx publishes the snow line"


func test_a_lesson_never_keeps_a_previous_offset_or_snow_line() -> String:
	var keep := Session.setup.duplicate(true)
	var was := [Session.mode, Session.training, Session.assist]
	Session.setup.air_offset = {"deg": 20.0}
	Session.setup.snow_line_ft = 12000.0
	Session.begin_lesson("x", {"airport": "VAPO"}, "none")
	var ok: bool = Session.setup.air_offset.is_empty() and float(Session.setup.snow_line_ft) == 0.0
	Session.end_lesson()
	Session.setup = keep
	Session.mode = was[0]
	Session.training = was[1]
	Session.assist = was[2]
	return "" if ok else "a lesson without its own leg or snow line starts on the centreline with the season's snow"
