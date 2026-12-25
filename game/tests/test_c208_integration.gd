extends Node
## The Cessna 208B Grand Caravan everywhere outside the flight model (docs/C208-PLAN.md, docs/USAGE.md "Cessna 208B"): the
## turboprop failure set and its readers (fuel, electrical), the route planner's cruise speed, GA stands, replay channels,
## the engine and icing notices, the F1 key card, the lesson metrics and lesson setups. Each test fails on the code before the
## Caravan was integrated (the C172-only answers).

var _saved := {}  # prop -> value before the test (null = it did not exist)
var _nodes: Array[Node] = []


func _put(k: String, v: Variant) -> void:
	if not _saved.has(k):
		_saved[k] = Props.get_v(k, null)
	Props.set_v(k, v)


func _as(aircraft: String) -> void:
	if not _saved.has("@aircraft"):
		_saved["@aircraft"] = Session.setup.get("aircraft", "c172")
	Session.setup.aircraft = aircraft
	FailureCatalog._cache.clear()


func teardown() -> void:
	for k in _saved:
		if k == "@aircraft":
			Session.setup.aircraft = _saved[k]
		elif _saved[k] == null:
			Props.erase(k)
		else:
			Props.set_v(k, _saved[k])
	_saved.clear()
	FailureCatalog._cache.clear()
	for n in _nodes:
		n.free()
	_nodes.clear()


func _node(n: Node) -> Node:
	_nodes.append(n)
	add_child(n)
	return n


func test_c208_failure_catalog_is_the_turboprop_set() -> String:
	_as("c208")
	var ids := FailureCatalog.all_ids()
	for need in ["engine", "engine_partial", "flameout", "chip_detector", "oil_pressure", "itt_hot", "prop_governor_fine",
			"prop_governor_coarse", "fuel_valve_left", "fuel_valve_right", "starter", "standby_alt", "alternator", "battery", "vacuum_pump", "ai", "ahrs", "ap", "pitot_blocked", "flaps"]:
		if not need in ids:
			return "the Caravan lacks the %s failure: %s" % [need, ids]
	for gone in ["mag_left", "mag_right", "hi", "tc"]:
		if gone in ids:
			return "piston / C172 instrument failure %s listed for the Caravan" % gone
	if not FailureCatalog.label("alternator").begins_with("Starter-generator"):
		return "the Caravan's alternator is its starter-generator: %s" % FailureCatalog.label("alternator")
	_as("c172")
	for opt in FailureCatalog.OPTIONAL:  # it has two vacuum pumps and circuit breakers
		if not opt[1] in ["vacuum_pump_2"] + CircuitBreakers.data(AircraftDef.current()).failures and opt[1] in FailureCatalog.all_ids():
			return "the C172 must not list the optional %s" % opt[1]
	return ""


func test_flameout_interrupts_the_fuel_once() -> String:
	_as("c208")
	var fuel: FuelSystem = _node(FuelSystem.new())
	_put("fuel/tank_kg", [300.0, 300.0])
	_put("controls/fuel/firewall_shutoff", false)
	_put("controls/fuel/left_tank", true)
	_put("controls/fuel/right_tank", true)
	_put("failures/flameout", false)
	fuel.update(0.1)
	if not Props.get_b("fuel/available"):
		return "fuel must reach the engine before the flame-out"
	_put("failures/flameout", true)
	fuel.update(0.1)
	if Props.get_b("fuel/available"):
		return "a flame-out cuts the fuel at once (the line fuel does not carry it)"
	fuel.update(FuelSystem.FLAMEOUT_S)
	fuel.update(0.1)
	if not Props.get_b("fuel/available"):
		return "after the interruption the fuel comes back (a relight is possible)"
	fuel.update(5.0)
	if not Props.get_b("fuel/available"):
		return "the failure flag staying set must not cut the fuel again"
	return ""


