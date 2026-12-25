extends "res://tests/traffic_fixture.gd"
## Circuit traffic (world/traffic/, docs/ATC.md "Traffic"): the shape of the circuit, whole flights from stand to stand, one
## on the runway at a time, room for the player on the ground, on the runway and in the air, emergencies.
## Before ATC A2 there was no traffic and nothing ever set atc/rwy_busy. Where there is none, and the node: test_traffic_node.gd.


func test_traffic_circuit_is_a_closed_left_hand_loop() -> String:
	for run in [800.0, 1500.0, 3400.0]:
		var p := CircuitPath.new(run)
		for ext in [0.0, 1200.0]:
			var last := Vector2.ZERO
			var s := 0.0
			while s <= p.total(ext):
				p.at(s, ext)
				var q := Vector2(p.x, p.y)
				var gap := q.distance_to(last)
				if s > 0.0 and gap > 5.1 and not (absf(s - p.s_base) < 5.1 and gap < ext + 5.1):  # the stretch is flown at s_base
					return "jump of %.1f m at s %.0f (runway %.0f)" % [gap, s, run]
				if q.y < -0.5 or q.y > CircuitPath.ABEAM + 0.5:
					return "left of the runway only: y %.0f at s %.0f" % [q.y, s]
				last = q
				s += 5.0
			if last.length() > 6.0:
				return "ends at the threshold, got %s" % last
		var legs := []
		for s in range(0, int(p.total()), 50):
			if legs.is_empty() or legs[-1] != p.leg(s):
				legs.append(p.leg(s))
		if legs != ["upwind", "crosswind", "downwind", "base", "final"]:
			return "legs: %s" % [legs]
		if p.approach_height(p.s_down, 0.0) != CircuitPath.HEIGHT or p.approach_height(p.total(), 0.0) < 12.0 or p.approach_height(p.total(), 0.0) > 25.0:
			return "1000 ft on downwind, about 60 ft over the threshold"
	return ""


func test_traffic_flies_from_stand_to_stand() -> String:
	var f := _field()
	var a := _parked(f, 0, 1.0)
	a.laps = 2
	var seen := ["parked"]
	var t := 0.0
	var top := 0.0
	var busy := false
	while t < 1500.0 and not (seen.size() > 3 and a.phase == "parked"):
		var was := Vector3(a.x, a.y, a.up)
		f.step(H)
		t += H
		var d := Vector3(a.x, a.y, a.up).distance_to(was)
		if d > (maxf(a.v, 5.0) + 8.0) * H:
			return "%s: moved %.2f m in one tick at %.1f m/s (t %.0f, x %.0f y %.0f)" % [a.phase, d, a.v, t, a.x, a.y]
		top = maxf(top, a.up)
		busy = busy or f.busy()
		if absf(a.bank) > 0.55 or absf(a.pitch) > 0.2:
			return "bank %.2f pitch %.2f" % [a.bank, a.pitch]
		if seen[-1] != a.phase:
			seen.append(a.phase)
	var want := ["parked", "taxi_out", "hold", "lineup", "takeoff", "circuit", "takeoff", "circuit", "rollout", "taxi_in", "parked"]
	if seen != want:
		return "phases %s after %.0f s" % [seen, t]
	if not busy or absf(top - CircuitPath.HEIGHT) > 1.0:
		return "runway busy %s, highest %.0f m" % [busy, top]
	return "" if Vector2(a.x, a.y).distance_to(a.out[0]) < 1.0 else "parked at %.0f, %.0f, not on its stand" % [a.x, a.y]


func test_traffic_keeps_apart_for_two_hours() -> String:
	var f := _field()
	_parked(f, 0, 5.0)
	_parked(f, 1, 40.0)
	_flying(f, f.path.s_cross + 100.0)
	_flying(f, f.path.s_base - 700.0)
	for a in f.agents:
		a.laps = 3
	f.agents[2].back = _lines()[0].back
	var landings := 0
	var arounds := 0
	for i in int(7200.0 / H):
		var was := f.agents.map(func(a): return [a.phase, a.going_around])
		f.step(H)
		var on := 0
		for j in f.agents.size():
			var a := f.agents[j]
			on += int(a.on_runway())
			landings += int(was[j][0] == "circuit" and a.phase in ["takeoff", "rollout"])
			arounds += int(a.going_around and not was[j][1])
			for k in j:
				var b := f.agents[k]
				var d := Vector3(a.x - b.x, a.y - b.y, (a.up - b.up) * 5.0).length()
				if d < 25.0 and not (a.phase in ["parked", "leave"] or b.phase in ["parked", "leave"]):
					return "%s and %s are %.0f m apart at t %.0f" % [a.phase, b.phase, d, i * H]
		var left := f.agents.filter(func(a): return a.phase == "leave")
		if not left.is_empty():  # its circuits are done and it had nowhere to stop: a new one joins, as in the game
			f.agents.erase(left[0])
			_flying(f, f.path.s_cross + 100.0).laps = 3
		if on > 1:
			return "%d on the runway at t %.0f: %s" % [on, i * H, f.agents.map(func(a): return a.phase)]
	if landings < 20:
		return "only %d landings in two hours" % landings
	return "" if arounds < landings / 3 else "%d go-arounds for %d landings" % [arounds, landings]


