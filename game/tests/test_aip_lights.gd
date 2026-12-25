extends RefCounted
## Aerodrome lights as AD 2.14 / 2.15 publish them (FINDINGS_visual.md V1-V9; tools/ref/aerodromes_aip.json through
## runways.json): approach type and length (side rows only on CAT II), PAPI side, slope and distance, unlit runways,
## centreline spacing, touchdown-zone lights and gauge, wing bars in the edge-light line, red stopway lights, beacon rate
## and colours, the landing T and the aiming point at the PAPI. Synthetic runways, no data needed.

const W := 45.0


static func _flat(_e: float, _n: float) -> float:
	return 10.0


## A north-south runway from (0, 0) to (0, length): end 0 lands northward ("36"), end 1 southward ("18").
func _rec(length: float, ea := {}, eb := {}, width := W) -> Dictionary:
	var e0 := {"ident": "36", "x": 0.0, "y": 0.0, "h": 10.0, "heading_true": 0.0}
	var e1 := {"ident": "18", "x": 0.0, "y": length, "h": 10.0, "heading_true": 180.0}
	e0.merge(ea)
	e1.merge(eb)
	return {"airport": "TEST", "width": width, "length": length, "ends": [e0, e1]}


func _app(spec: Dictionary, ils := false, thr := 0.0) -> Array:
	var r := AirportLights.describe(_rec(3000.0, {"lights": spec, "thr": thr}), ["36"] if ils else [])
	var s := LightSet.new()
	var f := LightSet.new()
	ApproachLights.build(r, 0, _flat, s, f)
	var far := 0.0
	var reds := 0
	for i in s.count:
		far = maxf(far, thr - s.pos(i).y)
		reds += int(s.color(i) == RunwayLightLayout.RED)
	return [far, reds, f.count]


func test_approach_type_and_length() -> String:
	var cases := [  # [spec, ils, far m, red side rows?, what]
		[{"approach": "cat1", "approach_m": 740}, true, 740.0, false, "VABB 14 CAT I 740 m"],
		[{"approach": "cat1", "approach_m": 540}, true, 540.0, false, "VABB 09 CAT I 540 m"],
		[{"approach": "cat2", "approach_m": 750}, true, 750.0, true, "VAPO 28 CAT II 750 m"],
		[{"approach": "sals", "approach_m": 300}, false, 300.0, false, "VAKP 25 SALS 300 m"],
		[{"approach": "sals", "approach_m": 150}, true, 150.0, false, "VOCL abridged SALS 150 m"],
		[{}, true, 900.0, false, "an ILS end without AIP facts: CAT I 900 m"],
	]
	for c in cases:
		var got := _app(c[0], c[1])
		if absf(got[0] - c[2]) > 1.0 or (got[1] > 0) != c[3]:
			return "%s: %.0f m, %d red side-row lights" % [c[4], got[0], got[1]]
	var none := _app({"approach": "none"}, true)
	if none[0] != 0.0 or none[2] != 0:
		return "approach NIL (VOSH, VILH): no lights"
	var shifted := _app({"approach": "sals", "approach_m": 420}, false, 400.0)
	if absf(shifted[0] - 420.0) > 1.0:
		return "the system starts at the displaced threshold: %.0f m" % shifted[0]
	return ""


func test_papi_side_slope_and_distance() -> String:
	var spec := {"papi": "right", "papi_deg": 3.26, "papi_m": 387}  # VABB 32 (left in reality; right exercises the side)
	var r := AirportLights.describe(_rec(3000.0, {"lights": spec, "thr": 200.0}), [])
	var units := Papi.units(r, 0, _flat, 300.0)  # the AIP distance wins over the glide path antenna
	if units.size() != 4:
		return "4 units, got %d" % units.size()
	var u0: Vector3 = units[0].pos
	if u0.x <= 0.0 or absf(u0.y - 587.0) > 0.1:
		return "right of the runway, 387 m past the threshold at 200 m: %s" % u0
	if absf(float(units[0].angle) - 3.76) > 0.01 or absf(float(units[3].angle) - 2.76) > 0.01:
		return "settings shifted to the 3.26 deg slope: %s .. %s" % [units[0].angle, units[3].angle]
	var eye := Vector3(0.0, u0.y - 3000.0, u0.z + 3000.0 * tan(deg_to_rad(3.26)))
	if Papi.reading(units, eye) != "WWRR":
		return "on the 3.26 deg path: %s" % Papi.reading(units, eye)
	var both := AirportLights.describe(_rec(3000.0, {"lights": {"papi": "both", "papi_deg": 3.1}}), [])
	if Papi.units(both, 0, _flat).size() != 8:
		return "VOGO: PAPI on both sides"
	if not Papi.units(AirportLights.describe(_rec(3000.0, {"lights": {"papi": "none"}}), []), 0, _flat).is_empty():
		return "PAPI NIL: none"
	return ""


