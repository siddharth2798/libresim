extends "res://tests/traffic_fixture.gd"
## Circuit traffic: which airports and runways get it, the taxi lines, and the node (published list, runway busy, option, lesson).


func test_traffic_plan_says_where_there_is_none() -> String:
	if TrafficPlan.type_ok("large_airport") or TrafficPlan.type_ok("heliport") or not TrafficPlan.type_ok("medium_airport"):
		return "airport types"
	var leh := {"airport": "VILH", "length": 2700.0, "width": 45.0, "ends": [{"ident": "07"}, {"ident": "25"}]}
	for id in ["07", "25"]:
		if not TrafficPlan.pick_end([leh], "VILH", id).is_empty():
			return "Leh lands one way and departs the other: no circuit"
	if TrafficPlan.pick_end([RWY], "TEST", "27").is_empty() or not TrafficPlan.pick_end([RWY.merged({"length": 600.0}, true)], "TEST", "27").is_empty():
		return "runway length"
	var w := AtcWorld.blank()
	w.merge({"cloud_cover": 0.3, "cloud_base_ft": 800.0, "wind_kt": 8.0, "vis": 9000.0}, true)
	if not TrafficPlan.weather_ok(w):
		return "few clouds are no ceiling"
	for bad in [{"cloud_cover": 0.8}, {"vis": 4000.0}, {"wind_kt": 30.0}]:
		if TrafficPlan.weather_ok(w.merged(bad, true)):
			return "flies in %s" % [bad]
	var p := CircuitPath.new(1500.0)
	if not TrafficPlan.clear_of_ground(p, func(_x, _y): return 20.0) or TrafficPlan.clear_of_ground(p, func(_x, y): return 250.0 if y > 1200.0 else 0.0):
		return "a hill under downwind means no traffic"
	var lines := _lines()
	if lines.size() != 2:
		return "%d taxi lines" % lines.size()
	for l in lines:
		var out: PackedVector2Array = l.out
		if absf(absf(out[-1].y) - 60.0) > 1.0 or l.enter[-1].y != 0.0 or l.back.size() < 3 or l.back[0].y != 0.0 or l.back[0].x < TrafficPlan.EXIT_X:
			return "holding point 45 m from the runway edge, exit on the runway: %s / %s / %s" % [out, l.enter, l.back]
	var ops := OPS.duplicate(true)  # only the connector at x = 700 left: from 27 it is 800 m from the threshold, so it backtracks
	ops.taxi.edges = ops.taxi.edges.filter(func(q): return not (q[0] == "e" and q[1] == "f") and not (q[0] == "a" and q[1] == "b"))
	var far := TrafficPlan.ground_lines(ops, RWY.merged({"length": 1400.0}, true), RWY.ends[1], [])
	if far.is_empty() or far[0].enter[-1] != Vector2(25.0, 0.0) or TrafficAgent.length(far[0].enter) < 700.0:
		return "backtracks from the only taxiway: %s" % [far]
	ops.taxi.edges = ops.taxi.edges.filter(func(q): return not (q[0] == "c" and q[1] == "e"))
	lines = TrafficPlan.ground_lines(OPS.merged({"taxi": {"nodes": OPS.taxi.nodes, "edges": OPS.taxi.edges.filter(func(q): return q[0] != "c" and q[0] != "e")}}, true),
		RWY, RWY.ends[0], [])  # no way off beyond the threshold: turn round and go back to the first taxiway
	var back: PackedVector2Array = lines[0].back if not lines.is_empty() else PackedVector2Array()
	if back.size() < 6 or back[0].x < TrafficPlan.EXIT_X or back[-1] != lines[0].out[0] or not Array(back).has(lines[0].enter[0]):
		return "lands and backtracks to the way it came: %s" % [back]
	lines = _lines()
	return "" if TrafficPlan.ground_lines(OPS, RWY, RWY.ends[0], [lines[0].out[0]]).size() == 1 else "the player's own stand and its neighbours are kept free"


