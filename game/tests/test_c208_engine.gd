extends RefCounted
## PT6A-style turboprop (fdm/engine_turboprop.gd) and its governed, reversible propeller (fdm/propeller_governed.gd)
## on the Cessna 208B: start sequence, hot start, governor, feather, reverse, flat rating, saved state.

const KT := 0.514444
const DT := C208Rig.DT


## Parked, brakes on, cold and dark (engine stopped, propeller feathered).
func _cold() -> C208Rig:
	var r := C208Rig.new()
	r.ground()
	r.engine().cold_stop()
	r.engine().condition = 0.0
	r.h.mode = "none"
	r.f.gear.brake_left = 1.0
	r.f.gear.brake_right = 1.0
	return r


func test_c208_start_sequence() -> String:
	var r := _cold()
	var e := r.engine()
	r.h.run(3.0)
	if e.running or e.ng > 0.001:
		return "nothing turns before the starter (Ng %.3f)" % e.ng
	e.starter = true
	var t := [0.0]
	r.h.run(30.0, func():
		t[0] += DT
		return e.ng >= 0.13)
	if e.ng < 0.13 or e.running:
		return "the starter should reach 13 %% Ng unlit (Ng %.3f after %.1f s, running %s)" % [e.ng, t[0], e.running]
	print("    starter: 13 %% Ng after %.1f s" % t[0])
	e.condition = 1.0  # LOW IDLE: fuel on
	var peak := [0.0]
	var lit := [-1.0]
	t[0] = 0.0
	r.h.run(60.0, func():
		t[0] += DT
		peak[0] = maxf(peak[0], e.itt_k)
		if e.running and lit[0] < 0.0:
			lit[0] = t[0]
		if e.ng > 0.50:
			e.starter = false  # starter off above 50 %
		return false)
	var ng := e.ng * 100.0
	print("    light-off after %.2f s, start ITT peak %.0f C, then Ng %.1f %%, ITT %.0f C, prop %.0f rpm, blade %.1f deg, oil %.0f psi" % [
		lit[0], peak[0] - 273.15, ng, e.itt_k - 273.15, r.f.prop.rpm, r.prop().blade_deg, e.oil_press_pa / 6894.76])
	if lit[0] < 0.0 or lit[0] > 1.0:
		return "fuel at 13 %% Ng with the igniters on must light at once (lit after %.2f s)" % lit[0]
	if peak[0] - 273.15 > 1000.0 or peak[0] - 273.15 < 600.0 or e.hot_start:
		return "a normal start peaks between 600 and 1,000 C ITT (%.0f C, hot start %s)" % [peak[0] - 273.15, e.hot_start]
	if not e.running or ng < 55.0 or ng > 58.0:
		return "should settle at LOW IDLE, 55 %% Ng minimum (TCDS IM.A.226), ~56 %% (%.1f %%, running %s)" % [ng, e.running]
	if e.itt_k - 273.15 > 700.0:
		return "idle ITT limit 700 C (TCDS): %.0f C" % (e.itt_k - 273.15)
	if r.prop().feathered() or r.f.prop.rpm < 500.0:
		return "the propeller should come out of feather and turn at ground idle (%.0f rpm, blade %.1f)" % [r.f.prop.rpm, r.prop().blade_deg]
	e.condition = 2.0
	r.h.run(15.0)
	if absf(e.ng * 100.0 - 65.0) > 2.0:
		return "HIGH IDLE should hold ~65 %% Ng (%.1f %%)" % (e.ng * 100.0)
	e.condition = 0.0
	r.h.run(40.0)
	return "" if not e.running and e.ng < 0.1 and e.fuel_flow_kgs == 0.0 else "CUTOFF must stop the engine (Ng %.2f)" % e.ng


func test_c208_hot_start_when_fuel_early() -> String:
	var r := _cold()
	var e := r.engine()
	e.condition = 1.0  # fuel on before the starter: it reaches the engine below 12 % Ng
	e.starter = true
	var peak := [0.0]
	r.h.run(25.0, func():
		peak[0] = maxf(peak[0], e.itt_k)
		return false)
	print("    early fuel: ITT peak %.0f C, hot start %s, running %s" % [peak[0] - 273.15, e.hot_start, e.running])
	if peak[0] - 273.15 <= 1090.0 or not e.hot_start:
		return "fuel at ~8 %% Ng should hot-start (peak %.0f C)" % (peak[0] - 273.15)
	var dry := _cold()
	dry.engine().starter = true
	dry.engine().condition = 1.0
	dry.f.fuel_available = false  # the FDM sets fuel_ok from the tanks every step
	dry.h.run(10.0)
	return "" if not dry.engine().running else "no fuel, no light-off"