func test_a_flamed_out_turboprop_relights_only_with_the_igniters() -> String:
	var r := C208Rig.new(3500.0)
	r.airborne(1500.0, 120.0)
	var e := r.engine()
	e.ignition = false
	r.f.fuel_available = false
	r.h.run(1.0)
	if e.running:
		return "no fuel: the engine must flame out"
	r.f.fuel_available = true
	r.h.run(3.0)
	if e.running:
		return "ignition NORM: the engine must stay out"
	e.ignition = true
	r.h.run(3.0)
	if not e.running:
		return "ignition ON with Ng %.0f %%: the engine must relight" % (e.ng * 100.0)
	return ""


func test_fuel_valve_failure_stops_that_wing_tank() -> String:
	_as("c208")
	var fuel: FuelSystem = _node(FuelSystem.new())
	_put("fuel/tank_kg", [300.0, 300.0])
	_put("controls/fuel/firewall_shutoff", false)
	_put("controls/fuel/left_tank", true)
	_put("controls/fuel/right_tank", true)
	_put("failures/flameout", false)
	_put("failures/fuel_valve_left", true)
	fuel.update(0.1)
	var feed: Array = Props.get_v("fuel/feed", [])
	if feed.size() != 2 or float(feed[0]) != 0.0 or float(feed[1]) != 1.0:
		return "a stuck left valve: only the right tank feeds, got %s" % [feed]
	return ""


func test_starter_and_standby_alternator_failures() -> String:
	_as("c208")
	var el: Electrical = _node(Electrical.new())
	for k in ["master_bat", "master_alt", "standby_alt"]:
		_put("controls/electrical/" + k, true)
	_put("controls/starter", true)
	_put("engines/1/ng_pct", 0.0)
	_put("failures/starter", false)
	_put("failures/standby_alt", false)
	el.update(0.1)
	if not Props.get_b("systems/electrical/starter_ok"):
		return "a healthy battery engages the starter"
	_put("failures/starter", true)
	el.update(0.1)
	if Props.get_b("systems/electrical/starter_ok"):
		return "a failed starter never engages"
	_put("controls/starter", false)
	_put("engines/1/ng_pct", 70.0)
	_put("controls/electrical/master_alt", false)  # generator off: only the standby alternator charges
	el.update(0.1)
	var with_sby := Props.get_f("systems/electrical/battery_amps")
	_put("failures/standby_alt", true)
	el.update(0.1)
	if Props.get_f("systems/electrical/battery_amps") >= with_sby:
		return "a failed standby alternator gives nothing (battery %.1f A, was %.1f A)" % [Props.get_f("systems/electrical/battery_amps"), with_sby]
	return ""


func test_route_planner_uses_the_caravans_cruise() -> String:
	RouteFuel._kt.clear()
	if RouteFuel.cruise_kt("c208") != 185.0 or RouteFuel.cruise_kt("c172") != 124.0:
		return "cruise KTAS from the specs: c208 %.0f (want 185, 'Max cruise'), c172 %.0f (124)" % [RouteFuel.cruise_kt("c208"), RouteFuel.cruise_kt("c172")]
	var data := AircraftDef.load_def("c208").data
	var gph := float(data.payload.cruise_gph)
	var f := RouteFuel.estimate(data, 185.0 * 1852.0, 185.0, 100.0)
	if f.unit != "gal" or absf(float(f.trip) - gph) > 0.1 or gph < 40.0:
		return "an hour at cruise burns the Caravan's own %.0f gal of Jet-A (payload.cruise_gph), not the C172's 9: %s" % [gph, f]
	return ""


func test_caravan_parks_on_ga_stands_and_never_docks_a_jetway() -> String:
	var def := AircraftDef.load_def("c208")
	if str(GroundParams.ground(def).stand_class) != "ga":
		return "stand_class %s, want ga (a light utility aircraft: GA stands, then remote bays)" % GroundParams.ground(def).stand_class
	if GroundParams.dockable(def):
		return "the Caravan has no door for a jet bridge"
	return ""


