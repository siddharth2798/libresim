extends RefCounted
## M6 systems & weather tests.

const DT := 1.0 / 120.0


func _reset_props() -> void:
	for k in ["failures/alternator", "failures/battery", "failures/engine", "controls/fuel/shutoff"]:
		Props.set_v(k, false)
	for k in ["master_bat", "master_alt", "avionics"]:
		Props.set_v("controls/electrical/" + k, true)
	Props.set_v("controls/fuel/selector", 3)


func test_ten_knot_headwind_drops_ground_speed() -> String:
	var f := FDM.new()
	f.wind_ned = Vector3.ZERO
	f.set_airborne(0.0, 0.0, 300.0, 0.0, 90.0 * Units.KT)
	f.step(0.05)
	var calm := Vector2(f.velocity_ned().x, f.velocity_ned().y).length() / Units.KT
	f.wind_ned = Weather._from_dir_to_ned(0.0, 10.0 * Units.KT)
	f.set_airborne(0.0, 0.0, 300.0, 0.0, 90.0 * Units.KT)
	f.step(0.05)
	var gs := Vector2(f.velocity_ned().x, f.velocity_ned().y).length() / Units.KT
	if absf(f.vt / Units.KT - 90.0) > 2.0:
		return "airspeed %.1f" % (f.vt / Units.KT)
	if absf((calm - gs) - 10.0) > 1.5:
		return "ground speed %.1f kt calm, %.1f kt with 10 kt headwind" % [calm, gs]
	return ""


func test_sys_alternator_failure_drains_battery() -> String:
	_reset_props()
	var el := Electrical.new()
	el._ready()
	Props.set_v("engine/rpm", 2300.0)
	Props.set_v("controls/lights/landing", true)
	for i in int(5.0 / DT):
		el._physics_process(DT)
	var v_ok := Props.get_f("systems/electrical/bus_volts")
	Props.set_v("failures/alternator", true)
	var soc0 := el.soc
	for i in int(600.0 / DT):  # 10 minutes
		el._physics_process(DT)
	var v_bad := Props.get_f("systems/electrical/bus_volts")
	print("    bus %.1f V normal, %.1f V after 10 min on battery (SOC %.0f%% -> %.0f%%), LOW VOLTS %s" % [
		v_ok, v_bad, soc0 * 100.0, el.soc * 100.0, Props.get_b("systems/electrical/low_volts")])
	Props.set_v("failures/alternator", false)
	Props.set_v("controls/lights/landing", false)
	var soc1 := el.soc
	var low := Props.get_b("systems/electrical/low_volts")
	el.free()
	if v_ok < 28.0:
		return "alternator not regulating"
	if not (v_bad < 25.0 and soc1 < soc0 - 0.05):
		return "battery did not discharge"
	if not low:
		return "LOW VOLTS annunciator should be on with the alternator failed"
	return ""


## C172-8: the C172S battery is 24 V 12.75 Ah ([IM] Sec 6). With the alternator failed and about 9 A of load (base, avionics),
## a full battery is flat (bus below the 20 V "powered" line) in roughly an hour, not three (35 Ah before).
func test_sys_c172_battery_endurance() -> String:
	var snap: Dictionary = Props._p.duplicate(true)
	_reset_props()
	var el := Electrical.new()
	el._ready()
	el.soc = 1.0
	Props.set_v("engine/rpm", 0.0)
	Props.set_v("failures/alternator", true)
	var t := 0.0
	while t < 4.0 * 3600.0 and Props.get_f("systems/electrical/bus_volts", 28.0) >= 20.0:
		el._physics_process(1.0)
		t += 1.0
	el.free()
	Props._p = snap
	print("    battery alone, about 9 A: bus under 20 V after %.0f min" % (t / 60.0))
	if t < 40.0 * 60.0 or t > 100.0 * 60.0:
		return "battery alone lasts %.0f min at about 9 A (12.75 Ah: about an hour)" % (t / 60.0)
	return ""


func test_sys_fuel_starvation_stops_engine() -> String:
	_reset_props()
	var h := FdmHarness.new(2300.0)
	var fn := FdmNode.new()
	fn.fdm = h.f
	var fuel := FuelSystem.new()
	fuel._ready()
	h.f.set_airborne(0, 0, 1000.0, 0.0, 50.0)
	h.f.prop.rpm = 2400.0
	h.f.engine.throttle = 0.7
	h.mode = "alt"
	h.target_alt = 1000.0
	var run := func(sec: float):
		for i in int(sec / DT):
			fn._publish()
			fuel._physics_process(DT)
			var feed: Array = Props.get_v("fuel/feed")
			for t in feed.size():
				h.f.tank_feed[t] = feed[t]
			h.f.fuel_available = Props.get_b("fuel/available")
			h._autopilot()
			h.f.step(DT)
	run.call(5.0)
	Props.set_v("controls/fuel/shutoff", true)  # the red shutoff knob (the C172S selector has no OFF)
	run.call(3.0)
	var still := h.f.engine.running
	run.call(6.0)
	var stopped := not h.f.engine.running
	Props.set_v("controls/fuel/shutoff", false)
	run.call(3.0)
	print("    fuel shut off: running after 3 s = %s, stopped after 9 s = %s, restarts when opened = %s" % [still, stopped, h.f.engine.running])
	fn.free()
	fuel.free()
	if not still:
		return "engine stopped instantly (no line fuel)"
	if not stopped:
		return "engine kept running without fuel"
	if not h.f.engine.running:
		return "windmilling engine did not restart with fuel restored"
	return ""


