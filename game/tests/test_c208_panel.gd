extends RefCounted
## C208 glass panel and sounds (docs/C208-PLAN.md work item 3): aircraft/c208/panel.json loads and lays out, the
## G1000 NXi-style PFD / MFD paint without script errors with empty and with flying Props (dry paint), the EIS ranges
## come from limits.gauges with fallbacks, the switch row's starter selector drives its two props, and every
## audio.layers entry of aircraft/c208/aircraft.json names a sound file that exists and props of the C208 contract.

const PANEL := "res://aircraft/c208/panel.json"
var _saved := {}
var _aircraft: Variant = null


func _begin() -> void:
	_saved = Props.dump("")
	_aircraft = Session.setup.get("aircraft", null)
	Session.setup["aircraft"] = "c208"
	_reset_caches()


func _end() -> void:
	Props._p.clear()
	Props.restore(_saved)
	if _aircraft == null:
		Session.setup.erase("aircraft")
	else:
		Session.setup["aircraft"] = _aircraft
	_reset_caches()


func _reset_caches() -> void:
	AircraftDef.clear_cache()
	InstrumentPanel.clear_cache()
	G1000Data.clear_cache()


func _layout() -> Dictionary:
	return InstrumentPanel.normalize(JSON.parse_string(FileAccess.get_file_as_string(PANEL)))


func test_c208_panel_layout() -> String:
	if not FileAccess.file_exists(PANEL):
		return "no c208 panel.json"
	var l := _layout()
	var r := InstrumentPanel.rects_of(l)
	var ns := InstrumentPanel.natural_size_of(l)
	for k in ["pfd_l", "mfd", "sby_asi", "sby_ai", "sby_alt", "radios", "switches"]:
		if not r.has(k):
			return "item %s missing" % k
		if not Rect2(Vector2.ZERO, ns).encloses(r[k]):
			return "%s outside the panel" % k
	for a in r:
		for b in r:
			if a < b and r[a].intersects(r[b]):
				return "%s overlaps %s" % [a, b]
	var scripts := []
	for k in l.gauges:
		scripts.append(l.gauges[k].script)
	scripts.append_array([l.radios.script, l.switches.script])
	for path in scripts:
		if not ResourceLoader.exists(path):
			return "script %s missing" % path
		var s: Script = load(path)
		if s == null or not s.can_instantiate():
			return "script %s does not compile" % path
		var c: Object = s.new()
		c.free()
	for k in ["pfd_l", "mfd"]:
		var d: Display = load(l.gauges[k].script).new()
		var ok: bool = absf(d.design.x / d.design.y - r[k].size.x / r[k].size.y) < 0.02
		d.free()
		if not ok:
			return "%s rect aspect differs from its design" % k
	for name in l.overlay:
		for piece in l.overlay[name]:
			for it in piece["items"]:
				if it != "minimap" and not r.has(it):
					return "overlay %s names %s" % [name, it]
	return ""


func _flying_props() -> void:
	var p := {"systems/electrical/powered": true, "systems/electrical/avionics_powered": true,
		"fdm/pitch_rad": 0.05, "fdm/roll_rad": -0.3, "fdm/heading_rad": 1.2, "fdm/track_rad": 1.25,
		"fdm/accel_body": Vector3(0, 1.0, -9.8), "fdm/tas_mps": 75.0, "fdm/groundspeed_mps": 70.0,
		"instruments/asi_kt": 140.0, "instruments/altimeter_ft": 6500.0, "instruments/vsi_fpm": -700.0,
		"controls/g1000/alt_sel_ft": 4000.0, "controls/g1000/hdg_bug_deg": 90.0, "controls/g1000/cdi_src": 1,
		"avionics/nav1/valid": true, "avionics/nav1/cdi": 0.4, "avionics/nav1/gs_valid": true, "avionics/nav1/gs": -0.3,
		"avionics/nav1/kind": "ILS", "avionics/nav1/ident": "IPNQ", "avionics/nav1/to_from": 1, "avionics/nav1/dme_nm": 8.2,
		"avionics/gps/valid": true, "avionics/gps/ident": "VAPO", "avionics/gps/dist_nm": 12.5, "avionics/gps/brg_mag": 88.0,
		"avionics/gps/xtk_nm": 0.4, "ap/fd": true, "ap/fd_pitch_rad": 0.02, "ap/fd_roll_rad": 0.0,
		"environment/wind_ned": Vector3(-5, 3, 0), "atmosphere/temperature_k": 280.0,
		"engines/1/torque_nm": 2600.0, "engines/1/itt_k": 1150.0, "engines/1/rpm": 1900.0, "engines/1/ng_pct": 95.0,
		"engines/1/oil_press_pa": 650000.0, "engines/1/oil_temp_k": 345.0, "engines/1/fuel_flow_kgs": 0.045,
		"engines/1/running": true, "engines/1/igniters": true, "fuel/left_kg": 60.0, "fuel/right_kg": 400.0,
		"systems/electrical/bus_volts": 28.2, "systems/electrical/battery_amps": 35.0, "systems/electrical/low_volts": true,
		"controls/fuel/left_tank": true, "controls/fuel/right_tank": false, "controls/starter": true}
	for k in p:
		Props.set_v(k, p[k])