func test_replay_records_and_resumes_the_turboprop() -> String:
	var lay := ReplayLayout.build(AircraftDef.load_def("c208"), 2, [])
	for k in ["engines/1/ng_pct", "engines/1/itt_k", "engines/1/torque_nm", "controls/prop_lever", "controls/reverse_1"]:
		if not k in lay.lerp:
			return "the Caravan's replay lacks %s" % k
	if not "controls/condition" in lay.int or not "engines/1/feathered" in lay.bool:
		return "condition lever (int) and feather (bool) must be recorded"
	var r := C208Rig.new()
	r.airborne(1000.0, 120.0)
	var rec := {"ng_pct": 61.0, "itt_k": 900.0, "blade_deg": 33.0}
	ReplayLayout.resume_engine(r.engine(), func(n: String) -> Variant: return rec.get(n, null))
	if absf(r.engine().ng - 0.61) > 1e-4 or absf(r.engine().itt_k - 900.0) > 1e-3 or absf(r.prop().blade_deg - 33.0) > 1e-3:
		return "taking over at a replay frame restores Ng, ITT and the blade: ng %.3f itt %.0f blade %.1f" % [r.engine().ng, r.engine().itt_k, r.prop().blade_deg]
	return ""


func test_engine_hints_follow_the_engine_type() -> String:
	var c208 := AircraftDef.load_def("c208")
	if not EngineHint.text(c208, true).contains("ignition ON") or not EngineHint.text(c208, true).contains("%d kt" % int(c208.section("limits").vg_kias)):
		return "a turboprop flame-out in the air: relight with the ignition, else feather and glide at Vg: %s" % EngineHint.text(c208, true)
	if not EngineHint.text(c208, false).contains("condition lever"):
		return "a turboprop on the ground: starter, then the condition lever: %s" % EngineHint.text(c208, false)
	if not EngineHint.text(AircraftDef.load_def("c172"), false).contains("magnetos"):
		return "the C172 keeps its piston hint"
	_as("c208")
	_put("engine/rpm", 1200.0)  # windmilling propeller after a flame-out
	_put("engine/running", false)
	_put("engines/1/running", false)
	_put("engine/count", 1.0)
	if not Notifications.engines_stopped():
		return "a turboprop's windmilling propeller must not hide the flame-out hint"
	return ""


func test_icing_tells_the_turboprop_to_bypass_the_separator() -> String:
	_put("icing/conditions", true)
	_put("controls/inertial_separator", false)
	_put("icing/airframe", 0.0)
	_put("icing/pitot_blocked", false)
	var n := IcingNotices.new()
	var cards := n.poll(false, "controls/inertial_separator")
	if cards.is_empty() or not str(cards[0][0]).contains("inertial separator"):
		return "icing conditions with the separator in NORMAL: a BYPASS card, got %s" % [cards]
	if not n.poll(false, "controls/inertial_separator").is_empty():
		return "the card shows once per episode"
	if not IcingNotices.new().poll(false, "").is_empty():
		return "no card for an aircraft without a separator (the C172)"
	return ""


func test_f1_card_lists_the_turboprop_levers() -> String:
	var rows := ControlHelp.rows(AircraftControls.for_def(AircraftDef.load_def("c208")), KeyBindings.defaults())
	var what := rows.map(func(r): return str(r[1]))
	for need in ["condition lever", "propeller lever", "inertial separator", "starter MOTOR"]:
		if not what.any(func(w): return w.contains(need)):
			return "the Caravan's F1 card lacks '%s': %s" % [need, what]
	var c172 := ControlHelp.rows(AircraftControls.for_def(AircraftDef.load_def("c172")), KeyBindings.defaults()).map(func(r): return str(r[1]))
	if c172.any(func(w): return w.contains("condition lever")):
		return "the C172's card has no turboprop rows"
	return ""


