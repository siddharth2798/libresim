extends RefCounted
## The Caravan's aileron trim, cabin bleed heat, starter cut-out and idle fuel (docs/knowledge/aircraft/FINDINGS_c208_2.md
## C208-23, -25, -27, -30). Book figures are the 675 shp 208B POH's; none is published for the EX. Each test fails on the
## behaviour before: no such controls, a starter that cranked for as long as the switch was held, 77 lb/h at LOW IDLE.

const KT := 0.514444
const DT := C208Rig.DT
const LB_H := 3600.0 / C208Rig.LB  # kg/s -> lb/h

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


## Bank (deg) after `secs` with the stick free, one tank `diff_kg` heavier on the left, at this aileron trim.
func _bank_after(secs: float, diff_kg: float, trim: float) -> float:
	var r := C208Rig.new()
	r.f.mb.tanks[0].contents_kg += diff_kg * 0.5
	r.f.mb.tanks[1].contents_kg -= diff_kg * 0.5
	r.f.mb.update()
	r.airborne(1500.0, 150.0)
	r.h.mode = "none"
	r.f.fcs.roll = 0.0
	r.f.fcs.roll_trim = trim
	for i in int(secs / DT):
		r.f.step(DT)
	return rad_to_deg(r.f.euler().x)


func test_aileron_trim_rolls_and_holds_a_fuel_imbalance() -> String:
	var free := _bank_after(12.0, 0.0, 0.0)
	var right := _bank_after(12.0, 0.0, 0.5)
	var left := _bank_after(12.0, 0.0, -0.5)
	var heavy := _bank_after(12.0, 250.0, 0.0)
	var held := INF
	var at := 0.0
	for t in [0.2, 0.4, 0.6, 0.8, 1.0]:
		var b := _bank_after(12.0, 250.0, t)
		if absf(b - free) < absf(held - free):
			held = b
			at = t
	print("    aileron trim: bank %.1f deg at 0, %.1f / %.1f at half left / right; 250 kg more fuel left: %.1f, %.1f with trim %.1f" % [
		free, left, right, heavy, held, at])
	if right < free + 3.0 or left > free - 3.0:
		return "half trim should bank the aircraft: %.1f / %.1f / %.1f" % [left, free, right]
	return "" if absf(held - free) < absf(heavy - free) * 0.35 else "no trim setting carries a 250 kg fuel imbalance (%.1f deg left)" % held


func test_trims_and_heat_are_offered_and_bound() -> String:
	var c208 := AircraftControls.for_def(AircraftDef.load_def("c208"))
	var c172 := AircraftControls.for_def(AircraftDef.load_def("c172"))
	var keys := KeyBindings.defaults()
	for a in ["aileron_trim_left", "aileron_trim_right", "aileron_trim_axis", "cabin_heat"]:
		if not c208.offers(a) or c172.offers(a):
			return "%s: Caravan %s, C172 %s" % [a, c208.offers(a), c172.offers(a)]
		if InputBindings.LABELS.get(a, KeyBindings.LABELS.get(a, "")) == "":
			return "%s has no name on the Controls page" % a
	for a in ["aileron_trim_left", "aileron_trim_right"]:
		if (keys[a] as Array).is_empty():
			return "%s has no default key" % a
	var offered := keys.keys().filter(func(a): return c208.offers(a))
	var clash := KeyBindings.conflicts(keys, offered)
	return "" if clash.is_empty() else "default keys clash on the Caravan: %s" % [clash]


## Torque, ITT and fuel of a settled engine: [ft-lb, deg C, lb/h, Ng].
func _run(alt_m: float, isa: float, tas: float, throttle: float, heat: bool) -> Array:
	var e := C208Rig.new().engine()
	var p := 101325.0 * pow(1.0 - 2.25577e-5 * alt_m, 5.25588)
	var t := 288.15 - 0.0065 * alt_m + isa
	e.running = true
	e.condition = 2.0
	e.throttle = throttle
	e.ng = 0.6  # below ng_self an engine without its starter runs down
	e.set("cabin_heat", heat)
	for i in 120 * 40:
		e.update(1.0 / 120.0, 1900.0, p, t, tas)
	return [e.torque / C208Rig.FTLB, e.itt_k - 273.15, e.fuel_flow_kgs * LB_H, e.ng]


