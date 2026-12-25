extends RefCounted
## The Caravan against its handbook, second audit (docs/knowledge/aircraft/FINDINGS_c208_2.md): oil cooling, inertial
## separator, air start, weak battery, FUEL SELECT OFF, reservoir, rudder trim, standby alternator, autopilot speeds.
## Each test fails on the behaviour before the audit.

const KT := 0.514444
const DT := C208Rig.DT

var _saved := {}
var _aircraft: Variant = null


func _begin() -> void:
	_saved = Props.dump("")
	_aircraft = Session.setup.get("aircraft", null)
	Session.setup["aircraft"] = "c208"
	AircraftDef.clear_cache()


func _end() -> void:
	Props._p.clear()
	Props.restore(_saved)
	if _aircraft == null:
		Session.setup.erase("aircraft")
	else:
		Session.setup["aircraft"] = _aircraft
	AircraftDef.clear_cache()


func _engine() -> EngineTurboprop:
	var r := C208Rig.new()
	return r.engine()


## C208-18: five minutes at full power on a 40 C day stay inside the 99 C green band (it went to about 113 C).
func test_oil_stays_green_on_a_hot_day() -> String:
	var hot := TurbopropStart.oil_target(313.15, 1.0, 1.0) - 273.15
	var mild := TurbopropStart.oil_target(288.15, 0.7, 0.95) - 273.15
	print("    oil: %.0f C at full power and 40 C, %.0f C in cruise at 15 C" % [hot, mild])
	if hot > 99.0:
		return "oil settles at %.0f C, over the 99 C limit" % hot
	return "" if mild > 70.0 and mild < 85.0 else "cruise oil should sit near the thermostat, 74-80 C (%.0f)" % mild


## C208-21: at about 400 ft-lb the separator in BYPASS takes 15-40 ft-lb (the check before take-off); it took nothing.
func test_separator_check_shows_a_torque_drop() -> String:
	var r := C208Rig.new()
	r.ground()
	r.h.mode = "none"
	r.f.gear.brake_left = 1.0
	r.f.gear.brake_right = 1.0
	var e := r.engine()
	var lo := 0.0
	var hi := 1.0
	for i in 7:  # find the lever for 400 ft-lb
		e.throttle = (lo + hi) * 0.5
		r.h.run(6.0)
		if e.torque / C208Rig.FTLB < 400.0:
			lo = e.throttle
		else:
			hi = e.throttle
	r.h.run(6.0)
	var normal := e.torque / C208Rig.FTLB
	e.sep_bypass = true
	r.h.run(8.0)
	var drop := normal - e.torque / C208Rig.FTLB
	print("    separator: %.0f ft-lb, BYPASS takes %.0f" % [normal, drop])
	return "" if drop > 15.0 and drop < 40.0 else "BYPASS at 400 ft-lb should take 15-40 ft-lb, takes %.0f" % drop


## C208-24: the ram air at 120 KIAS turns the gas generator enough for a relight with the igniters alone.
func test_air_start_without_the_starter() -> String:
	var e := _engine()
	var tas := 120.0 * KT * 1.13
	var p := 75262.0  # 8,000 ft
	e.running = false
	e.ng = 0.0
	e.condition = 0.0
	for i in 60 * 40:
		e.update(1.0 / 60.0, 400.0, p, 272.3, tas)
	var wind := e.ng
	e.ignition = true
	e.condition = 1.0
	var peak := 0.0
	for i in 60 * 60:
		e.update(1.0 / 60.0, 900.0, p, 272.3, tas)
		peak = maxf(peak, e.itt_k)
	print("    air start: windmilling %.1f %% Ng, then %.1f %%, ITT peak %.0f C" % [wind * 100.0, e.ng * 100.0, peak - 273.15])
	if not e.running or e.ng < 0.52 or e.hot_start:
		return "no clean relight at 120 KIAS: Ng %.1f %%, hot %s" % [e.ng * 100.0, e.hot_start]
	var slow := _engine()  # too slow: it must not come up to idle by itself
	slow.running = false
	slow.ng = 0.09
	slow.ignition = true
	slow.condition = 1.0
	for i in 60 * 40:
		slow.update(1.0 / 60.0, 300.0, p, 272.3, 60.0 * KT)
	return "" if slow.ng < 0.3 else "an air start at 60 kt should hang (Ng %.0f %%)" % (slow.ng * 100.0)


