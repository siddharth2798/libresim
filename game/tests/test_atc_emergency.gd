extends "res://tests/atc_fixture.gd"
## Distress and urgency (F-13; atc/atc_emergency.gd, atc_squawk.gd, atc_trouble.gd): MAYDAY and PAN PAN calls and replies,
## silence for distress only, cancelling, the 7700 / 7600 / 7500 codes, and where the radio offers the calls.
## Fake world: atc_fixture.gd. Before F-13 none of these calls or codes had any effect.

const ENGINE_OUT := {"level": "mayday", "nature": "engine failure"}


func _hooks() -> Dictionary:
	var h := super()
	h.squawk = func(code: String) -> void: _calls.append("squawk " + code)
	return h


func test_emergency_mayday_exchange() -> String:
	var c := _ctl()
	var mon := AtcMonitor.new(c)
	var w := _air_world(127.9, {"xpdr": "4521", "trouble": ENGINE_OUT, "pob": 2, "endurance_h": 1.55, "hdg": 90.0})
	var t := _pump(c, mon, w, 0.0, 1.0)
	c.request("mayday", w, t)
	t = _pump(c, mon, w, t, 3.0)
	var err := _need(_text(c), ["You: MAYDAY, MAYDAY, MAYDAY, Test Approach, VT-FSM, Cessna 172, engine failure, making a forced landing, 6 miles west of the field, 2300 feet, heading 0",
		", 2 persons on board, endurance 1 hour 30 minutes", "Test Approach: VT-FSM, Test Approach, roger MAYDAY, squawk 7700. Test is 6 miles east of you, runway 27 is available and kept clear",
		"You have priority", "You: Runway 27, squawk 7700, VT-FSM", "All stations, Test Approach, stop transmitting, MAYDAY."])
	if err != "":
		return err
	if c.s.emergency != "mayday" or c.s.state != "inbound" or c.s.runway != "27":
		return "after MAYDAY: %s %s %s" % [c.s.emergency, c.s.state, c.s.runway]
	if _text(c).contains("contact Test Tower"):
		return "an aircraft in distress is not sent to another frequency:\n" + _text(c)
	# near the runway: cleared to land without another call, on the same frequency
	w.appr = {"ident": "27", "along": -6000.0, "cross": 40.0, "tail_kt": -8.0}
	t = _pump(c, mon, w, t, 2.0)
	if not c.s.cleared_land or c.s.state != "final" or _text(c).count("Test Approach: VT-FSM, wind 270 degrees 8 knots, runway 27, cleared to land.") != 1:
		return "cleared to land by the unit it talks to:\n" + _text(c)
	return _clean(c)


func test_emergency_mayday_within_glide_goes_to_the_field_and_fuel_has_its_own_word() -> String:
	var c := _ctl()
	var w := _air_world(118.1, {"trouble": ENGINE_OUT, "apt_dist": 3000.0, "agl": 600.0})
	c.request("mayday", w, 0.0)
	c.update(10.0)
	if not _text(c).contains("engine failure, landing at Test"):
		return "3 km from the field at 600 m: it is within reach\n" + _text(c)
	c = _ctl()
	w.trouble = {"level": "mayday", "nature": "fuel below final reserve"}
	c.request("mayday", w, 0.0)
	c.update(10.0)
	return _need(_text(c), ["MAYDAY, MAYDAY, MAYDAY FUEL, Test Tower"])