func test_unlit_runway_and_beacons() -> String:
	var nil := {"approach": "none", "papi": "none", "edge_m": 0, "centreline": false, "tdz": false, "threshold": false,
		"end": false}
	var dark := _rec(1128.0, {"lights": nil}, {"lights": nil})
	if not RunwayInfo.dark(dark) or AirportLights.is_lit("VAJJ", dark):
		return "AD 2.14 NIL at both ends (VAJJ, VOSH): the runway is not lit"
	if RunwayInfo.dark(_rec(3000.0, {"lights": nil})) or not AirportLights.is_lit("VILH", _rec(3000.0, {"lights": nil})):
		return "one end lit (VILH 07): the runway is lit"
	var al := AirportLights.new()
	var root := al.build("VAJJ", [dark], [], [], {}, _flat, {"rwy": null})
	var n := root.get_child_count()
	root.free()
	if n != 0:
		return "a dark airport builds no lights (%d nodes)" % n
	var aps := {"VAJJ": {"runways": [dark], "center": Vector2.ZERO}, "VOSH": {"runways": [dark], "center": Vector2.ZERO},
		"VXXX": {"runways": [_rec(3000.0)], "center": Vector2.ZERO}, "VYYY": {"runways": [dark], "center": Vector2.ZERO}}
	var facts := {"VAJJ": {"beacon": null}, "VOSH": {"beacon": {"fpm": 24, "colours": "wg"}},
		"VXXX": {"beacon": {"fpm": 20, "colours": "w"}}}
	var got := {}
	for s in RunwayLights.beacon_sites(aps, {}, facts):
		got[s[0]] = s.slice(2)
	if got.has("VAJJ") or got.has("VYYY") or got.get("VOSH", []) != [24.0, "wg"] or got.get("VXXX", []) != [20.0, "w"]:
		return "beacons as AD 2.15 says (none at VAJJ, VOSH over dark runways, VOSR-like white only): %s" % got
	var b := LightSet.new()
	AirportBeacon.add_beacon(Vector2.ZERO, 30.0, b, 20.0, "w")
	if b.count != 2 or b.spin(0) != 10.0 or b.color(1) != b.color(0):
		return "VABB-like 20 flashes a minute from two lamps: 10 rpm; white only: both white"
	return ""


## Red lights on the AIP's lit obstacles (V11): steady low intensity, flashing from 45 m up, in the stop group, which is on
## at night only; also at an airport with a dark runway (VOSH), with its landing T (V9).
func test_obstacle_lights() -> String:
	var rows := [[500.0, 400.0, 30.0, 0], [900.0, -200.0, 95.0, 1]]
	var s := LightSet.new()
	ObstacleLights.add(rows, s)
	if s.count != 2 or s.pos(0) != Vector3(500, 400, 30) or s.color(0) != RunwayLightLayout.RED or s.color(1) != RunwayLightLayout.RED:
		return "two red lights where the file puts them: %d, %s" % [s.count, s.pos(0)]
	for k in 40:
		var p := ObstacleLights.phase(k * 137.0, k * -59.0)
		if p < 0.0 or p >= 1.0:
			return "a flasher's phase stays in its second: %f" % p
	var nil := {"approach": "none", "papi": "none", "edge_m": 0, "centreline": false, "tdz": false, "threshold": false,
		"end": false}
	var dark := _rec(1128.0, {"lights": nil}, {"lights": nil})
	var facts := {"ldi": {"lit": false, "x": 150.0, "y": 300.0, "est": "'Available'"}}
	var got := []
	for case in [["VOSH", dark, facts], ["VXXX", _rec(3000.0), {}]]:
		for obstacles in [[], rows]:
			var al := AirportLights.new()
			var mats := {}
			for g in RunwayLights.GROUPS:
				mats[g] = null
			var root := al.build(case[0], [case[1]], [], [], {}, _flat, mats, case[2], obstacles)
			got.append([al.counts.get("stop", 0), root.get_node_or_null("landing_t") != null])
			al.release()
			root.free()
	if got[1][0] - got[0][0] != 2 or got[3][0] - got[2][0] != 2:
		return "the obstacle lights join the stop group, lit runway or not: %s" % [got]
	return "" if got[0][1] and got[1][1] and not got[3][1] else "VOSH has its landing T over a dark runway: %s" % [got]