func test_cabin_heat_costs_the_books_torque() -> String:
	# full lever where Ng is the limit (hot and high), climb and cruise power below the torque limit, the flat rating
	for c in [["take-off, Ng limited", 2500.0, 25.0, 0.0, 1.0, 65.0], ["climb, Ng limited", 3500.0, 10.0, 55.0, 1.0, 80.0],
			["cruise", 3000.0, 0.0, 85.0, 0.75, 80.0], ["take-off, torque limited", 0.0, 0.0, 0.0, 1.0, 0.0]]:
		var off := _run(c[1], c[2], c[3], c[4], false)
		var on := _run(c[1], c[2], c[3], c[4], true)
		print("    %s: %.0f ft-lb, heat takes %.0f; ITT %+.0f C; fuel %+.0f lb/h" % [c[0], off[0], off[0] - on[0], on[1] - off[1], on[2] - off[2]])
		if absf(off[0] - on[0] - c[5]) > 3.0:
			return "%s: heat takes %.0f ft-lb, the book has %.0f" % [c[0], off[0] - on[0], c[5]]
		if on[1] < off[1] + 5.0:
			return "%s: ITT should rise with the heat on (%.0f -> %.0f)" % [c[0], off[1], on[1]]
	return ""


func test_cabin_heat_burns_more_at_the_same_torque() -> String:
	var off := _run(3000.0, 0.0, 85.0, 0.7, false)
	var lo := 0.7
	var hi := 0.85
	for i in 12:
		var mid := (lo + hi) * 0.5
		if _run(3000.0, 0.0, 85.0, mid, true)[0] < off[0]:
			lo = mid
		else:
			hi = mid
	var on := _run(3000.0, 0.0, 85.0, hi, true)
	print("    same %.0f ft-lb: %.0f lb/h, with heat %.0f; ITT %.0f / %.0f C" % [on[0], off[2], on[2], off[1], on[1]])
	return "" if absf(on[2] - off[2] - 7.0) < 2.0 else "the book has +7 lb/h at the same torque, got %+.1f" % (on[2] - off[2])


## [peak ITT in C, hot start, Ng after 40 s, lit after s, seconds to LOW IDLE] of a start with the starter on the Electrical system.
func _start(heat: bool, hold := true) -> Array:
	_begin()
	for k in ["master_bat", "master_alt", "standby_alt"]:
		Props.set_v("controls/electrical/" + k, true)
	Props.set_v("controls/electrical/avionics", false)
	Props.set_v("controls/starter", true)
	var el := Electrical.new()
	el._ready()
	var e := C208Rig.new().engine()
	e.cold_stop()
	e.condition = 0.0
	e.set("cabin_heat", heat)
	var out := {"peak": 0.0, "idle_s": -1.0, "cut_ng": -1.0, "gen_while_held": false, "flow_min": INF, "flow_max": 0.0, "amps_after": 0.0}
	var dt := 1.0 / 60.0
	for i in 60 * 45:
		Props.set_v("engines/1/ng_pct", e.ng * 100.0)
		el.update(dt)
		if e.ng > 0.5 and not hold:
			Props.set_v("controls/starter", false)
		e.starter = Props.get_b("controls/starter") and Props.get_b("systems/electrical/starter_ok")
		if e.ng >= 0.13:
			e.condition = 1.0
		e.update(dt, 300.0, 101325.0, 288.15, 0.0)
		out.peak = maxf(out.peak, e.itt_k - 273.15)
		if e.running:
			out.flow_min = minf(out.flow_min, e.fuel_flow_kgs * LB_H)
			out.flow_max = maxf(out.flow_max, e.fuel_flow_kgs * LB_H)
			if out.cut_ng < 0.0 and not e.starter:
				out.cut_ng = e.ng * 100.0
		if out.idle_s < 0.0 and e.ng >= 0.55:
			out.idle_s = i * dt
	var alerts := []
	G1000Alerts.collect(alerts)
	out.starter_on = alerts.any(func(a): return a[0] == "STARTER ON")
	out.gen_while_held = Props.get_b("systems/electrical/generator_online")
	out.amps_after = Props.get_f("systems/electrical/battery_amps")
	out.hot = e.hot_start
	out.ng = e.ng * 100.0
	out.running = e.running
	Props.set_v("controls/starter", false)
	el.update(dt)
	out.gen_released = Props.get_b("systems/electrical/generator_online")
	Props.set_v("controls/starter", true)
	Props.set_v("engines/1/ng_pct", 0.0)
	el.update(dt)
	out.again = Props.get_b("systems/electrical/starter_ok")
	el.free()
	_end()
	return [out]