func test_lesson_metrics_read_the_turboprop() -> String:
	_put("engine/ng_pct", 52.0)
	_put("engine/torque_nm", 3250.0)
	_put("engine/itt_k", 1000.0)
	_put("controls/reverse_1", 0.5)
	_put("controls/condition", 2)
	_put("engines/1/feathered", true)
	var m := TrainingSnapshot.engine_metrics()
	if absf(float(m.torque) - 2397.1) > 1.0 or absf(float(m.itt) - 726.85) > 0.01 or m.ng != 52.0 or m.reverse != 0.5 or m.condition != 2.0 or m.feathered != 1.0:
		return "engine metrics: %s" % [m]
	return ""


func test_every_lesson_metric_is_one_the_snapshot_has() -> String:
	var snap := TrainingSnapshot.new()
	var names := snap.runway_metrics(Vector3.ZERO, 0.0, 0.0, 0.0).keys() + TrainingSnapshot.engine_metrics().keys() \
		+ TrainingSnapshot.radio_metrics().keys() + ["ias", "gs", "agl", "alt", "vs", "hdg", "bank", "pitch", "throttle", "rpm", "flaps",
		"wow", "brake", "pitch_in", "td_sink", "ap", "quiz"]
	for l in TrainingLogic.load_lessons().filter(func(x): return x.get("kind", "") != "controls"):  # that one counts its own checks
		for st in l.steps:
			var conds: Array = st.done.duplicate()
			for w in st.get("warn", []):
				conds.append_array(w.when)
			for t in st.get("track", []) + st.get("record", []) + st.get("gauges", []):
				conds.append([t.metric])
			for c in conds:
				var m := str(c[0]).trim_prefix("d_")
				if not m in names:
					return "lesson %s step '%s' uses metric %s the snapshot does not have" % [l.id, st.title, c[0]]
	return ""


func test_caravan_lessons_teach_the_turboprop() -> String:
	var mine := TrainingLogic.lessons_for("c208").map(func(l): return str(l.id))
	for id in ["c208_start", "c208_taxi", "c208_takeoff", "c208_circuit", "c208_landing", "c208_engine_failure"]:
		if not id in mine:
			return "the Caravan lacks the %s lesson: %s" % [id, mine]
	var uses := {"c208_start": "condition", "c208_taxi": "reverse", "c208_landing": "reverse", "c208_engine_failure": "feathered", "c208_takeoff": "torque"}
	for id in uses:
		var l := TrainingLogic.find(id)
		if not JSON.stringify(l.steps).contains('"%s"' % uses[id]):
			return "%s must check the %s" % [id, uses[id]]
	var vr := int(AircraftDef.load_def("c208").section("limits").vr_kias)
	if not JSON.stringify(TrainingLogic.find("c208_takeoff").steps).contains("Rotate at %d knots" % vr):
		return "the take-off lesson rotates at the Caravan's Vr (%d kt)" % vr
	return ""


func test_a_lesson_can_arm_its_own_failure() -> String:
	_as("c172")
	var keep: Dictionary = Session.setup.duplicate(true)
	TrainingLogic.begin(TrainingLogic.find("c208_engine_failure"), "full")
	var armed: Dictionary = Session.setup.failures.duplicate()
	var ac := str(Session.setup.aircraft)
	Session.end_lesson()
	var back: Dictionary = Session.setup.failures
	Session.setup = keep
	if ac != "c208" or not armed.has("engine") or int(armed.engine[0]) != 2:
		return "the engine-failure lesson arms its engine failure in the Caravan: %s %s" % [ac, armed]
	if not back.is_empty() and back.has("engine"):
		return "ending the lesson gives back the pilot's own failures"
	if not LessonInfo.where(TrainingLogic.find("c208_start")).contains("cold and dark"):
		return "a cold-start lesson says so on its card: %s" % LessonInfo.where(TrainingLogic.find("c208_start"))
	return ""