func test_emergency_pan_has_priority_but_no_silence() -> String:
	var c := _ctl()
	var mon := AtcMonitor.new(c)
	var w := _air_world(118.1, {"xpdr": "4521", "trouble": {"level": "pan", "nature": "fuel leak"}})
	var t := _pump(c, mon, w, 0.0, 1.0)
	c.request("pan", w, t)
	t = _pump(c, mon, w, t, 3.0)
	var err := _need(_text(c), ["You: PAN PAN, PAN PAN, PAN PAN, Test Tower, VT-FSM, Cessna 172, fuel leak, landing at Test", "roger PAN PAN", "You have priority, report your intentions."])
	if err != "":
		return err
	if _text(c).contains("stop transmitting") or _text(c).contains("7700"):
		return "urgency imposes no silence and keeps its code:\n" + _text(c)
	if c.s.emergency != "pan" or c.s.state != "enroute":
		return "PAN leaves the flight to the pilot: %s %s" % [c.s.emergency, c.s.state]
	return _clean(c)


func test_emergency_cancel_ends_the_distress_traffic() -> String:
	for id in ["mayday", "pan"]:
		var c := _ctl()
		c.assist = true
		var mon := AtcMonitor.new(c)
		var w := _air_world(118.1, {"xpdr": "4521"})
		var t := _pump(c, mon, w, 0.0, 1.0)
		c.request(id, w, t)
		t = _pump(c, mon, w, t, 3.0)
		if id == "mayday":
			if not _calls.has("squawk 7700"):
				return "assist dials 7700 for you: %s" % [_calls]
			w.xpdr = "7700"
		t = _pump(c, mon, w, t, 8.0)
		var last: Dictionary = c.actions(w)[-1]
		if last.id != "cancel_emergency" or c.actions(w).size() > 4:
			return "a declared emergency can be cancelled from the list: %s" % [_ids(c.actions(w))]
		c.request("cancel_emergency", w, t)
		t = _pump(c, mon, w, t, 3.0)
		if c.s.emergency != "" or not _text(c).contains("cancel %s, operations normal" % ("MAYDAY" if id == "mayday" else "PAN PAN")):
			return "%s not cancelled:\n%s" % [id, _text(c)]
		if _text(c).contains("distress traffic ended") != (id == "mayday"):
			return "\"distress traffic ended\" belongs to distress (%s):\n%s" % [id, _text(c)]
		if id == "mayday" and _calls[-1] != "squawk " + str(c.s.squawk):
			return "back to the assigned code: %s" % [_calls]
		t = _pump(c, mon, w, t, 12.0)  # the pilot leaves 7700 on: it was dealt with
		if c.s.emergency != "" or _text(c).contains("7700 observed"):
			return "a cancelled emergency is not asked about again:\n" + _text(c)
		if _clean(c) != "":
			return _clean(c)
	return ""


func test_emergency_squawk_7700_is_acknowledged_once() -> String:
	var c := _ctl()
	var mon := AtcMonitor.new(c)
	var w := _air_world(118.1, {"xpdr": "4521"})
	var t := _pump(c, mon, w, 0.0, 6.0)
	w.xpdr = "7500"  # turning the digits past another special code
	t = _pump(c, mon, w, t, 2.0)
	w.xpdr = "7700"
	t = _pump(c, mon, w, t, 3.0)
	if c.s.emergency != "" or c.log.size() != 0:
		return "a code counts after 5 s: %s\n%s" % [c.s.emergency, _text(c)]
	t = _pump(c, mon, w, t, 30.0)
	if c.s.emergency != "7700" or _text(c).count("squawk 7700 observed, emergency acknowledged") != 1 or not _text(c).contains("report the nature of the emergency"):
		return "7700 acknowledged once:\n" + _text(c)
	w.xpdr = "4521"
	t = _pump(c, mon, w, t, 8.0)
	if c.s.emergency != "" or not _text(c).contains("squawk 4521 observed, emergency cancelled"):
		return "back to the assigned code:\n" + _text(c)
	# nobody on the frequency: the code is seen all the same, and the radio says who to call
	c = _ctl()
	mon = AtcMonitor.new(c)
	w = _air_world(119.0, {"xpdr": "7700"})
	t = _pump(c, mon, w, 0.0, 7.0)
	return _need(_text(c), ["Your 7700 has been seen. Nobody is on this frequency: Test Tower is on 118.1"])


