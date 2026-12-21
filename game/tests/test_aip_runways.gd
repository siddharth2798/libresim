extends RefCounted
## Runways as the eAIP publishes them (world/runway_info.gd; tools/09_runways.py writes the facts): paint and lights at a
## displaced landing threshold, nothing of the runway on a stopway or blast pad, the AD 2.14 lighting facts of a one-way
## runway (Leh), and taxi guidance that leaves out an end closed to take-off. Synthetic runways, no data needed.

const W := 45.0


static func _flat(_e: float, _n: float) -> float:
	return 10.0


## A north-south runway from (0, 0) to (0, length): end 0 lands northward (ident a), end 1 southward (ident b).
func _rec(length: float, a: String, b: String, ea := {}, eb := {}) -> Dictionary:
	var e0 := {"ident": a, "x": 0.0, "y": 0.0, "h": 10.0, "heading_true": 0.0}
	var e1 := {"ident": b, "x": 0.0, "y": length, "h": 10.0, "heading_true": 180.0}
	e0.merge(ea)
	e1.merge(eb)
	return {"airport": "TEST", "width": W, "length": length, "surface": "asphalt", "ends": [e0, e1]}


func test_runway_info_defaults_to_the_paved_ends() -> String:
	var r := _rec(2000.0, "36", "18")
	if RunwayInfo.thr(r, 0) != 0.0 or RunwayInfo.rex(r, 1) != 0.0 or RunwayInfo.landing_length(r, 0) != 2000.0:
		return "a record without eAIP facts lands and rolls on the whole pavement"
	if not RunwayInfo.can_land(r, 1) or not RunwayInfo.can_take_off(r, 0) or not RunwayInfo.lights(r, 0).is_empty():
		return "a record without eAIP facts is open both ways with the rules-of-thumb lights"
	var d := _rec(3000.0, "36", "18", {"thr": 400.0}, {"thr": 150.0, "rex": 150.0, "lda": 2400.0})
	if RunwayInfo.landing_length(d, 0) != 2450.0 or RunwayInfo.landing_length(d, 1) != 2400.0:
		return "landing length: threshold to the far extremity, or the declared LDA (%s, %s)" % [
			RunwayInfo.landing_length(d, 0), RunwayInfo.landing_length(d, 1)]
	if not RunwayInfo.threshold(d, 0).is_equal_approx(Vector2(0, 400)):
		return "threshold of end 0 at %s, want 400 m in" % RunwayInfo.threshold(d, 0)
	return ""


## VABB 27/09: 27 lands 483 m in (LDA 2965 m), 09 lands 163 m in with 22 m of pavement past its extremity.
func test_markings_start_at_the_landing_threshold() -> String:
	var r := _rec(3470.0, "27", "09", {"thr": 483.0, "lda": 2965.0}, {"thr": 163.0, "rex": 22.0, "lda": 3048.0})
	r.width = 60.0
	var u := RunwayMarkings.uniforms(r)
	if u.get("thr_off", Vector4.ZERO) != Vector4(483.0, 163.0, 0.0, 22.0):
		return "thr_off %s: the shader needs both thresholds and extremities" % u.get("thr_off")
	var aim: Vector4 = u.aim
	var aim_b: Vector4 = u.aim_b
	if aim.x != float(RunwayMarkings.aiming_point(2965.0, 60.0).dist) or aim_b.x != float(RunwayMarkings.aiming_point(3048.0, 60.0).dist):
		return "aiming points by each end's landing distance: %s, %s" % [aim, aim_b]
	var first := 483.0 + RunwayMarkings.designator_end("27")
	if float(u.cl_start) < first:
		return "centreline dashes start at %.0f m, inside 27's displaced threshold paint (designator ends %.0f m)" % [u.cl_start, first]
	var plain := RunwayMarkings.uniforms(_rec(3470.0, "27", "09"))
	if plain.thr_off != Vector4.ZERO or plain.tdz_bits_b != -1:
		return "a runway without offsets keeps the plain layout"
	return ""


func test_shader_draws_displaced_thresholds_and_chevrons() -> String:
	var marks := FileAccess.get_file_as_string("res://world/runway_marks.gdshaderinc")
	var v2 := FileAccess.get_file_as_string("res://world/runway_v2.gdshader")
	for k in ["uniform vec4 thr_off", "uniform vec4 aim_b", "float rw_displaced(", "float rw_chevrons(", "float st = s - rw_thr(end_i)"]:
		if not marks.contains(k):
			return "runway_marks.gdshaderinc lacks %s" % k
	if not v2.contains("rw_chevrons(s, x, end_i, hx, hs)") or not v2.contains("RW_YELLOW"):
		return "runway_v2 must paint the yellow chevrons over a stopway or blast pad"
	for path in ["res://world/runway_v2.gdshader", "res://world/runway_bake.gdshader"]:  # both compile, with the new uniforms
		var names := (load(path) as Shader).get_shader_uniform_list().map(func(u): return u.name)
		if not names.has("thr_off") or not names.has("aim_b"):
			return "%s did not compile with thr_off and aim_b (uniforms: %d)" % [path, names.size()]
	return ""


func _span(s: LightSet) -> Vector2:  # [min y, max y] of the lights in s
	var v := Vector2(INF, -INF)
	for i in s.count:
		v = Vector2(minf(v.x, s.pos(i).y), maxf(v.y, s.pos(i).y))
	return v