func test_c208_displays_paint() -> String:
	_begin()
	var err := ""
	for state in ["empty", "flying"]:
		if state == "flying":
			_flying_props()
		for script in [G1000Pfd, G1000Mfd]:
			var d: Display = script.new()
			var n := d.dry_paint()
			d.free()
			if n < (40 if state == "empty" else 90):
				err = "%s drew only %d commands with %s props" % [script.resource_path.get_file(), n, state]
	if err == "":  # dark without bus power
		Props.set_v("systems/electrical/powered", false)
		var d := G1000Pfd.new()
		if d.dry_paint() != 0:
			err = "PFD draws without power"
		d.free()
	_end()
	return err


func test_c208_eis_ranges_and_alerts() -> String:
	_begin()
	var err := ""
	var trq := G1000Data.eis("trq")
	if trq.is_empty() or trq.max <= trq.min or trq.green[1] <= trq.green[0]:
		err = "torque range %s" % trq
	var custom := G1000Data.eis_range({"itt_c": {"min": 0, "max": 1000, "green": [300, 700], "red": 700}}, ["itt_c"], {})
	if err == "" and (custom.max != 1000.0 or custom.red != [700.0] or G1000Data.state(custom, 750.0) != 2 or G1000Data.state(custom, 500.0) != 0):
		err = "limits.gauges entry not used: %s" % custom
	var y := G1000Data.eis_range({}, ["x"], {"min": 0.0, "max": 10.0, "green": [5.0, 10.0], "yellow": [2.0, 5.0]})
	if err == "" and G1000Data.state(y, 3.0) != 1:
		err = "yellow band not a caution"
	if err == "" and absf(G1000Data.shown("ftlb", 1355.8179) - 1000.0) > 0.01:
		err = "torque conversion"
	_flying_props()
	Props.set_v("failures/chip_detector", true)
	var alerts := []
	G1000Alerts.collect(alerts)
	var texts := alerts.map(func(a): return a[0])
	# C208-3: the texts and levels of the Garmin CRG for the 208 (190-00748-00 pp. 57-58)
	for want in [["CHIP DETECT", 1], ["VOLTAGE LOW", 2], ["ETM EXCEED", 1], ["L FUEL LOW", 1], ["FUEL SELECT OFF", 2],
			["STARTER ON", 1], ["IGNITION ON", 0]]:
		if err == "" and not want in alerts:
			err = "alert %s missing from %s" % [want, alerts]
	for gone in ["ITT", "CHIP DETECTOR", "LEFT FUEL LOW", "FUEL SHUTOFF", "INERT SEP BYPASS"]:
		if err == "" and gone in texts:
			err = "%s is not a Caravan CAS message: %s" % [gone, texts]
	for i in alerts.size() - 1:
		if err == "" and alerts[i][1] < alerts[i + 1][1]:
			err = "not warnings, then cautions, then advisories: %s" % [alerts]
	# both tanks low is one message; the generator caution follows the generator, not only its switch
	Props.set_v("fuel/right_kg", 60.0)
	Props.set_v("systems/electrical/generator_online", false)
	Props.set_v("controls/electrical/standby_alt", true)
	Props.set_v("failures/standby_alt", true)
	G1000Alerts.collect(alerts)
	texts = alerts.map(func(a): return a[0])
	for want in ["L-R FUEL LOW", "GENERATOR OFF", "STBY PWR INOP"]:
		if err == "" and not want in texts:
			err = "alert %s missing from %s" % [want, texts]
	if err == "" and ("L FUEL LOW" in texts or "R FUEL LOW" in texts):
		err = "both tanks low shows L-R FUEL LOW alone: %s" % [texts]
	_end()
	return err


