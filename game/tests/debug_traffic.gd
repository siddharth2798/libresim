extends Node
## Debug: the circuit traffic with the real data (world/traffic/), headless.
##   godot --headless --audio-driver Dummy --path game res://tests/debug_traffic.tscn -- --airport=VAPO --runway=10 [--dur=300] [--preset=high]
## 1. survey: for every airport what TrafficPlan says (runway, taxi lines, ground under the circuit) or why there is none;
## 2. the flight scene at --airport for --dur seconds of traffic time (stepped fast): phases seen, the published list, the cost
##    of a tick and of drawing (CPU only: the dummy renderer draws nothing).

var dur := 300.0
var icao_why := ""  # --why=1: the ways off the runway too


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--dur="): dur = float(a.substr(6))
		elif a.begins_with("--why="): icao_why = a.substr(6)
		elif a.begins_with("--preset="): Graphics.preset = a.substr(9)
	var f: Node = load("res://world/flight.tscn").instantiate()
	add_child(f)
	await get_tree().create_timer(4.0).timeout
	var n: CircuitTraffic = f.get_node_or_null("CircuitTraffic")
	if n == null:
		print("no traffic node (lesson, or no model)")
		get_tree().quit()
		return
	_survey(n)
	n.set_physics_process(false)
	await _run(n)
	get_tree().quit()


func _survey(n: CircuitTraffic) -> void:
	for a in n.env.airports:
		var icao := str(a.icao) if str(a.get("icao", "")) != "" else str(a.ident)
		if not n.env.has_rwy.has(icao):
			continue
		if not TrafficPlan.type_ok(str(a.type)):
			print("SURVEY %s none: %s" % [icao, a.type])
			continue
		for r in n.env.runways.filter(func(q): return q.airport == icao):
			for e in r.ends:
				var pick := TrafficPlan.pick_end([r], icao, str(e.ident))
				if pick.is_empty():
					print("SURVEY %s %s none: one-way or %.0f m" % [icao, e.ident, r.length])
					continue
				_why(n.env.ops.get(icao, {}), r, e)
				var s := TrafficSite.new()
				s.open(icao, pick, n.env.ops.get(icao, {}), Vector2.ZERO, n.terrain)
				var clear := TrafficPlan.clear_of_ground(s.field.path, s.height)
				s.close()
				print("SURVEY %s %s %s, %d taxi lines, %.0f m" % [icao, e.ident, "ok" if clear else "none: high ground", s.lines.size(), r.length])


## Where the taxi route of the first general aviation stands ends, in the runway frame.
func _why(a: Dictionary, r: Dictionary, e: Dictionary) -> void:
	var st: Array = GroundChoice.offered(a.get("stands", []), "ga")
	print("  %s: %d stands, %d taxi nodes" % [e.ident, st.size(), a.get("taxi", {}).get("nodes", {}).size()])
	for q in st.slice(0, 3):
		var pts := TrafficPlan._route(a.get("taxi", {}), e, Vector2(q.x, q.y), Vector2(e.x, e.y))
		var ex := []
		for id in a.taxi.nodes:
			var z := TrafficPlan.to_frame(e, float(a.taxi.nodes[id][0]), float(a.taxi.nodes[id][1]))
			if absf(z.y) < 75.0 and z.x > 600.0:
				var back := TrafficPlan._route(a.taxi, e, Vector2(a.taxi.nodes[id][0], a.taxi.nodes[id][1]), Vector2(q.x, q.y))
				ex.append([z.round(), Array(back).map(func(w): return w.round())])
		ex.sort_custom(func(m, n): return m[0].x < n[0].x)
		if icao_why != "":
			for x in ex.slice(0, 10):
				print("      exit %s" % [x])
		print("    from %s: %d points, last %s" % [TrafficPlan.to_frame(e, q.x, q.y).round(), pts.size(), Array(pts.slice(-4)).map(func(z): return z.round())])


func _run(n: CircuitTraffic) -> void:
	var h := 1.0 / CircuitTraffic.TICK_HZ
	var ticks := PackedFloat64Array()
	var draws := PackedFloat64Array()
	var seen := {}
	var busy := 0
	var most := 0
	for i in int(dur / h):
		var t0 := Time.get_ticks_usec()
		n.update(h)
		var t1 := Time.get_ticks_usec()
		n._process(h)
		ticks.append(t1 - t0)
		draws.append(Time.get_ticks_usec() - t1)
		busy += int(Props.get_b("atc/rwy_busy"))
		if n.site != null:
			most = maxi(most, n.site.field.agents.size())
			for a in n.site.field.agents:
				var step := Vector3(a.x - a.px, a.y - a.py, a.up - a.pup).length()
				var agl: float = a.up - n.site.height(a.x, a.y)
				if (step > (maxf(a.v, 5.0) + 20.0) * h or agl < -0.05 or a.airborne() and agl < 60.0 and absf(a.y) > 300.0) and i * h - float(seen.get("bad", -99.0)) > 10.0:
					seen.bad = i * h
					print("BAD t %.0f #%d %s moved %.2f m, %.1f m above ground, x %.0f y %.0f" % [i * h, a.id, a.path_leg(n.site.field), step, agl, a.x, a.y])
				for b in n.site.field.agents:
					var d := Vector3(a.x - b.x, a.y - b.y, 5.0 * (a.up - b.up)).length()
					if b.id < a.id and d < 25.0 and not "parked" in [a.phase, b.phase] and i * h - float(seen.get("bad", -99.0)) > 10.0:
						seen.bad = i * h
						print("BAD t %.0f #%d %s and #%d %s %.0f m apart" % [i * h, a.id, a.phase, b.id, b.phase, d])
				var key := "%d %s" % [a.id, a.path_leg(n.site.field)]
				if not seen.has(key):
					seen[key] = snappedf(i * h, 1.0)
					var clear: float = a.up - n.site.height(a.x, a.y)
					print("t %5.0f  #%s  x %.0f y %.0f up %.0f (%.1f m above ground)" % [i * h, key, a.x, a.y, a.up, clear])
		if i % 20 == 0:
			await get_tree().process_frame
	print("site %s, most %d aircraft, runway busy %.0f %% of the time" % [n.site.icao + " " + n.site.field.ident if n.site != null else "none", most, 100.0 * busy * h / dur])
	if n.site != null:
		var f := n.site.field
		print("state: ready %s closed %s emergency %s, %d lines, out_up %.0f, model %s, cross_ok %s other_runway %s open %s, player x %.0f y %.0f, wind %.0f/%.0f vis %.0f cloud %.1f %.0f" % [n.site.ready(), f.closed, f.emergency, n.site.lines.size(),
			f.out_up, n._scene != null, n.site.cross_ok(n._w), n.site.other_runway(n._w), n._open(), f.p_x, f.p_y, n._w.wind_dir, n._w.wind_kt, n._w.vis, n._w.cloud_cover, n._w.cloud_base_ft])
	print("list %s" % [Props.get_v("traffic/list", [])])
	for p in [["tick", ticks], ["draw", draws]]:
		var v: PackedFloat64Array = p[1]
		var sum := 0.0
		for x in v:
			sum += x
		v.sort()
		print("%s: mean %.1f us, median %.1f, 99 %% %.1f, worst %.1f" % [p[0], sum / v.size(), v[v.size() / 2], v[int(v.size() * 0.99)], v[-1]])