func test_heat_left_on_gives_a_hot_start() -> String:
	var off: Dictionary = _start(false)[0]
	var on: Dictionary = _start(true)[0]
	print("    start ITT peak: %.0f C, with the cabin heat on %.0f C" % [off.peak, on.peak])
	if off.hot or off.peak > 1000.0:
		return "a normal start should stay cool (%.0f C)" % off.peak
	return "" if on.hot and on.peak > 1090.0 else "heat on for a start must pass the 1,090 C limit (%.0f C)" % on.peak


func test_generator_control_unit_cuts_the_starter_at_46() -> String:
	var held: Dictionary = _start(false)[0]
	var pilot: Dictionary = _start(false, false)[0]
	print("    switch held: starter out at %.1f %% Ng, LOW IDLE after %.1f s, ITT peak %.0f C, battery %.0f A; switched off by 52 %%: %.1f s, %.0f C" % [
		held.cut_ng, held.idle_s, held.peak, held.amps_after, pilot.idle_s, pilot.peak])
	if held.cut_ng < 45.5 or held.cut_ng > 47.5:
		return "the starter should drop out at 46 %% Ng with the switch held, dropped at %.1f" % held.cut_ng
	if not held.running or held.ng < 55.0 or held.ng > 58.0 or held.idle_s < 0.0 or absf(held.idle_s - pilot.idle_s) > 1.0:
		return "the start must still reach LOW IDLE by itself: Ng %.1f %% after %.1f s" % [held.ng, held.idle_s]
	if held.gen_while_held or not held.gen_released:
		return "the generator comes on line with the switch OFF: held %s, released %s" % [held.gen_while_held, held.gen_released]
	if held.starter_on:
		return "STARTER ON must go out with the starter"
	return "" if held.again else "the next start must crank again"


func test_idle_fuel_flow_is_the_books() -> String:
	var s: Dictionary = _start(false)[0]
	var e := C208Rig.new().engine()
	var flow := []
	for c in [1.0, 2.0]:
		e.running = true
		e.condition = c
		e.throttle = 0.0
		e.ng = 0.55
		for i in 60 * 30:
			e.update(1.0 / 60.0, 500.0, 101325.0, 288.15, 0.0)
		flow.append(e.fuel_flow_kgs * LB_H)
	var kg: float = AircraftDef.load_def("c208").section("systems").fuel.line_kg
	var mins: float = kg / (flow[0] / LB_H) / 60.0
	print("    start %.0f to %.0f lb/h, LOW IDLE %.0f, HIGH IDLE %.0f; the reservoir lasts %.1f min at LOW IDLE" % [
		s.flow_min, s.flow_max, flow[0], flow[1], mins])
	if s.flow_min < 85.0 or s.flow_max > 145.0:
		return "90 to 140 lb/h during the start (POH 4-18): %.0f to %.0f" % [s.flow_min, s.flow_max]
	if mins < 8.0 or mins > 10.5:
		return "the reservoir lasts about 9 min at idle (POH 3-34): %.1f" % mins
	return "" if flow[1] > flow[0] else "HIGH IDLE must burn more than LOW IDLE: %s" % [flow]


## Climb and cruise fuel is the same line through power and core speed as before; more lever never means less fuel.
func test_idle_fuel_leaves_climb_and_cruise_alone() -> String:
	var e := C208Rig.new().engine()
	var last := 0.0
	for alt in [0.0, 3000.0]:
		last = 0.0
		for k in 21:
			var r := _run(alt, 0.0, 80.0, k / 20.0, false)
			if r[2] < last - 0.01:
				return "fuel falls from %.1f to %.1f lb/h with more lever (%.2f at %.0f m)" % [last, r[2], k / 20.0, alt]
			last = r[2]
	for ngc in [0.80, 0.9, 1.0]:
		if e.bleed.extra_fuel(ngc, 3.0e5, false) != 0.0:
			return "extra fuel at %.0f %% Ng" % (ngc * 100.0)
	var cruise := _run(1371.6, 0.0, 85.0, 0.78, false)
	print("    4,500 ft, %.0f ft-lb: %.0f lb/h, Ng %.1f %%" % [cruise[0], cruise[2], cruise[3] * 100.0])
	return ""