func test_c208_governor_holds_1900() -> String:
	var r := C208Rig.new()
	r.airborne(1500.0, 140.0)
	r.h.mode = "alt"
	r.h.target_alt = 1500.0
	r.h.run(10.0)
	var rpm0 := r.f.prop.rpm
	var lo := [INF]
	var hi := [0.0]
	r.f.engine.throttle = 1.0  # a power step: the governor coarsens the blade
	r.h.run(20.0, func():
		lo[0] = minf(lo[0], r.f.prop.rpm)
		hi[0] = maxf(hi[0], r.f.prop.rpm)
		return false)
	print("    trimmed %.0f rpm; power step to %.0f shp: %.0f..%.0f rpm, now %.0f rpm at blade %.1f deg" % [
		rpm0, r.shp(), lo[0], hi[0], r.f.prop.rpm, r.prop().blade_deg])
	if absf(rpm0 - 1900.0) > 10.0 or absf(r.f.prop.rpm - 1900.0) > 10.0 or hi[0] > 1960.0 or lo[0] < 1850.0:
		return "governor should hold 1,900 rpm through a power step (%.0f..%.0f, now %.0f)" % [lo[0], hi[0], r.f.prop.rpm]
	r.engine().prop_lever = 0.1  # MIN: 1,600 rpm
	r.h.run(15.0)
	print("    prop lever MIN: %.0f rpm" % r.f.prop.rpm)
	return "" if absf(r.f.prop.rpm - 1600.0) < 15.0 else "prop lever MIN should govern 1,600 rpm (%.0f)" % r.f.prop.rpm


func test_c208_feather_cuts_windmill_drag() -> String:
	var r := C208Rig.new()
	r.airborne(1500.0, 110.0)
	var e := r.engine()
	e.failed = true  # engine failure: the propeller windmills, governed
	r.f.engine.throttle = 0.0
	r.h.mode = "alt"
	r.h.target_alt = 1500.0
	r.h.run(8.0)
	var windmill := r.f.prop.thrust
	var wm_rpm := r.f.prop.rpm
	e.prop_lever = 0.0  # FEATHER
	r.h.run(15.0)
	print("    windmilling %.0f rpm, %.0f N; feathered %.0f rpm, %.0f N, blade %.1f deg" % [
		wm_rpm, windmill, r.f.prop.rpm, r.f.prop.thrust, r.prop().blade_deg])
	if windmill > -300.0:
		return "a windmilling propeller drags hard (%.0f N)" % windmill
	if not r.prop().feathered() or r.f.prop.rpm > 400.0:
		return "FEATHER: blade %.1f deg, %.0f rpm" % [r.prop().blade_deg, r.f.prop.rpm]
	return "" if r.f.prop.thrust > windmill / 3.0 else "feathered drag %.0f N should be under a third of windmilling %.0f N" % [r.f.prop.thrust, windmill]


func test_c208_reverse_thrust() -> String:
	var r := C208Rig.new()
	r.ground()
	r.h.mode = "none"
	r.f.gear.brake_left = 1.0
	r.f.gear.brake_right = 1.0
	var e := r.engine()
	r.h.run(8.0)
	var idle := r.f.prop.thrust
	e.reverse = 0.5  # beta: ground fine pitch, about zero thrust
	r.h.run(8.0)
	var beta := r.f.prop.thrust
	e.reverse = 1.0  # full reverse
	r.h.run(10.0)
	var still := r.f.prop.thrust  # at a standstill only reverse_speed_table's share of it pushes (Powerplant.reverse_share)
	r.f.v_b = Vector3(20.0, 0.0, 0.0)  # rolling out at about 40 kt: all of it
	r.h.run(0.1)
	var rev := r.f.prop.thrust
	print("    idle %.0f N, beta %.0f N, full reverse %.0f N at 20 m/s (%.0f N standing) at %.0f rpm, %.0f shp, Ng %.1f %%, blade %.1f deg" % [
		idle, beta, rev, still, r.f.prop.rpm, r.shp(), e.ng * 100.0, r.prop().blade_deg])
	if idle < 300.0 or absf(beta) > 0.5 * idle:
		return "idle pushes forward, beta (ground fine) about nothing: %.0f / %.0f N" % [idle, beta]
	if rev > -3000.0 or r.f.prop.rpm > 1825.0:  # the reverse Np limit (it settled at 1,834 before)
		return "full reverse should pull back hard with the rpm held down (%.0f N at %.0f rpm)" % [rev, r.f.prop.rpm]
	return "" if still < 0.0 and still > 0.5 * rev else "standing, reverse should push back only a little: %.0f N (%.0f N rolling)" % [still, rev]


