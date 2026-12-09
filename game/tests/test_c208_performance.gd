extends RefCounted
## Cessna 208B Grand Caravan EX performance against the public figures in docs/C208-PLAN.md (3,995 kg MTOW, ISA, no wind).
## Each card prints what it measured. Targets are approximate (Textron product card, typical POH values).

const KT := 0.514444
const FT := 0.3048


static func _check(name: String, got: float, lo: float, hi: float) -> String:
	print("    %s: %.1f (want %.0f..%.0f)" % [name, got, lo, hi])
	return "" if got >= lo and got <= hi else "%s %.1f outside %.0f..%.0f" % [name, got, lo, hi]


## Power-idle deceleration holding height: the lowest CAS before the height goes.
func _stall(flaps: int) -> float:
	var r := C208Rig.new()
	r.airborne(1000.0, 100.0 if flaps == 0 else 85.0, flaps)
	r.f.engine.throttle = 0.0
	r.h.mode = "alt"
	r.h.target_alt = 1000.0
	var min_cas := [999.0]
	r.h.run(120.0, func():
		min_cas[0] = minf(min_cas[0], r.h.kcas())
		return r.f.altitude() < 1000.0 - 50.0 * FT)
	return min_cas[0]


func test_c208_stall_clean() -> String:
	return _check("clean stall KCAS at MTOW", _stall(0), 74.0, 82.0)


func test_c208_stall_full_flaps() -> String:
	return _check("full-flap stall KCAS at MTOW", _stall(3), 57.0, 65.0)


## Full power lever at 10,000 ft: the engine gives what the gas generator can there (about 780 shp, ITT and Ng
## limited), the Caravan's maximum cruise power.
func test_c208_cruise_10000ft() -> String:
	var r := C208Rig.new()
	var alt := 10000.0 * FT
	r.airborne(alt, 160.0)
	r.f.engine.throttle = 1.0
	r.h.mode = "alt"
	r.h.target_alt = alt
	r.h.run(240.0)
	var e := r.engine()
	print("    %.0f shp, torque %.0f ft-lb, prop %.0f rpm, Ng %.1f %%, ITT %.0f C, fuel %.0f lb/h, blade %.1f deg" % [
		r.shp(), r.torque_ftlb(), r.f.prop.rpm, e.ng * 100.0, e.itt_k - 273.15, e.fuel_flow_kgs * 3600.0 / 0.45359237,
		r.prop().blade_deg])
	var err := _check("max cruise KTAS at 10,000 ft", r.h.ktas(), 178.0, 188.0)
	if err == "" and absf(r.f.altitude() - alt) > 30.0:
		err = "did not hold 10,000 ft (%.0f ft)" % (r.f.altitude() / FT)
	return err


func test_c208_climb_sea_level() -> String:
	var r := C208Rig.new()
	r.airborne(150.0, 104.0)
	r.f.engine.throttle = 1.0
	r.h.mode = "speed"
	r.h.target_cas = 104.0 * KT
	r.h.run(30.0)
	var alt0 := r.f.altitude()
	r.h.run(30.0)
	var fpm := (r.f.altitude() - alt0) / FT * 2.0
	print("    at %.0f KCAS, %.0f shp, prop %.0f rpm, ITT %.0f C" % [r.h.kcas(), r.shp(), r.f.prop.rpm, r.engine().itt_k - 273.15])
	return _check("sea-level climb fpm at MTOW", fpm, 950.0, 1250.0)


## Flaps 20, full power against the brakes, release, rotate at 70 KIAS: ground roll to lift-off.
func test_c208_takeoff_roll() -> String:
	var r := C208Rig.new()
	var f := r.f
	f.fcs.flap_cmd = 2
	f.fcs.snap_flaps()
	r.ground()
	r.h.mode = "none"
	f.gear.brake_left = 1.0
	f.gear.brake_right = 1.0
	f.engine.throttle = 1.0
	r.h.run(10.0)
	var held := f.pos_n
	f.gear.brake_left = 0.0
	f.gear.brake_right = 0.0
	var n0 := f.pos_n
	var roll := [0.0]
	var t := [0.0]
	r.h.run(60.0, func():
		t[0] += C208Rig.DT
		f.fcs.yaw = clampf(-3.0 * f.euler().z if f.euler().z < PI else 3.0 * (TAU - f.euler().z), -1, 1)
		f.fcs.pitch = 0.5 if r.h.kcas() > 70.0 else 0.0
		if not f.gear.wow:
			roll[0] = f.pos_n - n0
			return true
		return false)
	print("    static %.0f shp, %.0f N; lift-off after %.1f s at %.0f KCAS; held %.1f m on the brakes" % [
		r.shp(), f.prop.thrust, t[0], r.h.kcas(), held])
	if roll[0] <= 0.0:
		return "never lifted off"
	return _check("take-off ground roll ft", roll[0] / FT, 1250.0, 1650.0)