func test_traffic_leaves_the_runway_to_the_player() -> String:
	# on the runway: the one at the holding point waits, the one on final goes around on the dead side, never below 3 m
	var f := _field()
	var g := _parked(f, 0, 0.0)
	var a := _flying(f, f.path.s_final + 200.0)
	f.on = true
	f.p_x = 40.0
	var side := 0.0
	var low := 1e9
	for i in int(240.0 / H):
		f.step(H)
		side = minf(side, a.y)
		if a.phase == "circuit" and a.x > -200.0 and a.x < 1500.0 and absf(a.y) < 200.0:
			low = minf(low, a.up)
		if g.on_runway() or a.on_runway():
			return "%s with the player on the runway" % ("entered" if g.on_runway() else "landed")
	if g.phase != "hold" or low < 15.0 or side > -100.0:
		return "waits at the hold (%s), goes around (lowest %.0f m, furthest right %.0f m)" % [g.phase, low, side]
	# on short final behind nobody: the one on downwind extends, the one at the hold stays
	f = _field()
	g = _parked(f, 0, 0.0)
	g.phase = "hold"
	a = _flying(f, f.path.s_base - 100.0)
	f.on = true
	f.p_wow = false
	f.p_x = -1800.0
	f.p_up = 120.0
	f.p_gs = 33.0
	for i in int(50.0 / H):
		f.p_x += 33.0 * H
		f.p_up = maxf(f.p_up - 2.5 * H, 5.0)
		f.step(H)
	if a.ext < 500.0 or g.phase != "hold" or a.path_leg(f) != "downwind":
		return "player on final: extended %.0f m on %s, the other %s" % [a.ext, a.path_leg(f), g.phase]
	# cleared to line up: nobody enters
	f = _field()
	g = _parked(f, 0, 0.0)
	g.phase = "hold"
	f.on = true
	f.p_y = -80.0
	f.p_claim = true
	f.step(H)
	if g.phase != "hold":
		return "entered in front of a player with a line-up clearance"
	f.p_claim = false
	f.step(H)
	return "" if g.phase == "lineup" else "goes when the runway is free (%s)" % g.phase


## The player is on the runway while one lines up (a restart, or in without a clearance): it goes back to the hold. It used
## to wait for the player for ever, so the runway stayed occupied and the take-off clearance never came.
func test_traffic_lining_up_goes_back_for_a_player_on_the_runway() -> String:
	for part in [1.0, 60.0]:  # just off the hold, and lined up
		for p_x in [400.0, 30.0]:  # down the runway, and right where it lines up
			var f := _field()
			var g := _parked(f, 0, 0.0)
			g.phase = "hold"
			g.x = g.enter[0].x
			g.y = g.enter[0].y
			f.step(H)
			f.on = true
			f.p_y = -400.0
			f.p_x = p_x
			var t := 0.0
			while t < part and g.phase == "lineup" and TrafficAgent.length(g.enter) - g.s > 0.1:
				f.step(H)
				t += H
			f.p_y = 0.0
			t = 0.0
			while t < 90.0 and f.busy():
				var was := Vector2(g.x, g.y)
				f.step(H)
				t += H
				if Vector2(g.x, g.y).distance_to(was) > 9.0 * H:
					return "jumped %.1f m" % Vector2(g.x, g.y).distance_to(was)
			for i in int(20.0 / H):
				f.step(H)
			if f.busy() or g.phase != "hold" or Vector2(g.x, g.y).distance_to(g.enter[0]) > 1.0:
				return "player at %.0f m, after %.0f s: %s at %.0f, %.0f, runway busy %s" % [p_x, t, g.phase, g.x, g.y, f.busy()]
			f.p_x = 5000.0
			f.step(H)
			if g.phase != "lineup":
				return "goes when the player has left (%s)" % g.phase
	return ""