## Full lever on the brakes, sea level, ISA and ISA +24 K (39 C, the PT6A-140's take-off flat-rating temperature,
## EASA TCDS IM.E.094): 867 shp = 2,397 ft-lb at 1,900 rpm both days, inside the take-off limits of TCDS IM.A.226
## (ITT 820 C at ISA; the engine's own 850 C on the hot day; Ng 103.7 %).
func test_c208_flat_rated_take_off_power() -> String:
	for dev in [0.0, 24.0]:
		var r := C208Rig.new()
		r.isa_dev(dev)
		r.ground()
		r.h.mode = "none"
		r.f.gear.brake_left = 1.0
		r.f.gear.brake_right = 1.0
		r.f.engine.throttle = 1.0
		r.h.run(15.0)
		var e := r.engine()
		print("    ISA%+.0f take-off power: %.0f shp, %.0f ft-lb at %.0f rpm, Ng %.1f %%, ITT %.0f C, fuel %.0f lb/h" % [
			dev, r.shp(), r.torque_ftlb(), r.f.prop.rpm, e.ng * 100.0, r.itt_c(), r.fuel_pph()])
		if absf(r.torque_ftlb() - 2397.0) > 40.0 or absf(r.f.prop.rpm - 1900.0) > 15.0:
			return "full lever at sea level is the flat rating, 2,397 ft-lb at 1,900 rpm (%.0f ft-lb, %.0f rpm)" % [r.torque_ftlb(), r.f.prop.rpm]
		var itt_lim := 820.0 if dev == 0.0 else 850.0
		if r.itt_c() > itt_lim or e.ng > 1.037 + 1e-6 or r.itt_c() < itt_lim - 120.0:
			return "ITT %.0f C (limit %.0f), Ng %.1f %% (103.7)" % [r.itt_c(), itt_lim, e.ng * 100.0]
	return ""


## Above the flat-rating altitude the gas generator runs out first: at 10,000 ft ISA full lever reaches Ng 103.7 % and
## ITT goes past the 805 C maximum-cruise limit (the PT6A-140's hydromechanical fuel control has no ITT limiter: the
## pilot sets torque by ITT there; TCDS IM.A.226 C.5.3). The 805 C point itself is about 700 shp (test_c208_performance).
func test_c208_itt_limits_power_at_altitude() -> String:
	var r := C208Rig.new()
	r.airborne(10000.0 * 0.3048, 160.0)
	r.h.mode = "alt"
	r.h.target_alt = 10000.0 * 0.3048
	r.f.engine.throttle = 1.0
	r.h.run(30.0)
	var e := r.engine()
	print("    10,000 ft full lever: %.0f shp, %.0f ft-lb, Ng %.1f %%, ITT %.0f C" % [r.shp(), r.torque_ftlb(), e.ng * 100.0, r.itt_c()])
	if r.torque_ftlb() > 2397.0 or r.shp() < 700.0 or e.ng < 1.03:
		return "full lever at 10,000 ft: Ng-limited near 103.7 %%, under the flat rating (%.0f shp, Ng %.1f %%)" % [r.shp(), e.ng * 100.0]
	if r.itt_c() < 805.0 or r.itt_c() > 1090.0:
		return "full lever at 10,000 ft should pass the 805 C max-cruise ITT (%.0f C)" % r.itt_c()
	return ""


func test_c208_saved_state_round_trip() -> String:
	var a := C208Rig.new()
	a.airborne(1500.0, 140.0)
	a.h.mode = "none"  # no autopilot: its integrators are not part of the saved state
	a.engine().prop_lever = 0.6
	a.h.run(3.0)
	var d: Dictionary = JSON.parse_string(JSON.stringify(Situation.capture_fdm(a.f), "", false, true))
	var b := C208Rig.new()
	b.ground()
	b.h.mode = "none"
	Situation.apply_fdm(b.f, d)
	if absf(b.prop().blade_deg - a.prop().blade_deg) > 1e-9 or absf(b.engine().ng - a.engine().ng) > 1e-12 \
			or absf(b.engine().prop_lever - 0.6) > 1e-12:
		return "turboprop state not restored (blade %.3f vs %.3f, Ng %.4f vs %.4f)" % [b.prop().blade_deg, a.prop().blade_deg, b.engine().ng, a.engine().ng]
	a.h.run(2.0)
	b.h.run(2.0)
	var dp := Vector3(a.f.pos_n - b.f.pos_n, a.f.pos_e - b.f.pos_e, a.f.pos_d - b.f.pos_d).length()
	return "" if dp < 1e-6 else "restored Caravan diverged by %.9f m" % dp