func test_sys_wind_and_ridge_lift() -> String:
	_reset_props()
	var w := Weather.new()
	w._ready()
	Props.set_v("weather/turbulence", 0.0)
	Props.set_v("weather/gust_kt", 0.0)
	Props.set_v("weather/wind_dir_deg", 270.0)
	Props.set_v("weather/wind_kt", 20.0)
	var low: Vector3 = w.wind_at(10.0)
	var high: Vector3 = w.wind_at(300.0)
	print("    west wind 20 kt: at 10 m %.1f kt toward east, at 300 m %.1f kt" % [low.y / 0.5144, high.length() / 0.5144])
	if low.y < 9.0 or absf(low.x) > 1.0:
		return "wind from 270 should blow toward the east (+E)"
	if high.length() <= low.length():
		return "no wind gradient with height"
	Props.set_v("weather/aloft_kt", 5.0)
	var top := w.wind_at(1600.0).length() / 0.514444
	Props.set_v("weather/aloft_kt", 15.0)
	if top > 8.0:
		return "wind aloft should be allowed to be lighter than the surface (%.1f kt)" % top
	# ridge lift: a westerly onto the Western Ghats escarpment (rises to the east)
	var cache := TerrainTileCache.new()
	var tq := TerrainQuadtree.new()
	tq.cache = cache
	w.terrain = tq
	var best := 0.0
	for x in range(-12000, 6000, 500):  # walk east across the escarpment near Lonavala
		Props.set_v("fdm/position_enu", Vector3(x, -2000.0, 600.0))
		Props.set_v("fdm/agl_m", 100.0)
		w._physics_process(DT)
		best = maxf(best, Props.get_f("environment/ridge_lift_mps"))
	print("    strongest ridge lift on the Ghats escarpment: %.1f m/s (%.0f fpm)" % [best, best * 196.85])
	if best < 1.0 or best > 6.5:
		tq.free()
		w.free()
		return "ridge lift %.1f m/s not in a plausible 1-6 m/s range" % best
	var before := Vector2(Props.get_v("environment/wind_ned").x, Props.get_v("environment/wind_ned").y).length()
	Props.set_v("weather/wind_kt", 0.0)
	Props.set_v("weather/aloft_kt", 0.0)
	w._physics_process(DT)
	var after := Vector2(Props.get_v("environment/wind_ned").x, Props.get_v("environment/wind_ned").y).length()
	tq.free()
	w.free()
	if before > 2.0 and after < before * 0.5:
		return "a wind change arrived in one tick (%.1f -> %.1f m/s)" % [before, after]
	return ""


func test_sys_starter_engages_on_battery() -> String:
	_reset_props()
	Props.set_v("controls/electrical/master_alt", false)
	var el := Electrical.new()
	el._ready()
	el.soc = 0.8
	Props.set_v("engine/rpm", 0.0)
	Props.set_v("controls/starter", true)
	for i in 30:
		el._physics_process(DT)
	var ok := Props.get_b("systems/electrical/starter_ok")
	var v := Props.get_f("systems/electrical/bus_volts")
	Props.set_v("controls/starter", false)
	Props.set_v("controls/electrical/master_alt", true)
	el.free()
	print("    cranking on battery (SOC 80 %%): bus %.1f V, starter %s" % [v, ok])
	return "" if ok else "starter does not engage on a healthy battery (bus %.1f V)" % v


## Paused or replaying (core/sim_hold.gd), the systems that integrate over time hold: battery charge, the fuel left in the
## line after the selector is shut, heading-indicator drift. Before, they ran on through the pause: a minute on the pause
## screen drained the battery and the HI drifted.
func test_sys_hold_while_paused_or_replaying() -> String:
	var snap: Dictionary = Props._p.duplicate(true)
	_reset_props()
	Props.set_v("failures/alternator", true)  # on battery: the charge falls while running
	Props.set_v("controls/lights/landing", true)
	Props.set_v("engine/rpm", 2300.0)
	Props.set_v("fuel/tank_kg", [40.0, 40.0])
	Props.set_v("systems/vacuum/suction_inhg", 5.0)
	var el := Electrical.new()
	el._ready()
	var fuel := FuelSystem.new()
	fuel._ready()
	var f := FDM.new()
	f.set_airborne(0.0, 0.0, 500.0, 0.3, 50.0)
	var gy := GyroInstruments.new()
	gy.fdm = f
	gy._ai_spin = 1.0
	gy._hi_spin = 1.0
	gy._hi_drift_dir = 1.0
	var nodes: Array[Node] = [el, fuel, gy]
	var run := func(sec: float):
		for i in int(sec / DT):
			for n in nodes:
				n._physics_process(DT)
	run.call(1.0)
	Props.set_v("controls/fuel/shutoff", true)  # shut off: the line fuel counts down
	run.call(1.0)
	var err := ""
	for mode in [[true, false], [false, true]]:
		SimHold.publish(mode[0], mode[1])
		var held := [el.soc, fuel._line, gy._hi_offset, Props.get_f("instruments/hi_deg")]
		run.call(60.0)
		var now := [el.soc, fuel._line, gy._hi_offset, Props.get_f("instruments/hi_deg")]
		if now != held:
			err = "%s: battery, line fuel, HI drift, HI reading %s -> %s over 60 s held" % ["paused" if mode[0] else "replaying", held, now]
			break
	SimHold.publish(false, false)
	var before := [el.soc, fuel._line, gy._hi_offset]
	run.call(10.0)
	if err == "" and not (el.soc < before[0] and fuel._line < before[1] and gy._hi_offset != before[2]):
		err = "running again, they must move: battery %.5f -> %.5f, line %.2f -> %.2f s, HI drift %.5f -> %.5f" % [
			before[0], el.soc, before[1], fuel._line, before[2], gy._hi_offset]
	for n in nodes:
		n.free()
	Props._p = snap
	return err
