extends "res://tests/atc_fixture.gd"
## The tower and the circuit traffic (atc/atc_traffic.gd): hold short for one on final, line up and wait behind one on the
## runway, the landing number, continue approach, a go-around from a runway that stays occupied, traffic information.
## Before ATC A2 the tower lined the player up in front of an aircraft on final and never gave a number.


func _tr(leg: String, eta: float, pos := Vector2(-2000, 0), up := 300.0, id := 1) -> Dictionary:
	return {"id": id, "type": "Cessna", "leg": leg, "eta": eta, "pos": pos, "up": up, "rwy": "27", "apt": "TEST"}


func _at_hold(over := {}) -> Array:
	var c := _ctl()
	var mon := AtcMonitor.new(c)
	var w := _world(118.1, {"rwy_dist": 60.0, "hold_dist": 15.0}.merged(over, true))
	return [c, mon, w, _pump(c, mon, w, 0.0, 1.0)]


func test_atc_traffic_hold_short_then_line_up() -> String:
	var a := _at_hold({"traffic": [_tr("final", 35.0)]})
	var c: AtcController = a[0]
	var w: Dictionary = a[2]
	c.assist = true
	c.request("ready", w, a[3])
	var t := _pump(c, a[1], w, a[3], 6.0)
	var err := _need(_text(c), ["VT-FSM, hold short of runway 27, traffic, Cessna on final.", "You: Holding short of runway 27, VT-FSM"])
	if err != "" or c.s.lineup_ok or _text(c).contains("line up"):
		return err if err != "" else "no line-up clearance with one on final:\n" + _text(c)
	if AtcAssist.next_call(c, w) != "" or not c.next_hint(w).contains("the tower will call you"):
		return "nothing to ask while holding: '%s'" % c.next_hint(w)
	w.traffic = [_tr("rollout", 1e9, Vector2(300, 0), 0.0)]  # it has landed: line up behind it, take off when it is clear
	w.rwy_free = false
	t = _pump(c, a[1], w, t, 2.0)
	if not c.s.lineup_ok or _text(c).count("line up runway 27 and wait") != 1:
		return "line up once it has landed:\n" + _text(c)
	w.merge({"on_runway": true, "aligned": true, "rwy_dist": 0.0}, true)
	t = _pump(c, a[1], w, t, 10.0)
	if c.s.state != "lined_up" or c.s.cleared_takeoff:
		return "waits on the runway while it is occupied: %s %s" % [c.s.state, c.s.cleared_takeoff]
	w.rwy_free = true
	t = _pump(c, a[1], w, t, 2.0)
	if not c.s.cleared_takeoff or _text(c).count("cleared for takeoff.") != 1:
		return "cleared when the runway is free:\n" + _text(c)
	return _clean(c)


func test_atc_traffic_hold_position_on_the_runway() -> String:
	var c := _ctl()
	var mon := AtcMonitor.new(c)
	var w := _world(118.1, {"on_runway": true, "aligned": true, "rwy_dist": 0.0, "rwy_free": false, "traffic": [_tr("takeoff", 1e9)]})
	var t := _pump(c, mon, w, 0.0, 1.0)
	c.request("ready", w, t)
	t = _pump(c, mon, w, t, 5.0)
	if not _text(c).contains("VT-FSM, hold position, traffic, Cessna departing.") or c.s.cleared_takeoff:
		return "hold position behind a departing one:\n" + _text(c)
	w.rwy_free = true
	w.traffic = [_tr("upwind", 300.0)]
	t = _pump(c, mon, w, t, 2.0)
	if not c.s.cleared_takeoff:
		return "cleared once it is airborne:\n" + _text(c)
	return _clean(c)