func test_emergency_squawk_7500_is_one_plain_question() -> String:
	var c := _ctl()
	var mon := AtcMonitor.new(c)
	var w := _air_world(118.1, {"xpdr": "7500"})
	var t := _pump(c, mon, w, 0.0, 120.0)
	if c.s.emergency != "7500" or c.log.size() != 1 or c.log[0].text != "VT-FSM, confirm squawk 7500.":
		return "one neutral question, no reply is confirmation:\n" + _text(c)
	if AtcEmergency.hint(c, w) != "" or _ids(c.actions(w)).has("mayday"):
		return "the screen does not mention it: '%s' %s" % [AtcEmergency.hint(c, w), _ids(c.actions(w))]
	c.request("affirm", w, t)
	t = _pump(c, mon, w, t, 2.0)
	if c.log.size() != 3 or c.log[-1].text != "VT-FSM, roger." or _ids(AtcEmergency.page(c, w)).has("affirm"):
		return "the answer is taken once:\n" + _text(c)
	w.xpdr = "4521"
	t = _pump(c, mon, w, t, 8.0)
	return "" if c.s.emergency == "" and c.log.size() == 3 else "leaving 7500 is not commented:\n" + _text(c)


func test_emergency_squawk_7600_light_signals_with_a_dead_radio() -> String:
	var c := _ctl()
	var mon := AtcMonitor.new(c)
	var w := _air_world(118.1, {"xpdr": "7600", "com1_ok": false, "com1_why": "failed", "rwy_free": false})
	var t := _pump(c, mon, w, 0.0, 7.0)
	if c.s.emergency != "7600" or not _text(c).contains("steady green light clears you to land"):
		return "7600 seen, lost communications:\n" + _text(c)
	w.appr = {"ident": "27", "along": -3000.0, "cross": 10.0, "tail_kt": -8.0}
	t = _pump(c, mon, w, t, 3.0)
	if c.s.cleared_land or _text(c).count("Steady red light") != 1:
		return "runway occupied: one red light\n" + _text(c)
	w.rwy_free = true
	w.merge({"agl": 50.0, "vs": -2.0}, true)
	t = _pump(c, mon, w, t, 3.0)
	if not c.s.cleared_land or _text(c).count("Steady green light") != 1 or _count(c, "advisory") != 0:
		return "runway free: green light, no advisory about a missing clearance\n" + _text(c)
	# the radio works: the controller asks for an acknowledgement
	c = _ctl()
	mon = AtcMonitor.new(c)
	w = _air_world(118.1, {"xpdr": "7600"})
	t = _pump(c, mon, w, 0.0, 7.0)
	return _need(_text(c), ["squawk 7600 observed. If you read, acknowledge."])


func test_emergency_calls_are_offered_only_when_needed() -> String:
	for assist in [true, false]:
		var c := _ctl()
		c.assist = assist
		var w := _air_world(118.1)
		var normal := _ids(c.actions(w))
		if normal.has("mayday") or normal.has("pan"):
			return "normal flying: no emergency call in the list %s" % [normal]
		var pg := AtcEmergency.page(c, w)
		if _ids(pg).slice(0, 2) != ["mayday", "pan"] or pg.size() > 4:
			return "the emergency page always has them: %s" % [_ids(pg)]
		w.trouble = ENGINE_OUT
		var acts := c.actions(w)
		if acts[0].id != "mayday" or acts[0].label != "Declare MAYDAY: engine failure" or acts.size() > 4:
			return "an engine failure puts MAYDAY first: %s" % [acts.map(func(a): return a.label)]
		if assist and c.next_hint(w) != "Fly first, then declare MAYDAY":
			return "hint: '%s'" % c.next_hint(w)
		c.request("mayday", w, 0.0)
		c.update(20.0)
		if _ids(c.actions(w)).has("mayday"):
			return "declared: not offered again %s" % [_ids(c.actions(w))]
	for state in AtcState.STATES:  # any call of the page works in any state, on the ground and in the air
		for ground in [true, false]:
			for id in AtcEmergency.CALLS:
				var c := _ctl()
				var w := _world(118.1, {"wow": ground, "xpdr": "4521"})
				AtcMonitor.new(c).step(w, 0.0)
				c.s.state = state
				c.request(id, w, 0.0)
				c.update(100.0)
				if _clean(c) != "":
					return "%s in %s: %s" % [id, state, _clean(c)]
	return ""


