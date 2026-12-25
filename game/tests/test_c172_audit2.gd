extends RefCounted
## The C172S against its handbook, second audit (docs/knowledge/aircraft/FINDINGS_c172_2.md): warning lights, two vacuum
## pumps, pitot heat, main wheel track, alternator lock-out, loads, trim tab, cylinder heads, starter limit, start order.
## Each test fails on the behaviour before the audit.

var _saved := {}


func _begin() -> void:
	_saved = Props.dump("")


func _end() -> void:
	Props._p.clear()
	Props.restore(_saved)


func _lamps_healthy() -> void:
	Props.set_v("systems/electrical/powered", true)
	Props.set_v("systems/electrical/low_volts", false)
	Props.set_v("engine/oil_press_pa", 4.5e5)
	Props.set_v("fuel/left_kg", 60.0)
	Props.set_v("fuel/right_kg", 60.0)
	Props.set_v("systems/vacuum/left_low", false)
	Props.set_v("systems/vacuum/right_low", false)
	Props.set_v("controls/annunciator_test", false)


## C172-20: L / R LOW FUEL after 60 s below 5 gal, OIL PRESS below 20 psi, VAC, VOLTS; flashing 10 s, then steady; TST lights all.
func test_warning_lights() -> String:
	_begin()
	var err := _warning_lights()
	_end()
	return err


func _warning_lights() -> String:
	var a := Annunciators.new()
	a._ready()
	_lamps_healthy()
	a.update(0.1)
	var lit := func() -> Array: return Annunciators.IDS.filter(func(id): return Props.get_b("systems/annunciators/" + id))
	var err := ""
	if not lit.call().is_empty():
		err = "lit on a healthy aircraft: %s" % [lit.call()]
	Props.set_v("fuel/left_kg", 10.0)
	for i in 59:
		a.update(1.0)
	if err == "" and "fuel_left" in lit.call():
		err = "LOW FUEL before 60 s (a slosh would light it)"
	a.update(1.0)
	a.update(1.0)
	if err == "" and lit.call() != ["fuel_left"]:
		err = "left tank under 5 gal for a minute: %s" % [lit.call()]
	Props.set_v("engine/oil_press_pa", 10.0 * 6894.757)
	Props.set_v("systems/vacuum/right_low", true)
	Props.set_v("systems/electrical/low_volts", true)
	var seen := {}
	for i in 100:
		a.update(0.1)
		seen[Props.get_b("systems/annunciators/oil_press_lit")] = true
	if err == "" and (seen.size() != 2 or lit.call() != ["fuel_left", "oil_press", "vac_right", "volts"]):
		err = "should flash at first (%s) with oil, vacuum and volts lit: %s" % [seen.keys(), lit.call()]
	seen.clear()
	for i in 30:
		a.update(0.1)
		seen[Props.get_b("systems/annunciators/oil_press_lit")] = true
	if err == "" and seen.keys() != [true]:
		err = "should burn steadily after 10 s: %s" % [seen.keys()]
	Props.set_v("systems/electrical/powered", false)
	a.update(0.1)
	if err == "" and not lit.call().is_empty():
		err = "lit without power"
	_lamps_healthy()
	Props.set_v("controls/annunciator_test", true)
	a.update(0.1)
	for id in Annunciators.IDS:
		if err == "" and not Props.get_b("systems/annunciators/%s_lit" % id):
			err = "TST leaves %s dark" % id
	for i in 40:
		a.update(0.1)
	if err == "" and Props.get_b("controls/annunciator_test"):
		err = "the test does not end"
	a.free()
	return err


## The strip is on the panel, at a cockpit spot and in the overlay, and the aircraft builds the system.
func test_warning_lights_are_fitted() -> String:
	var d := AircraftDef.load_def("c172")
	var l := InstrumentPanel.normalize(d.json("panel"))
	var r := InstrumentPanel.rects_of(l)
	if not r.has("annunciators") or not d.section("cockpit").spots.has("annunciators") or not d.section("systems").has("annunciators"):
		return "no annunciator strip on the C172"
	for k in r:
		if k != "annunciators" and r[k].intersects(r.annunciators):
			return "the strip overlaps %s" % k
	return "" if Rect2(Vector2.ZERO, InstrumentPanel.natural_size_of(l)).encloses(r.annunciators) else "the strip is outside the panel"