## C208-3: the aural of the alerts (Garmin 190-00748-00 pp. 57-58). A warning chimes until acknowledged, a new caution once,
## nothing with the avionics off; an acknowledged warning that clears and returns chimes again. Before: no aural at all.
func test_c208_cas_aural() -> String:
	_begin()
	var err := ""
	var cas := CasAural.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(cas)
	var chimes := func() -> int: return int(Props.get_v("systems/cas/chimes", 0))
	Props.set_v("systems/electrical/avionics_powered", false)
	Props.set_v("systems/electrical/low_volts", true)
	cas.update()
	if chimes.call() != 0 or Props.get_b("systems/cas/warning_unacked"):
		err = "chimed with the avionics off"
	Props.set_v("systems/electrical/avionics_powered", true)
	cas.update()
	if err == "" and (not Props.get_b("systems/cas/warning_unacked") or chimes.call() != 1):
		err = "VOLTAGE LOW did not start the warning chime (%d)" % chimes.call()
	cas.update()
	if err == "" and (not Props.get_b("systems/cas/warning_unacked") or chimes.call() != 1):
		err = "the warning chime should keep going, started once (%d)" % chimes.call()
	Props.set_v("controls/ewd/master_ack", true)
	cas.update()
	if err == "" and (Props.get_b("systems/cas/warning_unacked") or Props.get_b("controls/ewd/master_ack")):
		err = "the acknowledge did not silence the warning or was not consumed"
	Props.set_v("failures/chip_detector", true)
	cas.update()
	if err == "" and chimes.call() != 2:
		err = "CHIP DETECT did not chime once (%d)" % chimes.call()
	cas.update()
	if err == "" and chimes.call() != 2:
		err = "a standing caution chimed again (%d)" % chimes.call()
	Props.set_v("systems/electrical/low_volts", false)
	cas.update()
	Props.set_v("systems/electrical/low_volts", true)
	cas.update()
	if err == "" and not Props.get_b("systems/cas/warning_unacked"):
		err = "a warning that came back was taken as acknowledged"
	cas.free()
	_end()
	return err


## Oil temperature (PT6A-140): green to 99 C, 99-104 C for 10 min (yellow), red past 104 C. Before: red at 99.
func test_c208_oil_temp_bands() -> String:
	_begin()
	var r := G1000Data.eis("oilt")
	var got := [G1000Data.state(r, 95.0), G1000Data.state(r, 101.0), G1000Data.state(r, 106.0)]
	_end()
	return "" if got == [0, 1, 2] else "oil 95 / 101 / 106 C should be normal / caution / warning, got %s" % [got]


func test_c208_knobs_and_switches() -> String:
	_begin()
	var err := ""
	Props.set_v("controls/g1000/hdg_bug_deg", 359.0)
	var pfd := G1000Pfd.new()
	pfd._wheel("hdg", 1.0)
	if not is_equal_approx(Props.get_f("controls/g1000/hdg_bug_deg"), 0.0):
		err = "heading bug did not wrap: %s" % Props.get_f("controls/g1000/hdg_bug_deg")
	Props.set_v("controls/g1000/cdi_src", 2)
	pfd._press("cdi", MOUSE_BUTTON_LEFT, Vector2.ZERO)
	if err == "" and int(Props.get_v("controls/g1000/cdi_src")) != 0:
		err = "CDI source did not cycle to GPS"
	pfd.free()
	if err == "" and (G1000Map.step_range(10.0, 1.0) != 20.0 or G1000Map.step_range(1.0, -1.0) != 1.0):
		err = "map range steps"
	var row: Script = load("res://ui/gauges/c208_switch_row.gd")
	var starter: Array = row.ITEMS.filter(func(it): return it[0] == "STARTER")[0]
	row.set_rot(starter, 2)
	if err == "" and (Props.get_b("controls/starter") or not Props.get_b("controls/starter_motor") or row.rot_index(starter) != 2):
		err = "starter MOTOR"
	row.set_rot(starter, 1)
	if err == "" and (not Props.get_b("controls/starter") or Props.get_b("controls/starter_motor")):
		err = "starter START"
	_end()
	return err


## Every sound layer: its file exists (aircraft sounds/ folder or res://), and the props it watches are the
## C208 contract's or ones other code publishes.
func test_c208_audio_layers() -> String:
	var j = JSON.parse_string(FileAccess.get_file_as_string("res://aircraft/c208/aircraft.json"))
	if not j is Dictionary or not j.has("audio"):
		return "no audio section"
	var layers := AudioCurves.expand(j.audio.get("layers", []), 1)
	if layers.size() < 15:
		return "only %d layers" % layers.size()
	var prefixes := ["engines/1/", "controls/", "fdm/", "environment/", "systems/electrical/", "ground/", "fuel/"]
	for l in layers:
		var f: String = l.file
		var path := f if f.begins_with("res://") else "res://aircraft/c208/sounds/" + f
		if not FileAccess.file_exists(path):
			return "layer %s: no file %s" % [l.id, path]
		for k in AudioCurves.watched(l):
			var key := str(k).trim_prefix("rate:")
			if not prefixes.any(func(p): return key.begins_with(p)):
				return "layer %s watches %s" % [l.id, key]
	return ""
