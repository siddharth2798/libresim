extends RefCounted
## C172 circuit breakers and over-voltage trip (aircraft/c172/breakers.json, systems/circuit_breakers.gd; FINDINGS_c172_2
## C172-27, -30). None of this existed before: no breaker property, no trip, no over-voltage failure.

const PATH := "controls/electrical/breakers/"
## One id per button printed on the panel, in the order the 3D buttons use.
const IDS := ["alt_fld", "flap", "pitot_ht", "inst", "int_lt", "nav_lt", "ldg_lt", "bcn_lt", "strb_lt", "turn_coord",
	"radio_1", "radio_2", "radio_3", "radio_4", "radio_5", "auto_pilot"]

var _saved := {}
var _aircraft: Variant = null
var _el: Electrical


## An Electrical of `id` in cruise with everything switched on, on the alternator.
func _begin(id := "c172") -> void:
	_saved = Props.dump("")
	_aircraft = Session.setup.get("aircraft", null)
	Session.setup["aircraft"] = id
	for p in Props.dump("failures/"):
		Props.erase(p)
	for p in Props.dump(PATH):
		Props.erase(p)
	for k in ["master_bat", "master_alt", "avionics", "pitot_heat"]:
		Props.set_v("controls/electrical/" + k, true)
	for l in ["nav", "beacon", "strobe", "taxi", "landing", "panel"]:
		Props.set_v("controls/lights/" + l, true)
	Props.set_v("controls/starter", false)
	Props.set_v("controls/starter_motor", false)
	Props.set_v("systems/electrical/flap_motor_running", false)
	Props.set_v("engine/rpm", 2300.0)
	_el = Electrical.new()
	_el._ready()
	_run(1.0)


func _end() -> void:
	_el.free()
	Props._p.clear()
	Props.restore(_saved)
	if _aircraft == null:
		Session.setup.erase("aircraft")
	else:
		Session.setup["aircraft"] = _aircraft


func _run(secs: float) -> void:
	for i in int(round(secs * 60.0)):
		_el.update(1.0 / 60.0)


func _in(id: String) -> bool:
	return Props.get_f(PATH + id, -1.0) == 1.0


func _volts() -> float:
	return Props.get_f("systems/electrical/bus_volts")


## What the bus gives: the alternator is off, so the battery discharge is the load.
func _load() -> float:
	Props.set_v("controls/electrical/master_alt", false)
	_run(0.1)
	var a := -Props.get_f("systems/electrical/battery_amps")
	Props.set_v("controls/electrical/master_alt", true)
	return a


func test_every_printed_button_has_a_breaker_in_by_default() -> String:
	_begin()
	var got: Array = _el.breakers.list.map(func(b): return b.id)
	var err := "" if got == IDS else "ids %s" % [got]
	Props.set_v("systems/electrical/flap_motor_running", true)
	_run(600.0)  # ten minutes with everything on, the flap motor too
	for b in _el.breakers.list:
		if err == "" and (b.get("source", "") == "" or float(b.amps) <= 0.0 or not b.has("label")):
			err = "%s lacks a label, rating or source" % b.id
		if err == "" and not _in(b.id):
			err = "%s tripped on its normal load" % b.id
	_end()
	return err