## C172-21: two pumps. One failed keeps the suction and lights its lamp; both failed lose it.
func test_two_vacuum_pumps() -> String:
	_begin()
	var v := Vacuum.new()
	v._ready()
	Props.set_v("engine/rpm", 2300.0)
	var got := []
	for f in [[false, false], [true, false], [false, true], [true, true]]:
		Props.set_v("failures/vacuum_pump", f[0])
		Props.set_v("failures/vacuum_pump_2", f[1])
		for i in 60 * 60:
			v._physics_process(1.0 / 60.0)
		got.append([Props.get_f("systems/vacuum/suction_inhg") > 4.4, Props.get_b("systems/vacuum/left_low"), Props.get_b("systems/vacuum/right_low")])
	v.free()
	_end()
	var want := [[true, false, false], [true, true, false], [true, false, true], [false, true, true]]
	return "" if got == want else "suction holds / L VAC / VAC R: %s, not %s" % [got, want]


## C172-24: the switch heats the pitot tube only; a blocked static port stays blocked (alternate source).
func test_pitot_heat_leaves_the_static_port() -> String:
	return "" if AircraftDef.load_def("c172").section_or("icing", Icing.DEFAULTS).static_heated == false \
		and Icing.DEFAULTS.static_heated == true else "the C172's pitot heat must not clear the static port (other types heat it)"


## C172-25: 2.553 m between the main wheels, as the drawn ones.
func test_main_wheel_track() -> String:
	var y := {}
	for g in AircraftDef.load_def("c172").config().gear:
		y[g.name] = float(g.pos_m[1])
	var track: float = y.RIGHT_MAIN - y.LEFT_MAIN
	return "" if absf(track - 2.553) < 0.03 else "track %.3f m, the book has 2.553" % track


## C172-27, -30, -34: a flat battery locks the alternator out; loads fit their breakers; VOLTS is out at a light-load idle.
func test_electrics() -> String:
	_begin()
	var err := _electrics()
	_end()
	return err


func _electrics() -> String:
	var el := Electrical.new()
	el._ready()
	for l in ["nav", "beacon", "strobe", "taxi", "landing", "panel"]:
		Props.set_v("controls/lights/" + l, false)
	for k in ["master_bat", "master_alt"]:
		Props.set_v("controls/electrical/" + k, true)
	Props.set_v("controls/electrical/avionics", false)
	Props.set_v("controls/electrical/pitot_heat", false)
	Props.set_v("engine/rpm", 592.0)
	el.update(0.1)
	var err := ""
	if Props.get_b("systems/electrical/low_volts"):
		err = "VOLTS lit at idle with nothing on (%.1f V)" % Props.get_f("systems/electrical/bus_volts")
	Props.set_v("engine/rpm", 2300.0)
	Props.set_v("controls/electrical/master_alt", false)
	el.update(0.1)
	el.soc = 0.0
	el.update(0.1)
	Props.set_v("controls/electrical/master_alt", true)
	for i in 50:
		el.update(0.1)
	if err == "" and Props.get_f("systems/electrical/bus_volts") > 20.0:
		err = "the alternator came back on a flat battery (%.1f V)" % Props.get_f("systems/electrical/bus_volts")
	if err == "" and (float(el._p.flap_motor_a) > 10.0 or float(el._p.loads.pitot_heat) > 5.0):
		err = "flap motor or pitot heat draws more than its breaker"
	el.soc = 1.0
	Props.set_v("controls/starter", true)  # C172-36: cranking without a rest
	for i in 200:
		el.update(0.1)
	if err == "" and Props.get_b("systems/electrical/starter_hot"):
		err = "starter caution after 20 s"
	for i in 200:
		el.update(0.1)
	if err == "" and not Props.get_b("systems/electrical/starter_hot"):
		err = "no starter caution after 40 s of cranking"
	el.free()
	return err