## C208-25: a weak battery cranks slower and lights hotter.
func test_weak_battery_starts_hotter() -> String:
	var got := []
	for volts in [TurbopropStart.STARTER_VOLTS, 14.0]:
		var e := _engine()
		e.cold_stop()
		e.condition = 0.0
		e.starter = true
		e.starter_volts = volts
		for i in 60 * 7:
			e.update(1.0 / 60.0, 0.0, 101325.0, 288.15, 0.0)
		var ng := e.ng
		e.condition = 1.0
		var peak := 0.0
		for i in 60 * 30:
			e.update(1.0 / 60.0, 300.0, 101325.0, 288.15, 0.0)
			peak = maxf(peak, e.itt_k)
		got.append([ng, peak])
	print("    cranking: %.1f %% Ng, ITT %.0f C; at 14 V %.1f %%, %.0f C" % [got[0][0] * 100.0, got[0][1] - 273.15, got[1][0] * 100.0,
		got[1][1] - 273.15])
	return "" if got[1][0] < got[0][0] - 0.02 and got[1][1] > got[0][1] + 5.0 else "a weak battery should crank slower and start hotter: %s" % [got]


## C208-17: balancing with one tank off is quiet; both off, one off with the other low, or one off while cranking warns.
func test_fuel_select_off_only_when_it_matters() -> String:
	_begin()
	var err := ""
	for c in [[true, true, 400.0, 400.0, false, false], [false, true, 400.0, 400.0, false, false], [false, false, 400.0, 400.0, false, true],
			[false, true, 400.0, 40.0, false, true], [false, true, 40.0, 400.0, false, false], [true, false, 400.0, 400.0, true, true]]:
		Props.set_v("controls/fuel/left_tank", c[0])
		Props.set_v("controls/fuel/right_tank", c[1])
		Props.set_v("fuel/left_kg", c[2])
		Props.set_v("fuel/right_kg", c[3])
		Props.set_v("controls/starter", c[4])
		var shown := _alerts().has("FUEL SELECT OFF")
		if shown != c[5] and err == "":
			err = "FUEL SELECT OFF %s with left / right / kg / kg / starter %s" % ["shown" if shown else "missing", c]
	_end()
	return err


func _alerts() -> Array:
	var out: Array = []
	G1000Alerts.collect(out)
	return out.map(func(a): return a[0])


## C208-22: the reservoir holds fuel, not seconds: minutes at idle, much less at power. The firewall shutoff is after it.
func test_reservoir_lasts_by_fuel_flow() -> String:
	_begin()
	var got := []
	for flow in [0.0164, 0.052]:  # LOW IDLE, near maximum continuous (kg/s)
		var fs := FuelSystem.new()
		fs._ready()
		Props.set_v("fuel/tank_kg", [300.0, 300.0])
		Props.set_v("controls/fuel/left_tank", true)
		Props.set_v("controls/fuel/right_tank", true)
		Props.set_v("controls/fuel/firewall_shutoff", false)
		fs.update(0.1)
		Props.set_v("controls/fuel/left_tank", false)
		Props.set_v("controls/fuel/right_tank", false)
		Props.set_v("engine/fuel_flow_kgs", flow)
		var t := 0.0
		var low_at := -1.0
		while Props.get_b("fuel/available") and t < 3000.0:
			fs.update(1.0)
			t += 1.0
			if low_at < 0.0 and _alerts().has("RSVR FUEL LOW"):
				low_at = t
		got.append([t, low_at])
		fs.load_state({"line": 9.0})
		Props.set_v("controls/fuel/firewall_shutoff", true)
		fs.update(0.1)
		if Props.get_b("fuel/available"):
			got.append("the shutoff did not cut the reservoir off")
		fs.free()
	_end()
	print("    reservoir: %.0f s at idle, %.0f s at power, RSVR FUEL LOW after %.0f / %.0f s" % [got[0][0], got[1][0], got[0][1], got[1][1]])
	if got.size() > 2:
		return got[2]
	if got[0][0] < 480.0 or got[0][0] > 660.0 or got[1][0] > 240.0 or got[1][0] < 120.0:
		return "should last over 5 min at idle, 2-4 min at power: %s" % [got]
	return "" if got[0][1] > 0.0 and got[1][1] > 0.0 else "RSVR FUEL LOW never came"