func test_pulling_a_breaker_takes_its_load_and_its_consumers_off() -> String:
	_begin()
	var err := ""
	# id, amps it carries, a property that goes false (or the feed of a consumer that reads it)
	for c in [["pitot_ht", 4.5, "systems/electrical/feeds/pitot_heat"], ["ldg_lt", 11.0, "systems/electrical/feeds/landing"],
			["nav_lt", 2.0, "systems/electrical/feeds/nav"], ["bcn_lt", 1.5, "systems/electrical/feeds/beacon"],
			["strb_lt", 2.5, "systems/electrical/feeds/strobe"], ["int_lt", 1.0, "systems/electrical/feeds/panel"],
			["inst", 1.2, "systems/electrical/gauges_powered"], ["turn_coord", 0.6, "systems/electrical/tc_powered"],
			["radio_1", 1.8, "systems/electrical/feeds/com1"], ["radio_5", 0.9, "systems/electrical/feeds/xpdr"],
			["flap", 0.0, "systems/electrical/flaps_powered"]]:
		var before := _load()
		var was := Props.get_b(c[2])
		Props.set_v(PATH + c[0], 0)
		var saved := before - _load()
		var now := Props.get_b(c[2])
		Props.set_v(PATH + c[0], 1)
		_run(0.1)
		if err == "" and (not was or now or not Props.get_b(c[2])):
			err = "%s: %s is %s / %s / %s in, out, in again" % [c[0], c[2], was, now, Props.get_b(c[2])]
		if err == "" and absf(saved - c[1]) > 0.05:
			err = "%s takes %.2f A off the bus, expected %.2f" % [c[0], saved, c[1]]
	_end()
	return err


## A click on the button of the 3D panel opens that very breaker, and the next click closes it.
func test_the_panel_buttons_work_these_breakers() -> String:
	_begin()
	var glb: Node3D = (load("res://aircraft/c172/models/interior.glb") as PackedScene).instantiate()
	var lv := CockpitLevers.new()
	glb.add_child(lv)
	lv.build(glb, AircraftDef.load_def("c172").section("cockpit").levers)
	var err := ""
	var seen := []
	for it in lv._items:
		var id := str((it.node as Node).name).trim_prefix("pivot_brk_")
		if not id in IDS:
			continue
		seen.append(id)
		var b: Dictionary = _el.breakers.list[IDS.find(id)]
		for want in [false, true]:
			CockpitPick.commit(it)
			_run(0.1)
			if err == "" and _in(id) != want:
				err = "%s is in: %s after the click, want %s" % [id, _in(id), want]
			for c in b.feeds:
				if err == "" and CircuitBreakers.feed(c) != want:
					err = "%s: the click leaves %s at %s" % [id, c, not want]
	if err == "" and seen.size() != IDS.size():
		err = "%d of %d breakers have a button" % [seen.size(), IDS.size()]
	glb.free()
	_end()
	return err


func test_the_systems_listen_to_their_breakers() -> String:
	_begin()
	var err := ""
	Props.set_v("controls/xpdr/mode", 3)
	Props.set_v("controls/xpdr/code", 1200)
	var stack: Control = load("res://ui/gauges/radio_stack.gd").new()
	var lights := AircraftLights.new()
	var e := {"gear": false, "lit": "", "sw": ["nav"]}
	var icing := Icing.new()
	icing._ready()
	for on in [true, false]:
		for id in IDS:
			Props.set_v(PATH + id, 1 if on else 0)
		_run(0.1)
		var seen := {"transponder": AtcTrouble.squawk() == "1200", "nav lights": lights._is_on(e, true, true),
			"COM1": stack._alive("com1"), "ADF": stack._alive("adf"), "pitot heat": icing._pitot_heated()}
		for k in seen:
			if err == "" and seen[k] != on:
				err = "%s is %s with the breakers %s" % [k, seen[k], "in" if on else "out"]
	stack.free()
	lights.free()
	icing.free()
	_end()
	return err


func test_a_steady_overload_trips_and_trips_again() -> String:
	_begin()
	var err := ""
	Props.set_v("failures/short_pitot_ht", true)
	_run(2.0)
	if _in("pitot_ht"):
		err = "a short circuit must trip PITOT HT"
	elif not _in("flap") or _volts() < 28.0:
		err = "only the shorted circuit goes: flap %s, %.1f V" % [_in("flap"), _volts()]
	Props.set_v(PATH + "pitot_ht", 1)
	_run(2.0)
	if err == "" and _in("pitot_ht"):
		err = "pushed in with the short still there it must trip again"
	Props.set_v("controls/electrical/pitot_heat", false)
	Props.set_v(PATH + "pitot_ht", 1)
	_run(5.0)
	if err == "" and not _in("pitot_ht"):
		err = "with the switch off no current flows: it stays in"
	Props.set_v("failures/short_pitot_ht", false)
	Props.set_v("controls/electrical/pitot_heat", true)
	_run(60.0)
	if err == "" and not _in("pitot_ht"):
		err = "repaired, it must hold"
	_el._p.loads.pitot_heat = 5.5  # 10 % over 5 A: slow, but steady
	_run(20.0)
	var early := _in("pitot_ht")
	_run(120.0)
	if err == "" and (not early or _in("pitot_ht")):
		err = "10 %% over the rating trips in a minute or two: in after 20 s %s, after 140 s %s" % [early, _in("pitot_ht")]
	_end()
	return err