## C172-31: the elevator tab goes 22 deg up, 19 deg down (type certificate 3A12).
func test_trim_tab_travel() -> String:
	var map: Array = AircraftDef.load_def("c172").section("model").surfaces.trim.map
	return "" if [map[0][1], map[-1][1]] == [22.0, -19.0] else "trim tab ends %s" % [map]


## C172-35: cylinder heads 180-210 C in a 75 % cruise, under 260 C in a full-power climb.
func test_cylinder_heads() -> String:
	var got := []
	for c in [[0.72, 1.1, 60.0], [0.97, 1.3, 38.0], [0.1, 1.2, 0.0]]:
		var e := FDM.new(AircraftDef.load_def("c172")).engine as EnginePiston
		e.running = true
		for i in 900:
			e._update_temps(1.0, e.max_power * c[0], c[1], 2400.0, 288.15, c[2])
		got.append(e.cht_k - 273.15)
	print("    cylinder heads: cruise %.0f C, climb %.0f C, idle %.0f C" % got)
	if got[0] < 180.0 or got[0] > 210.0:
		return "cruise heads %.0f C, the guide has 182-204" % got[0]
	return "" if got[1] < 260.0 and got[1] > got[0] and got[2] < got[0] else "climb %.0f C, idle %.0f C" % [got[1], got[2]]


## C172-22: the start is made from idle cut-off (a rich start floods the real engine), and it works in the model.
func test_start_order() -> String:
	var items: Array = AircraftDef.load_def("c172").json("checklists").lists.filter(func(l): return l.name == "Starting Engine")[0].items
	var at := func(prefix: String) -> int:
		for i in items.size():
			if str(items[i].text).begins_with(prefix):
				return i
		return -1
	if not (at.call("Mixture — IDLE CUT-OFF") >= 0 and at.call("Mixture — IDLE CUT-OFF") < at.call("Magnetos — START") \
			and at.call("Magnetos — START") < at.call("Mixture — move")):
		return "the start should go cut-off, START, then rich"
	var f := FDM.new(AircraftDef.load_def("c172"))
	f.set_on_ground(0, 0, 0.0)
	f.gear.brake_left = 1.0
	f.gear.brake_right = 1.0
	var e := f.engine as EnginePiston
	e.running = false
	f.prop.rpm = 0.0
	e.throttle = 0.1
	e.mixture = 0.0
	e.starter = true
	for i in 120 * 3:
		f.step(1.0 / 120.0)
	if e.running:
		return "fired with the mixture at cut-off"
	e.mixture = 1.0
	for i in 120 * 4:
		f.step(1.0 / 120.0)
	return "" if e.running else "did not fire when the mixture went to rich (%.0f rpm)" % f.prop.rpm


## C172-23: the emergency lists are there.
func test_emergency_lists() -> String:
	var need := {"c172": ["Engine Failure on Takeoff", "Engine Failure in Flight", "Forced Landing", "Engine Fire", "Electrical Fire", "VOLTS", "VAC", "Icing"],
		"c208": ["Engine Failure on Takeoff", "Air Start", "Forced Landing", "Engine Fire", "Generator", "Oil Pressure", "Icing"]}
	for id in need:
		var names := " | ".join(AircraftDef.load_def(id).json("checklists").lists.map(func(l): return l.name).filter(func(n): return n.begins_with("EMERGENCY")))
		for n in need[id]:
			if not names.contains(n):
				return "%s has no emergency list for %s" % [id, n]
	return ""


## Every movable piece of the 2D panel has a place on the screen: an anchor nobody knows puts it in the top left corner.
func test_every_panel_piece_has_a_known_place() -> String:
	var pieces: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://aircraft/c172/panel.json")).pieces
	for id in pieces:
		if ScreenLayout.anchor_pos(pieces[id].anchor, 200.0, 40.0, Vector2(1920, 1080)) == Vector2.ZERO:
			return "%s: unknown anchor %s" % [id, pieces[id].anchor]
	return "" if pieces.has("annunciators") else "no warning lights"
