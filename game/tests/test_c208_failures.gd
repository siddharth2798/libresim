extends RefCounted
## Turboprop engine and propeller failures that need the flight model (fdm/turboprop_faults.gd), on the Cessna 208B:
## oil-pressure loss, hot section, propeller governor failing fine (overspeed governor) and coarse. 208B POH p. 3-40, 7-59.

const KT := 0.514444
const FT := 0.3048
const PSI := 6894.76
const IDS := ["oil_pressure", "itt_hot", "prop_governor_fine", "prop_governor_coarse"]


## Level cruise at 5,000 ft, 150 KIAS, 1,600 ft-lb held by the rig.
func _cruise() -> C208Rig:
	var r := C208Rig.new()
	r.airborne(5000.0 * FT, 150.0)
	r.h.mode = "alt"
	r.h.target_alt = 5000.0 * FT
	r.h.run(20.0, func():
		r.hold_torque(1600.0)
		return false)
	return r


## failures/<id> reach the engine through FdmTurbopropProps.read (engine 2 would read failures/<id>_2).
func test_c208_failure_props_reach_the_engine() -> String:
	var r := C208Rig.new()
	var old := IDS.map(func(id): return Props.get_v("failures/" + id))
	for id in IDS:
		Props.set_v("failures/" + id, true)
	FdmTurbopropProps.read(r.f)
	var fa := r.engine().faults
	var ok := fa.oil_pressure and fa.itt_hot and fa.gov_fine and fa.gov_coarse
	for i in IDS.size():
		Props.set_v("failures/" + IDS[i], old[i] if old[i] != null else false)
	FdmTurbopropProps.read(r.f)
	if not ok or fa.oil_pressure or fa.gov_fine:
		return "failure props not read / not cleared"
	for id in IDS:
		if not id in AircraftDef.load_def("c208").section("failures").get("add", []):
			return "c208 failures.add lacks %s" % id
	return ""


## Oil gone: the pressure falls below 15 psi within half a minute, the blades creep toward feather (rpm falls), the power
## sags, and at cruise power the gas generator seizes within a few minutes and will not relight.
func test_c208_oil_pressure_loss() -> String:
	var r := _cruise()
	var e := r.engine()
	var psi0 := e.oil_press_pa / PSI
	e.faults.oil_pressure = true
	r.h.run(30.0, func():
		r.hold_torque(1600.0)
		return false)
	var psi30 := e.oil_press_pa / PSI
	var t := [30.0]
	r.h.run(400.0, func():
		t[0] += C208Rig.DT
		r.hold_torque(1600.0)
		return e.faults.seized)
	r.h.run(2.0)
	print("    oil %.0f -> %.0f psi after 30 s; seized after %.0f s (blade %.1f deg, %.0f rpm, running %s)" % [
		psi0, psi30, t[0], r.prop().blade_deg, r.f.prop.rpm, e.running])
	if psi30 > 15.0:
		return "oil pressure should be below 15 psi after 30 s (%.0f)" % psi30
	if not e.faults.seized or e.running or t[0] < 90.0:
		return "the engine should run on for a while, then seize (seized %s after %.0f s)" % [e.faults.seized, t[0]]
	e.ignition = true
	r.h.run(10.0)
	return "" if not e.running and e.ng < 0.05 else "a seized engine must not relight (Ng %.2f)" % e.ng


## Hot section: at the same power lever, less power and about 110 K more ITT.
func test_c208_hot_section() -> String:
	var r := C208Rig.new()
	r.airborne(5000.0 * FT, 150.0)
	r.h.mode = "alt"
	r.h.target_alt = 5000.0 * FT
	r.f.engine.throttle = 0.7
	r.h.run(20.0)
	var p0 := r.shp()
	var itt0 := r.itt_c()
	r.engine().faults.itt_hot = true
	r.h.run(20.0)
	print("    hot section: %.0f -> %.0f shp, ITT %.0f -> %.0f C" % [p0, r.shp(), itt0, r.itt_c()])
	if r.shp() > p0 * 0.85 or r.itt_c() < itt0 + 80.0:
		return "hot section should cost power and raise ITT (%.0f -> %.0f shp, %.0f -> %.0f C)" % [p0, r.shp(), itt0, r.itt_c()]
	return ""


## Governor fails fine at cruise: the propeller overspeeds to the overspeed governor (1,980 rpm), never to the 2,090 rpm
## transient limit, also with the power pulled to idle in a 170 KIAS descent (windmilling).
func test_c208_governor_fails_fine() -> String:
	var r := _cruise()
	r.engine().faults.gov_fine = true
	var hi := [0.0]
	r.h.run(20.0, func():
		r.hold_torque(1600.0)
		hi[0] = maxf(hi[0], r.f.prop.rpm)
		return false)
	var cruise_rpm := r.f.prop.rpm
	r.f.engine.throttle = 0.0
	r.h.mode = "speed"
	r.h.target_cas = 170.0 * KT
	r.h.run(30.0, func():
		hi[0] = maxf(hi[0], r.f.prop.rpm)
		return false)
	print("    governor fine: cruise %.0f rpm, idle dive %.0f rpm at %.0f KCAS, peak %.0f rpm, blade %.1f deg" % [
		cruise_rpm, r.f.prop.rpm, r.h.kcas(), hi[0], r.prop().blade_deg])
	if cruise_rpm < 1930.0 or hi[0] > 2090.0 or r.f.prop.rpm < 1930.0:
		return "overspeed held between 1,930 and 2,090 rpm (cruise %.0f, dive %.0f, peak %.0f)" % [cruise_rpm, r.f.prop.rpm, hi[0]]
	return ""


## Governor fails coarse: the blades go toward feather, the rpm and the thrust fall.
func test_c208_governor_fails_coarse() -> String:
	var r := _cruise()
	var t0 := r.f.prop.thrust
	r.engine().faults.gov_coarse = true
	r.h.run(40.0, func():
		r.hold_torque(1600.0)
		return false)
	print("    governor coarse: blade %.1f deg, %.0f rpm, thrust %.0f -> %.0f N" % [r.prop().blade_deg, r.f.prop.rpm, t0, r.f.prop.thrust])
	if r.prop().blade_deg < 60.0 or r.f.prop.rpm > 1500.0 or r.f.prop.thrust > 0.5 * t0:
		return "governor failed coarse should coarsen the blades and cut rpm and thrust"
	return ""
