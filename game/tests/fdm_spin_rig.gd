class_name FdmSpinRig
extends RefCounted
## A C172 spin flown in the pure FDM (tests/test_aero_extra.gd, and by hand: debug output with print_each):
## power idle, 2000 m, wings level at 65 KCAS, then full aft stick and full left rudder (pro-spin) for `spin_s` seconds,
## then the standard recovery (PARE: idle, ailerons neutral, full right rudder, stick forward of neutral) for `recover_s`.
## Returns {spin_r_dps (mean yaw rate over the last 4 s of the spin, + right), spin_alpha (mean alpha, rad, same span),
## recovered_r_dps (yaw rate at the end), recovered_alpha, alt_lost_m, crashed}.

const DT := 1.0 / 120.0
const KT := 0.514444


static func fly(with_extra: bool, spin_s := 10.0, recover_s := 8.0, trace := false) -> Dictionary:
	var f := FDM.new(AircraftDef.load_def("c172"))
	if not with_extra:
		f.aero.aero_extra = null
	f.fcs.roll_stability = 0.0
	f.engine.mixture = 1.0
	f.set_airborne(0, 0, 2000.0, 0.0, 65.0 * KT * 1.1)
	f.prop.rpm = 2300.0
	f.trim_level(65.0 * KT * 1.1)
	f.set_throttle(0.0)
	var alt0 := f.altitude()
	var r_sum := 0.0
	var a_sum := 0.0
	var n := 0
	var t := 0.0
	while t < spin_s + recover_s and not f.damage.crashed:
		var spinning := t < spin_s
		f.fcs.pitch = 1.0 if spinning else -0.5
		f.fcs.yaw = -1.0 if spinning else 1.0
		f.fcs.roll = 0.0
		f.step(DT)
		t += DT
		if trace and fmod(t, 1.0) < DT:
			var e := f.euler()
			print("  t %4.1f  alpha %5.1f  p %6.1f  q %5.1f  r %6.1f deg/s  bank %6.1f  pitch %6.1f  %4.0f KCAS  alt %5.0f m" % [
				t, rad_to_deg(f.alpha), rad_to_deg(f.w_b.x), rad_to_deg(f.w_b.y), rad_to_deg(f.w_b.z), rad_to_deg(e.x),
				rad_to_deg(e.y), f.cas / KT, f.altitude()])
		if spinning and t > spin_s - 4.0:
			r_sum += f.w_b.z
			a_sum += f.alpha
			n += 1
	return {"spin_r_dps": rad_to_deg(r_sum / maxf(n, 1)), "spin_alpha": a_sum / maxf(n, 1),
		"recovered_r_dps": rad_to_deg(f.w_b.z), "recovered_alpha": f.alpha, "alt_lost_m": alt0 - f.altitude(),
		"crashed": f.damage.crashed}