## C208-23: the rudder trim wheel moves the rudder.
func test_rudder_trim_moves_the_rudder() -> String:
	var out := []
	for trim in [-1.0, 0.0, 1.0]:
		var r := C208Rig.new()
		r.f.fcs.yaw_trim = trim
		r.f.set_airborne(0, 0, 1500.0, 0.0, 130.0 * KT)
		r.f.trim_level(130.0 * KT)
		r.f.fcs.yaw_trim = trim
		var sum := 0.0
		for i in 240 * 6:
			r.f.step(DT)
			sum += r.f.fcs.rudder if i >= 240 * 5 else 0.0
		out.append(rad_to_deg(sum / 240.0))
	print("    rudder with trim -1 / 0 / +1: %s deg" % [out])
	if absf(out[2] - out[0]) < 8.0:
		return "full rudder trim should move the rudder several degrees: %s" % [out]
	return "" if absf((out[0] + out[2]) * 0.5 - out[1]) < 2.0 else "not even about the middle: %s" % [out]


## C208-26, -29: 38 Ah; the standby alternator waits, then holds about 27.5 V with STBY PWR ON when the generator goes.
func test_standby_alternator_waits_for_the_generator() -> String:
	_begin()
	var err := ""
	var el := Electrical.new()
	el._ready()
	for k in ["master_bat", "master_alt", "avionics", "standby_alt"]:
		Props.set_v("controls/electrical/" + k, true)
	Props.set_v("engines/1/ng_pct", 90.0)
	Props.set_v("engines/1/running", true)
	if not is_equal_approx(float(el._p.battery_ah), 38.0):
		err = "battery %.0f Ah, the EX has 38" % el._p.battery_ah
	el.update(0.1)
	if err == "" and (Props.get_f("systems/electrical/standby_amps") > 0.0 or Props.get_f("systems/electrical/bus_volts") < 28.4):
		err = "the standby alternator works beside a healthy generator"
	Props.set_v("failures/alternator", true)
	el.update(0.1)
	var v := Props.get_f("systems/electrical/bus_volts")
	if err == "" and (v < 27.0 or v > 28.0 or not _alerts().has("STBY PWR ON")):
		err = "generator off: bus %.1f V, alerts %s" % [v, _alerts()]
	Props.set_v("controls/electrical/standby_alt", false)
	if err == "" and not _alerts().has("STBY PWR INOP"):
		err = "standby switch OFF should show STBY PWR INOP: %s" % [_alerts()]
	el.free()
	_end()
	return err


## C208-31: the autopilot engages from 80 to 175 KIAS and lets go in a stall.
func test_autopilot_speed_range_and_stall() -> String:
	var i := Gfc700Inputs.new()
	i.dt = 0.05
	for c in [[70.0, false], [82.0, true], [174.0, true], [180.0, false]]:
		i.cas = c[0] * KT
		if Gfc700Modes.new().can_engage(i) != c[1]:
			return "engage at %.0f KIAS should be %s" % c
	i.cas = 100.0 * KT
	var m := Gfc700Modes.new()
	m.press("AP", i)
	if not m.ap:
		return "did not engage at 100 KIAS"
	i.stall = true
	m.update(i)
	return "" if not m.ap else "the autopilot held on in a stall"