func test_emergency_nobody_hears_it_or_the_guard_frequency() -> String:
	var c := _ctl()
	var w := _air_world(121.5)
	c.request("mayday", w, 0.0)
	c.update(20.0)
	if not _text(c).contains("Test Tower: VT-FSM, Test Tower, roger MAYDAY"):
		return "the tower listens on 121.5:\n" + _text(c)
	c = _ctl()
	w.com1_mhz = 119.0
	c.request("mayday", w, 0.0)
	c.update(20.0)
	if _count(c, "atc") != 0 or not _text(c).contains("Test Tower is on 118.1") or c.s.emergency != "mayday":
		return "assist off on an empty frequency:\n" + _text(c)
	c = _ctl()
	c.assist = true
	c.request("mayday", w, 0.0)
	c.update(20.0)
	if not _calls.has("tune 118.100") or not _text(c).contains("roger MAYDAY"):
		return "assist tunes to a unit that answers: %s\n%s" % [_calls, _text(c)]
	c = _ctl()
	w = _air_world(122.8, {"ctl": "uncontrolled"}, "none")
	c.request("mayday", w, 0.0)
	c.update(20.0)
	return _need(_text(c), ["MAYDAY, MAYDAY, MAYDAY, Test traffic, VT-FSM", "Nobody answered."])


func test_emergency_on_the_ground_and_after_landing() -> String:
	var c := _ctl()
	var w := _world(121.9, {"trouble": {"level": "mayday", "nature": "engine fire"}})
	c.request("mayday", w, 0.0)
	c.update(20.0)
	var err := _need(_text(c), ["VT-FSM, Cessna 172 at the apron, engine fire", "Hold position, emergency services are on their way."])
	if err != "":
		return err
	c = _ctl()
	var mon := AtcMonitor.new(c)
	w = _air_world(118.1, {"pos": Vector2(-700, 3)})
	var t := _pump(c, mon, w, 0.0, 2.0)
	c.request("mayday", w, t)
	t = _pump(c, mon, w, t, 3.0)
	w.merge({"agl": 0.0, "wow": true, "on_runway": true, "aligned": true, "gs": 12.0}, true)
	t = _pump(c, mon, w, t, 3.0)
	if not _text(c).contains("emergency services are with you") or _text(c).contains("contact Test Ground"):
		return "after an emergency landing:\n" + _text(c)
	w.merge({"gs": 0.0, "on_runway": false, "at_stand": true}, true)
	t = _pump(c, mon, w, t, 2.0)
	if c.s.emergency != "" or not _text(c).contains("distress traffic ended"):
		return "parked: the emergency is over:\n" + _text(c)
	return _clean(c)


func test_emergency_lesson_is_silent_and_state_is_saved() -> String:
	var c := _ctl()
	var mon := AtcMonitor.new(c)
	mon.silent = true
	_pump(c, mon, _air_world(118.1, {"xpdr": "7700"}), 0.0, 30.0)
	if c.log.size() != 0 or c.s.emergency != "":
		return "no unprompted emergency talk in a lesson:\n" + _text(c)
	c.s.emergency = "mayday"
	var saved := c.export()
	if saved.get("atc/emergency", "") != "mayday":
		return "/atc/emergency is not published"
	var c2 := _ctl()
	c2.adopt(saved)
	return "" if c2.s.emergency == "mayday" else "a saved flight keeps the emergency"