func test_centreline_tdz_wing_bars() -> String:
	var r := AirportLights.describe(_rec(3000.0, {"lights": {"centre_m": 30, "tdz": false, "wing": false}},
		{"lights": {"centre_m": 30, "tdz": true}}, 60.0), ["36"])
	var s := LightSet.new()
	RunwayLightLayout.build(r, _flat, s)
	var cl := []
	var tdz_x := []
	var wing := 0
	for i in s.count:
		var p := s.pos(i)
		if absf(p.x - 0.6) < 0.01 and s.beam(i).y > 0.0:
			cl.append(p.y)
		elif s.color(i) == RunwayLightLayout.WHITE and p.y < 3000.0 and p.y > 2000.0 and absf(p.x) < 15.0 and absf(p.x) > 5.0:
			tdz_x.append(absf(p.x))
		elif s.color(i) == RunwayLightLayout.GREEN and absf(p.x) > 31.0:
			wing += 1
	if cl.size() < 2 or absf(float(cl[1]) - float(cl[0]) - 30.0) > 0.01:
		return "centreline every 30 m (AD 2.14 centre_m)"
	if tdz_x.is_empty() or absf(tdz_x.min() - 11.25) > 0.01:
		return "TDZ lights on end 1 only (AD 2.14), inner barrette at the 60 m runway's marking gauge 11.25 m: %s" % [tdz_x.min() if not tdz_x.is_empty() else "none"]
	for i in s.count:
		if s.color(i) == RunwayLightLayout.WHITE and s.pos(i).y < 1000.0 and absf(s.pos(i).x) < 15.0 and absf(s.pos(i).x) > 5.0:
			return "no TDZ lights on end 0: AD 2.14 says none though it has an ILS"
	if wing != 10:
		return "wing bars only at end 1 (end 0 N/A like VABB 09): %d lights" % wing
	var inner := INF
	for i in s.count:
		if s.color(i) == RunwayLightLayout.GREEN and absf(s.pos(i).x) > 31.0:
			inner = minf(inner, absf(s.pos(i).x))
	if absf(inner - (30.0 + RunwayLightLayout.EDGE_OUT)) > 0.01:
		return "innermost wing-bar light in the edge-light line: %.2f m" % inner
	var none := AirportLights.describe(_rec(2300.0, {"lights": {"centreline": false}}, {"lights": {"centreline": false}}), ["36"])
	return "" if not none.centreline else "AD 2.14 without centreline lights (VAKP, VOBM, VOSR): none"


func test_red_stopway_lights() -> String:
	# VAPO-like: 160 m of stopway before each runway extremity, lit (stopway true on the end it lies beyond)
	var r := AirportLights.describe(_rec(2900.0, {"thr": 160.0, "rex": 160.0, "lights": {"stopway": true}},
		{"thr": 160.0, "rex": 160.0, "lights": {"stopway": true}}), [])
	var s := LightSet.new()
	RunwayLightLayout.stopway(r, 0, _flat, s)
	if s.count < 8:
		return "two red rows and an end row on 160 m of stopway: %d lights" % s.count
	for i in s.count:
		var p := s.pos(i)
		if s.color(i) != RunwayLightLayout.RED or p.y > 160.0 or p.y < -0.1 or s.beam(i).y <= 0.0:
			return "red, on the stopway, seen only rolling toward its end: %s beam %s" % [p, s.beam(i)]
	var plain := AirportLights.describe(_rec(2900.0, {"rex": 160.0}, {"rex": 160.0}), [])
	var s2 := LightSet.new()
	RunwayLightLayout.stopway(plain, 0, _flat, s2)
	return "" if s2.count == 0 else "no stopway lights where AD 2.14 lists none (a blast pad, VOGO)"


func test_aiming_point_at_the_papi_and_light_fittings() -> String:
	var r := _rec(3448.0, {"thr": 483.0, "lights": {"papi_m": 408, "tdz": true, "centre_m": 30}},
		{"thr": 163.0, "lights": {"papi_m": 475, "tdz": false, "centre_m": 30}}, 60.0)
	var lt := RunwayMarkings.lights_from_ils(r, [])
	var u := RunwayMarkings.uniforms(r, lt)
	if absf(u.aim.x - 408.0) > 0.01 or absf(u.aim_b.x - 475.0) > 0.01:
		return "aiming points at the PAPI (VABB 27 408 m, 09 475 m): %s %s" % [u.aim, u.aim_b]
	if u.cl_spacing != 30.0 or u.tdz_lights != Vector2(1, 0):
		return "fittings: centreline every 30 m, TDZ fittings on 27 only: %s %s" % [u.cl_spacing, u.tdz_lights]
	for d in RunwayMarkings.tdz_positions(2965.0, 408.0):
		if absf(d - 408.0) <= 50.0:
			return "no TDZ pair within 50 m of the aiming point (%.0f)" % d
	return ""


func test_landing_t() -> String:
	var rw := _rec(3000.0)
	var site := LandingT.site({"lit": true, "x": 100.0, "y": 1950.0, "heading_true": 90.0}, [rw])
	if site.is_empty() or site[0] != Vector2(100, 1950) or site[1].distance_to(Vector2(1, 0)) > 1e-4:
		return "the T where the AIP places it, landing east: %s" % [site]
	if not LandingT.site({"lit": true}, [rw]).is_empty():
		return "no position in the AIP and none estimated: no T"
	if LandingT.site({"lit": true, "x": 9.0, "y": 8.0, "est": "'near the tower'"}, [rw]).is_empty():
		return "an estimated site is drawn too"
	var bars := LandingT.bars(site[0], site[1])
	if bars[0][0].x <= bars[1][0].x:
		return "the cross bar is at the head (aircraft land along the stem toward it)"
	var s := LightSet.new()
	LandingT.add_lights(site[0], site[1], _flat, s)
	var mi := LandingT.mesh(site[0], site[1], _flat, Vector2.ZERO)
	var n := mi.multimesh.instance_count
	mi.free()
	return "" if s.count == 5 and n == 2 else "outline lights %d, bars %d" % [s.count, n]