## The node with a made-up airport: fills up to the preset's number, publishes, stops for the option and in a lesson.
func test_traffic_node_publishes_and_obeys_the_option() -> String:
	var props: Dictionary = Props._p.duplicate(true)
	var training: String = Session.training
	var opt: Variant = UserOptions.get_v("ai_traffic")
	var preset: String = Graphics.preset
	var n := CircuitTraffic.new()
	add_child(n)
	n.set_physics_process(false)
	n.set_process(false)
	var err := _node(n)
	n.free()
	Props._p = props
	Session.training = training
	UserOptions._v["ai_traffic"] = opt
	Graphics.preset = preset
	return err


func _node(n: CircuitTraffic) -> String:
	Props._p.clear()
	Session.training = ""
	UserOptions._v["ai_traffic"] = true
	Graphics.preset = "high"
	var start := {"weather/wind_dir_deg": 90.0, "weather/wind_kt": 6.0, "weather/visibility_m": 20000.0, "weather/time_h": 11.0,
		"fdm/position_enu": Vector3(1430.0, 1700.0, 0.0), "fdm/wow": true, "atc/rwy_busy": true}
	for k in start:
		Props.set_v(k, start[k])
	n.env = AtcWorld.make_env([{"icao": "TEST", "name": "Test", "type": "small_airport", "x": 1700.0, "y": 2000.0}], {}, [RWY], {"TEST": OPS})
	n.update(H)
	if n.site == null or Props.get_b("atc/rwy_busy"):
		return "opens at the airport and takes back a stale busy runway"
	var busy := false
	var most := 0
	for i in int(900.0 / H):
		n.update(H)
		if i < 200:
			OS.delay_msec(2)  # the model loads and the taxi lines are planned in the background
		busy = busy or Props.get_b("atc/rwy_busy")
		most = maxi(most, n.site.field.agents.size())
	var list: Array = Props.get_v("traffic/list", [])
	if most != 3 or n._models.size() != n.site.field.agents.size():
		return "%d aircraft on High (3), %d models" % [most, n._models.size()]
	if not busy or list.is_empty() or list[0].type != "Cessna" or list[0].apt != "TEST":
		return "published: busy %s, %s" % [busy, list]
	for p in [["low", 1], ["medium", 2], ["max", 4]]:
		Graphics.preset = p[0]
		if CircuitTraffic.cap() != p[1]:
			return "%s: %d" % [p[0], CircuitTraffic.cap()]
	UserOptions._v["ai_traffic"] = false
	for i in 40:
		n.update(H)
	if n.site != null or Props.get_b("atc/rwy_busy") or Props.get_v("traffic/list", []) != [] or not n._models.is_empty():
		return "switched off: all gone, runway free"
	UserOptions._v["ai_traffic"] = true
	Graphics.preset = "low"
	for i in 200:
		n.update(H)
		OS.delay_msec(2)
	if n._models.size() != 1:
		return "one on Low, got %d" % n._models.size()
	var a: TrafficAgent = n.site.field.agents[0]
	Props.set_v("replay/active", true)
	n._process(H)
	if n.visible:
		return "hidden in a replay"
	Props.set_v("replay/active", false)
	n._process(H)
	var m: TrafficModel = n._models[a.id]
	var at := FloatingOrigin.to_render_d(n.site.east(a.x, a.y), n.site.north(a.x, a.y), a.up)
	if not n.visible or m.position.distance_to(at) > 0.1:
		return "drawn where it is: %s, %s" % [m.position, at]
	Props.set_v("fdm/position_enu", Vector3(9000.0, 1700.0, 0.0))  # a reset or a loaded flight
	n.update(H)
	if not n._models.is_empty():
		return "a jump starts afresh"
	Session.training = "takeoff"
	return "" if CircuitTraffic.cap() == 0 else "never in a lesson or a challenge"