## End 36 displaced 400 m; end 18 has a 150 m stopway (VAPO-like), so its runway extremity and threshold are 150 m in.
func test_lights_at_a_displaced_threshold_and_a_stopway() -> String:
	var r := AirportLights.describe(_rec(3000.0, "36", "18", {"thr": 400.0}, {"thr": 150.0, "rex": 150.0}), [])
	var s := LightSet.new()
	RunwayLightLayout.threshold_bar(r, 0, _flat, s)
	for i in s.count:
		var y: float = s.pos(i).y
		if s.color(i) == RunwayLightLayout.GREEN and absf(y - 399.5) > 0.1:
			return "36's green threshold bar at y %.1f, want the displaced threshold (400 m)" % y
		if s.color(i) == RunwayLightLayout.RED and absf(y + 0.5) > 0.1:
			return "the red end bar for 18's roll at y %.1f, want the runway extremity (0 m)" % y
	var e := LightSet.new()
	RunwayLightLayout.edges(r, _flat, e)
	var reds := 0
	for i in e.count:
		var y: float = e.pos(i).y
		if y > 2850.0 + 0.1:
			return "an edge light at y %.0f stands on 18's stopway" % y
		if e.beam(i).y < 0.0 and (e.color(i) == RunwayLightLayout.RED) != (y < 399.0):
			return "edge light at y %.0f toward 36's approach: red over the displaced part only" % y
		reds += int(e.color(i) == RunwayLightLayout.RED)
	if reds < 12:
		return "only %d red edge beams over 400 m of displaced threshold" % reds
	var c := LightSet.new()
	RunwayLightLayout.centreline(r, _flat, c)
	if _span(c).y > 2850.0:
		return "centreline lights reach y %.0f, onto the stopway" % _span(c).y
	var p := Papi.units(r, 0, _flat)
	if p.is_empty() or absf(p[0].pos.y - 700.0) > 0.1:
		return "36's PAPI 300 m past its threshold (y 700), got %s" % [p[0].pos if not p.is_empty() else "none"]
	var a := LightSet.new()
	ApproachLights.build(r, 0, _flat, a, LightSet.new())
	if a.count == 0 or _span(a).y > 400.0 - 59.0:
		return "36's approach lights must run out from its threshold (nearest at y %.0f)" % _span(a).y
	return ""


## Leh (eAIP AD 2.13, 2.14): one runway, 07 lands only, 25 departs only. 07 has a right-hand PAPI and 2,134 m of edge
## lights from its threshold, no approach, centreline, touchdown-zone or end lights; 25 has none of its own.
func test_leh_lights_as_published() -> String:
	var none := {"approach": "none", "papi": "none", "edge_m": 0, "centreline": false, "tdz": false, "threshold": false, "end": false}
	var l07 := {"approach": "none", "papi": "right", "edge_m": 2134, "centreline": false, "tdz": false, "threshold": true, "end": false}
	var rw := _rec(3172.0, "25", "07", {"thr": 400.0, "landing": false, "lights": none}, {"takeoff": false, "lights": l07})
	var r := AirportLights.describe(rw, [])
	if r.centreline:
		return "Leh has no centreline lights"
	var s := LightSet.new()
	RunwayLightLayout.build(r, _flat, s)
	var greens := 0
	for i in s.count:
		var y: float = s.pos(i).y
		if s.color(i) == RunwayLightLayout.RED:
			return "a red light at y %.0f: Leh has no end lights and nothing displaced is lit" % y
		if s.color(i) == RunwayLightLayout.GREEN:
			greens += 1
			if absf(y - 3172.5) > 0.1:
				return "a green light at y %.0f: only 07's threshold has a bar" % y
		elif y < 3172.0 - 2134.0 - 0.1:
			return "an edge light at y %.0f, past 07's 2,134 m of lit runway" % y
	if greens == 0:
		return "07 lost its threshold bar"
	if not Papi.units(r, 0, _flat).is_empty():
		return "25 has no PAPI"
	var p := Papi.units(r, 1, _flat)
	if p.size() != 4 or p[0].pos.x >= 0.0:  # landing south, the right is the west (x < 0)
		return "07's PAPI: 4 units on the right, got %s" % [p]
	return ""


func test_taxi_guidance_leaves_out_ends_closed_to_take_off() -> String:
	if GroundChoice.takeoff_penalty("TEST", {"ident": "07", "takeoff": false}) != GroundChoice.CLOSED:
		return "an end the eAIP closes to take-off is taken last"
	if GroundChoice.takeoff_penalty("TEST", {"ident": "25"}) != 0.0:
		return "an open end has no penalty"
	if GroundChoice.takeoff_penalty("VILH", {"ident": "07"}) != GroundChoice.CLOSED or GroundChoice.takeoff_penalty("VILH", {"ident": "25"}) != 0.0:
		return "at Leh the taxi guidance must follow ATC's runway_rules: depart 25, never 07"
	var src := FileAccess.get_file_as_string("res://world/ground_ops.gd")
	if not src.contains("GroundChoice.takeoff_penalty(icao, e)"):
		return "GroundOps must score runway ends with GroundChoice.takeoff_penalty"
	return ""