func test_traffic_passes_the_player_in_the_air_and_on_the_taxiway() -> String:
	var f := _field()
	var a := _flying(f, f.path.s_down + 200.0)
	f.on = true
	f.p_wow = false
	f.p_up = CircuitPath.HEIGHT
	f.p_y = CircuitPath.ABEAM
	f.p_x = a.x - 2600.0
	f.p_gs = 45.0
	f.p_th = 0.0
	for i in int(30.0 / H):  # head-on at circuit height
		f.p_x += 45.0 * H
		f.step(H)
		if absf(a.x - f.p_x) < 60.0 and absf(a.up - f.p_up) < 30.0:
			return "met the player at %.0f m vertically" % absf(a.up - f.p_up)
	# taxiing: stops behind a parked player, moves over for one coming the other way
	f = _field()
	a = _parked(f, 0, 0.0)
	f.on = true
	f.p_x = a.out[2].x - 200.0
	f.p_y = a.out[2].y
	f.p_th = PI
	for i in int(90.0 / H):
		f.step(H)
	var gap := Vector2(a.x - f.p_x, a.y - f.p_y).length()
	if a.phase != "taxi_out" or gap < 15.0 or gap > 60.0 or a.v > 0.1:
		return "waits behind a player on the taxiway: %s, %.0f m, %.1f m/s" % [a.phase, gap, a.v]
	f = _field()
	a = _parked(f, 0, 0.0)
	f.on = true
	f.p_x = a.out[2].x - 330.0
	f.p_y = a.out[2].y
	f.p_th = 0.0
	f.p_gs = 5.0
	var least := 1e9
	for i in int(120.0 / H):
		f.p_x += 5.0 * H
		f.step(H)
		least = minf(least, Vector2(a.x - f.p_x, a.y - f.p_y).length())
	return "" if least > f.p_half + 6.0 else "a player taxiing the other way was passed at %.1f m" % least


func test_traffic_clears_the_field_for_an_emergency() -> String:
	var f := _field()
	var g := _parked(f, 0, 1.0)
	var a := _flying(f, f.path.s_down + 300.0)
	var b := _flying(f, f.path.s_final + 100.0)
	f.emergency = true
	for i in int(200.0 / H):
		f.step(H)
		if b.on_runway() or a.on_runway():
			return "nobody lands during an emergency"
	if g.phase != "parked" or a.phase != "leave" or b.phase != "leave" or absf(a.x) < 4000.0:
		return "ground %s, circuit %s (x %.0f) and %s" % [g.phase, a.phase, a.x, b.phase]
	return ""


## Backtracking holds the runway for a minute or more: not while the player flies low near the field. And nobody leaves a
## stand while one on its last circuit is coming in to stop (it would find the taxiway taken and fly away).
func test_traffic_does_not_block_the_runway_for_a_player_nearby() -> String:
	for near in [false, true]:
		var f := _field()
		var g := _parked(f, 0, 0.0)
		g.phase = "hold"
		g.enter = PackedVector2Array([Vector2(700, -60), Vector2(700, -5), Vector2(60, -5), Vector2(25, 0)])
		f.on = near
		f.p_wow = false
		f.p_up = 400.0
		f.p_x = 3000.0
		f.p_y = 5000.0
		f.step(H)
		if (g.phase == "lineup") == near:
			return "backtrack to line up, player near %s: %s" % [near, g.phase]
		f.agents.clear()
		var a := _flying(f, f.path.total() + CircuitPath.TOUCH_X - 60.0)
		a.laps = 1
		a.up = 4.0
		a.back = TrafficPlan._same_way(_lines()[0].out, PackedVector2Array([Vector2(300, -60), Vector2(300, 0), Vector2(325, 0)]), 1500.0)
		if not a.backtracks():
			return "that way home turns round on the runway: %s" % [a.back]
		for i in 300:
			f.step(H)
			if a.phase != "circuit":
				break
		if a.phase != ("takeoff" if near else "rollout"):
			return "last landing, player near %s: %s" % [near, a.phase]
	var f2 := _field()
	var p := _parked(f2, 0, 0.0)
	var b := _flying(f2, f2.path.s_base - 500.0)
	b.laps = 1
	b.back = _lines()[1].back
	f2.step(H)
	if p.phase != "parked":
		return "stays on the stand while one comes in to stop"
	b.laps = 3
	f2.step(H)
	return "" if p.phase == "taxi_out" else "goes when the other one stays in the circuit"


func test_traffic_joins_from_outside() -> String:
	for taken in [false, true]:  # with one already on downwind where it would come in, it goes on above the circuit
		var f := _field()
		var a := _flying(f, 0.0)
		a.phase = "join"
		a.up = f.out_up
		f.path.join(0.0)
		a.x = f.path.x
		a.y = f.path.y
		if a.y < 7000.0 or a.eta(f.path) < 1e8:
			return "starts far out (y %.0f), not in the landing order" % a.y
		var t := 0.0
		while a.phase == "join" and t < 400.0:
			var was := Vector2(a.x, a.y)
			f.step(H)
			t += H
			if Vector2(a.x, a.y).distance_to(was) > 45.0 * H:
				return "jump of %.1f m" % Vector2(a.x, a.y).distance_to(was)
			if taken and f.agents.size() == 1 and a.s > CircuitPath.JOIN_M + 500.0:
				_flying(f, f.path.s_down + 500.0)
		var was2 := Vector2(a.x, a.y)
		f.step(H)
		if Vector2(a.x, a.y).distance_to(was2) > 45.0 * H or absf(a.y - CircuitPath.ABEAM) > 5.0:
			return "onto downwind without a jump: %s -> %.0f, %.0f" % [was2, a.x, a.y]
		if a.phase != ("leave" if taken else "circuit") or absf(a.up - f.out_up) > 5.0:
			return "%s at %.0f m (taken: %s)" % [a.phase, a.up, taken]
	return ""