func test_atc_traffic_landing_number_and_go_around() -> String:
	var c := _ctl()
	var mon := AtcMonitor.new(c)
	var w := _air_world(123.5, {"traffic": [_tr("downwind", 150.0, Vector2(4000, 4000)), _tr("upwind", 900.0, Vector2(4000, 4000), 300.0, 2)]}, "twr")
	var t := _pump(c, mon, w, 0.0, 1.0)
	c.request("inbound", w, t)
	t = _pump(c, mon, w, t, 2.0)
	if not _text(c).contains("join left-hand downwind runway 27, number 2, traffic, Cessna on downwind, report final."):
		return "joining instruction with the number:\n" + _text(c)
	w.merge({"appr": {"ident": "27", "along": -5000.0, "cross": 10.0, "tail_kt": 0.0}, "traffic": [_tr("final", 30.0, Vector2(4000, 4000))]}, true)
	c.request("final", w, t)
	t = _pump(c, mon, w, t, 3.0)
	if not _text(c).contains("continue approach runway 27, number 2, traffic, Cessna on final.") or c.s.cleared_land or c.s.state != "final":
		return "number two on final:\n" + _text(c)
	w.merge({"traffic": [_tr("rollout", 1e9, Vector2(4000, 4000))], "rwy_free": false}, true)
	t = _pump(c, mon, w, t, 3.0)
	if c.s.cleared_land:
		return "not cleared onto an occupied runway"
	w.merge({"agl": 55.0, "vs": -3.0, "appr": {"ident": "27", "along": -900.0, "cross": 10.0, "tail_kt": 0.0}}, true)
	t = _pump(c, mon, w, t, 3.0)
	if _text(c).count("go around, I say again, go around, runway 27 is occupied") != 1 or c.s.state != "inbound" or _count(c, "advisory") != 0:
		return "sent around once at 200 ft, no advisory on top (%s):\n%s" % [c.s.state, _text(c)]
	w.merge({"agl": 300.0, "vs": 0.0, "traffic": [], "rwy_free": true, "appr": {"ident": "27", "along": -4000.0, "cross": 10.0, "tail_kt": 0.0}}, true)
	c.request("final", w, t)
	t = _pump(c, mon, w, t, 2.0)
	if not c.s.cleared_land:
		return "the next approach is cleared:\n" + _text(c)
	return _clean(c)


func test_atc_traffic_information_once() -> String:
	var c := _ctl()
	var mon := AtcMonitor.new(c)
	var w := _air_world(118.1, {"up": 700.0, "hdg": 0.0, "traffic": [_tr("downwind", 200.0, Vector2(-10000, 800), 600.0)]})
	var t := _pump(c, mon, w, 0.0, 60.0)
	if _text(c).count("VT-FSM, traffic, 3 o'clock, 1 mile, Cessna on downwind.") != 1 or not _text(c).contains("You: Looking out, VT-FSM"):
		return "said once:\n" + _text(c)
	t = _pump(c, mon, w, t, 70.0)
	if _text(c).count("3 o'clock") != 2:
		return "again after two minutes:\n" + _text(c)
	for over in [{"up": 1500.0}, {"wow": true}, {"com1_mhz": 121.9}, {"traffic": [_tr("taxi_in", 1e9, Vector2(-10000, 800), 600.0)]}]:
		c = _ctl()
		mon = AtcMonitor.new(c)
		_pump(c, mon, w.merged(over, true), 0.0, 5.0)
		if _text(c).contains("o'clock"):
			return "no traffic information with %s" % [over]
	c = _ctl()
	mon = AtcMonitor.new(c)
	mon.silent = true
	_pump(c, mon, w, 0.0, 5.0)
	if _text(c) != "":
		return "silent in a lesson"
	return ""


func test_atc_traffic_none_changes_nothing() -> String:
	var a := _at_hold()
	var c: AtcController = a[0]
	c.request("ready", a[2], a[3])
	_pump(c, a[1], a[2], a[3], 2.0)
	if not c.s.lineup_ok:
		return "line up and wait as before:\n" + _text(c)
	var l := [_tr("final", 30.0), _tr("final", 30.0).merged({"rwy": "09"}, true)]
	if AtcTraffic.hold_for({"traffic": [l[1]]}, "27") != {} or AtcTraffic.hold_for({"traffic": l}, "27") != l[0]:
		return "only traffic for the player's runway holds the player"
	return "" if AtcTraffic.seq_text(_air_world(118.1), "27") == "" else "number one: nothing said"