func test_overvoltage_opens_the_alternator_field_with_one_reset() -> String:
	_begin()
	var err := "" if absf(_volts() - 28.5) < 0.1 else "%.1f V before" % _volts()
	for f in [["overvoltage", false], ["overvoltage_spike", true]]:
		Props.set_v("failures/" + f[0], true)
		_run(1.0)
		if err == "" and (_in("alt_fld") or _volts() > 26.0 or Props.get_f("systems/electrical/battery_amps") > -5.0):
			err = "%s: ALT FLD in %s, %.1f V, %.1f A: the battery should carry the load" % [
				f[0], _in("alt_fld"), _volts(), Props.get_f("systems/electrical/battery_amps")]
		Props.set_v(PATH + "alt_fld", 1)
		_run(5.0)
		if err == "" and (_in("alt_fld") != f[1] or (_volts() > 28.0) != f[1]):
			err = "%s after one reset: ALT FLD in %s, %.1f V" % [f[0], _in("alt_fld"), _volts()]
		Props.set_v("failures/" + f[0], false)
		Props.set_v(PATH + "alt_fld", 1)
		_run(1.0)
	_run(1800.0)
	if err == "" and not _in("alt_fld"):
		err = "ALT FLD opened with a healthy regulator"
	_end()
	return err


func test_failures_and_the_push_in_action_belong_to_this_aircraft() -> String:
	_begin()
	var ids := FailureCatalog.all_ids()
	var own: Array = CircuitBreakers.data(AircraftDef.load_def("c172")).failures
	var err := ""
	for id in own:
		if not id in ids or FailureCatalog.label(id) == id:
			err = "%s is not in the failure list with a label" % id
	for id in IDS:
		Props.set_v(PATH + id, 0)
	ControlSteps.press("breakers_in")
	if err == "" and not IDS.all(_in):
		err = "the Controls page action must push every breaker in"
	Props.set_v(PATH + "flap", 0)
	AircraftControls.current().restore_defaults()
	if err == "" and not _in("flap"):
		err = "a new flight must start with the breakers in"
	Props.set_v(PATH + "nav_lt", 0)
	_run(0.1)
	_end()
	_begin("c208")  # no breakers.json: nothing of the C172's stays behind
	if err == "" and (Props.has("systems/electrical/feeds/nav") or not CircuitBreakers.feed("nav") or not _el.breakers.list.is_empty()):
		err = "the Caravan has no breakers"
	if err == "" and AircraftControls.current().offers("breakers_in"):
		err = "the Caravan offers the breaker action"
	for id in own:
		if err == "" and id in FailureCatalog.all_ids():
			err = "the Caravan lists %s" % id
	_end()
	return err


func test_volts_checklist_checks_the_breaker() -> String:
	_begin()
	var lists: Array = AircraftDef.load_def("c172").json("checklists").lists
	var step := {}
	for l in lists:
		if l.name == "EMERGENCY: VOLTS Light":
			for it in l.items:
				if str(it.get("prop", "")) == PATH + "alt_fld":
					step = it
	var err := "" if not step.is_empty() else "no ALT FLD step"
	if err == "":
		var shut := ChecklistPanel._met(step)
		Props.set_v(PATH + "alt_fld", 0)
		if not shut or ChecklistPanel._met(step):
			err = "the step must follow the breaker"
	_end()
	return err
