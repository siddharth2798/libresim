extends RefCounted
## Cessna 208B stalls past the POH's wings-level row: accelerated (banked) stalls against POH Fig 5-6, the stall warning
## margin per flap setting, the break (docile wings level, a wing drop when uncoordinated) and the incipient spin with its
## recovery (aircraft/c208/aero_extra.json post_stall). Sources and tolerances: docs/C208-DATA.md "Stalls and spins".

const KT := 0.514444
const FT := 0.3048
const LB := 0.45359237
const FLAPS_DEG := [0.0, 10.0, 20.0, 30.0]
const VS_AFT := [78.0, 69.0, 63.0, 60.0]  # POH Fig 5-6, 8,750 lb, most rearward CG, wings level, KCAS


static func _check(name: String, got: float, want: float, tol: float) -> String:
	print("    %s: sim %.1f, book %.1f (%+.1f %%, tolerance %.0f %%)" % [name, got, want, (got / want - 1.0) * 100.0, tol * 100.0])
	return "" if absf(got - want) <= absf(want) * tol else "%s %.1f outside %.0f %% of %.1f" % [name, got, tol * 100.0, want]


## Power idle once it can't hold the entry, slowing at about 1 kt/s in a level turn at `bank_deg`, coordinated
## (rudder on the sideslip), ailerons holding the bank, unless `rudder` is set: then from the break (alpha past 0.28 rad,
## the clean CLmax) that rudder is held and the ailerons go neutral (a boot of rudder at the stall, hands off). The stall
## as the cards define it: the lowest CAS before 50 ft is lost (below the entry, or below the height where the warning
## came on if the turn had sagged), or before the bank departs 20 deg from the target (the wing drop of the break).
## post_stall false: aero_extra.json's post_stall section left out (the tables alone, clamped past the stall).
## Returns {vs (KCAS), warn (KCAS where the stall warning came on), bank_dev (deg, the largest), alpha (deg at the end)}.
static func fly_stall(flaps: int, bank_deg: float, rudder := NAN, post_stall := true, trace := false) -> Dictionary:
	var r := C208Rig.new(8750.0 * LB, 0.403, true)  # the POH's detents: its stalls are at 0 / 10 / 20 / 30 deg
	if not post_stall:
		r.f.aero.aero_extra.post_stall = {}
	var f := r.f
	var vs_book: float = VS_AFT[flaps] / sqrt(cos(deg_to_rad(bank_deg)))
	var v0 := minf(vs_book + 25.0, 145.0 if flaps < 2 else 120.0)
	r.airborne(2000.0, v0, flaps)
	f.fcs.roll_stability = 0.0
	r.h.mode = "none"
	var alt0 := f.altitude()
	var bank := deg_to_rad(bank_deg)
	var st := {"t": 0.0, "i_pitch": 0.0, "i_beta": 0.0, "min": 999.0, "warn": 0.0, "dev": 0.0, "brk": false, "p": 0.0, "ref": INF}
	var warn_alpha := f.aero.stall_warning_alpha(f.fcs.flap_deg)
	r.h.run(200.0, func():
		st.t += C208Rig.DT
		var e := f.euler()
		var phi_t := bank * clampf(st.t / 6.0, 0.0, 1.0)  # roll in over 6 s
		var settling: bool = st.t < 12.0
		var target: float = v0 if settling else v0 - (st.t - 12.0)  # the POH entry: 1 kt/s
		r.hold_torque(maxf((target * KT - f.cas) * 3000.0 + 400.0, 0.0))
		# level: pitch to the flight path the altitude error asks for (theta = gamma + alpha cos phi)
		var vs := -f.velocity_ned().z
		var gamma := clampf(0.004 * (alt0 - f.altitude()) - 0.02 * vs, -0.1, 0.15)
		var err := minf(gamma + f.alpha * cos(e.x), 0.3) - e.y  # pitch attitude at most 17 deg, as the cards' harness
		st.i_pitch = clampf(st.i_pitch + err * C208Rig.DT, -2.0, 2.0)
		f.fcs.pitch = clampf(3.0 * err + 1.5 * st.i_pitch - 0.6 * f.w_b.y, -1.0, 1.0)
		st.brk = st.brk or (not settling and f.alpha > 0.28)  # at the break (the clean wing's CLmax)
		f.fcs.roll = 0.0 if st.brk and not is_nan(rudder) else clampf(2.5 * (phi_t - e.x) - 0.6 * f.w_b.x, -1.0, 1.0)
		st.i_beta = clampf(st.i_beta + f.beta * C208Rig.DT, -0.5, 0.5)
		f.fcs.yaw = clampf(4.0 * f.beta + 3.0 * st.i_beta, -1.0, 1.0) if is_nan(rudder) or not st.brk else rudder
		if settling:
			return false
		var kcas := f.cas / KT
		if trace and fmod(st.t, 1.0) < C208Rig.DT:
			print("  t %4.1f %5.1f KCAS alpha %5.1f bank %5.1f pitch %5.1f beta %5.1f n %4.2f elev %5.2f ail %5.2f rud %5.2f dh %4.0f ft" % [
				st.t, kcas, rad_to_deg(f.alpha), rad_to_deg(e.x), rad_to_deg(e.y), rad_to_deg(f.beta), f.load_factor,
				f.fcs.pitch, f.fcs.roll, f.fcs.yaw, (f.altitude() - alt0) / FT])
		st.min = minf(st.min, kcas)
		if st.warn == 0.0 and f.alpha > warn_alpha:
			st.warn = kcas
			st.ref = f.altitude()
		elif f.alpha < warn_alpha and not st.brk:  # a blip in the entry: the warning that counts stays on to the stall
			st.warn = 0.0
			st.ref = INF
		st.dev = maxf(st.dev, absf(rad_to_deg(e.x - phi_t)))
		if st.brk:
			st.p = maxf(st.p, absf(rad_to_deg(f.w_b.x)))
		return f.altitude() < minf(alt0, st.ref) - 50.0 * FT or st.dev > 20.0)
	return {"vs": st.min, "warn": st.warn, "bank_dev": st.dev, "roll_rate": st.p, "alpha": rad_to_deg(f.alpha)}


## POH Fig 5-6 (8,750 lb, idle, most rearward CG, KCAS), the bank columns: 30 / 45 / 60 deg = the wings-level speed x
## 1 / sqrt(cos bank) (UP 84 / 93 / 110, 10 deg 74 / 82 / 98, 20 deg 68 / 75 / 89, FULL 64 / 71 / 85). Tolerance 6 %:
## the bank columns are computed, not flown, and the turn's entry adds the roll and the load factor to the cards' 5 %.
func test_c208_stall_in_a_turn() -> String:
	var err := ""
	for flaps in 4:
		for bank in [30.0, 45.0, 60.0]:
			var s := fly_stall(flaps, bank)
			var want: float = round(VS_AFT[flaps] / sqrt(cos(deg_to_rad(bank))))
			var e := _check("stall KCAS flaps %d, %.0f deg bank" % [FLAPS_DEG[flaps], bank], s.vs, want, 0.06)
			err = e if err == "" else err
	return err


## FAR 23.207(c): the warning comes at least 5 kt above the stall (Cessna's 5 to 10 kt); for every flap setting, wings
## level and in a 45 deg turn (the vane sees alpha, so the margin is the same share of the stall speed in a turn).
func test_c208_stall_warning_margin() -> String:
	for flaps in 4:
		for bank in [0.0, 45.0]:
			var s := fly_stall(flaps, bank)
			var margin: float = s.warn - s.vs
			print("    flaps %d, %.0f deg bank: warning at %.1f KCAS, stall %.1f: %.1f kt early" % [FLAPS_DEG[flaps], bank, s.warn, s.vs, margin])
			if s.warn == 0.0 or margin < 5.0 or margin > (10.0 if bank == 0.0 else 13.0):
				return "flaps %d, %.0f deg: warning %.1f kt above the stall (want 5..10 wings level)" % [FLAPS_DEG[flaps], bank, margin]
	return ""


## The break: wings level and coordinated it is docile (the bank stays within 10 deg to the 50 ft loss, the pilot
## holding wings level); a boot of left rudder at the break (half travel, ailerons neutral) drops the wing past 20 deg,
## rolling at least 1.3 x as fast as the tables alone (their Clp still damps the roll past the stall).
func test_c208_stall_break() -> String:
	for flaps in [0, 3]:
		var level := fly_stall(flaps, 0.0)
		var skid := fly_stall(flaps, 0.0, -0.5)
		var old := fly_stall(flaps, 0.0, -0.5, false)
		print("    flaps %d: coordinated bank within %.1f deg (alpha %.1f); half left rudder at the break: wing drop %.1f deg at %.0f deg/s (tables alone %.1f deg, %.0f deg/s)" % [
			FLAPS_DEG[flaps], level.bank_dev, level.alpha, skid.bank_dev, skid.roll_rate, old.bank_dev, old.roll_rate])
		if level.bank_dev > 10.0:
			return "flaps %d wings-level stall rolled %.1f deg" % [FLAPS_DEG[flaps], level.bank_dev]
		if skid.bank_dev < 20.0 or skid.roll_rate < old.roll_rate * 1.3:
			return "flaps %d rudder at the break: wing drop %.1f deg at %.0f deg/s (tables alone %.0f deg/s)" % [
				FLAPS_DEG[flaps], skid.bank_dev, skid.roll_rate, old.roll_rate]
	return ""


## Pro-spin (full aft stick, full left rudder, idle) for `spin_s`, then the standard recovery (idle, ailerons neutral,
## full right rudder, stick forward) for `recover_s`. Returns {r_dps (mean yaw rate over the last 2 s of the entry),
## alpha (deg, same span), recovered_r_dps, recovered_alpha (deg), alt_lost_m (entry to the end), turns, crashed}.
static func fly_spin(post_stall := true, spin_s := 6.0, recover_s := 6.0, trace := false) -> Dictionary:
	var r := C208Rig.new(8750.0 * LB, 0.403)
	var f := r.f
	r.airborne(2500.0, 85.0)
	if not post_stall:
		f.aero.aero_extra.post_stall = {}
	f.fcs.roll_stability = 0.0
	r.h.mode = "none"
	var alt0 := f.altitude()
	var acc := {"t": 0.0, "r": 0.0, "a": 0.0, "n": 0, "psi": 0.0, "last": 0.0, "stopped": -1.0}
	r.h.run(spin_s + recover_s, func():
		acc.t += C208Rig.DT
		var spinning: bool = acc.t < spin_s
		f.engine.throttle = 0.0
		if spinning:
			f.fcs.pitch = 1.0
			f.fcs.yaw = -1.0
		elif acc.stopped < 0.0:  # opposite rudder, stick forward, until the rotation stops
			f.fcs.pitch = -0.5
			f.fcs.yaw = 1.0
			if absf(acc.last) < deg_to_rad(10.0) and f.alpha < 0.26:
				acc.stopped = acc.t - spin_s
		else:  # rudder neutral, ease out of the dive (about 2 g at most)
			f.fcs.yaw = clampf(4.0 * f.beta, -1.0, 1.0)
			f.fcs.pitch = clampf(0.5 * (2.0 - f.load_factor), -0.5, 0.6)
		f.fcs.roll = 0.0
		if trace and fmod(acc.t, 0.5) < C208Rig.DT:
			var e := f.euler()
			print("  t %4.1f alpha %5.1f p %6.1f q %5.1f r %6.1f deg/s bank %6.1f pitch %6.1f %4.0f KCAS alt %5.0f" % [acc.t,
				rad_to_deg(f.alpha), rad_to_deg(f.w_b.x), rad_to_deg(f.w_b.y), rad_to_deg(f.w_b.z), rad_to_deg(e.x),
				rad_to_deg(e.y), f.cas / KT, f.altitude()])
		var rate: float = (Basis(f.q) * f.w_b).z  # rotation about the vertical, + right (a steep spin shows it as roll)
		if spinning:
			acc.psi += rate * C208Rig.DT
		if spinning and acc.t > spin_s - 2.0:
			acc.r += rate
			acc.a += f.alpha
			acc.n += 1
		acc.last = rate
		return f.damage.crashed)
	return {"r_dps": rad_to_deg(acc.r / maxf(acc.n, 1)), "alpha": rad_to_deg(acc.a / maxf(acc.n, 1)),
		"recovered_r_dps": rad_to_deg(acc.last), "recovered_alpha": rad_to_deg(f.alpha), "alt_lost_m": alt0 - f.altitude(),
		"turns": absf(acc.psi) / TAU, "stop_s": acc.stopped, "crashed": f.damage.crashed}


## The Caravan is not approved for spins; pro-spin controls give an incipient spin (steep, quick rotation) that the
## standard recovery stops within about a turn. Without post_stall (the tables clamp at the stall) it does not autorotate.
func test_c208_spin_entry_and_recovery() -> String:
	var s := fly_spin(true)
	var old := fly_spin(false)
	print("    spin: %.0f deg/s at alpha %.0f deg, %.1f turns in the entry; rotation stopped %.1f s into the recovery; at the end %.0f deg/s, alpha %.0f deg, %.0f m lost; tables alone %.0f deg/s at alpha %.0f" % [
		s.r_dps, s.alpha, s.turns, s.stop_s, s.recovered_r_dps, s.recovered_alpha, s.alt_lost_m, old.r_dps, old.alpha])
	if s.crashed:
		return "crashed in the spin"
	if s.r_dps > -50.0 or s.alpha < 20.0:
		return "no incipient left spin: %.0f deg/s, alpha %.0f deg" % [s.r_dps, s.alpha]
	if s.stop_s < 0.0 or s.stop_s > 3.0:
		return "rotation not stopped within 3 s of the recovery inputs (%.1f s)" % s.stop_s
	if absf(s.recovered_r_dps) > 15.0 or s.recovered_alpha > 15.0:
		return "did not recover: %.0f deg/s, alpha %.0f deg after the recovery inputs" % [s.recovered_r_dps, s.recovered_alpha]
	if absf(old.r_dps) >= absf(s.r_dps) * 0.8:
		return "the tables alone spin as fast (%.0f vs %.0f deg/s): the test does not see the change" % [old.r_dps, s.r_dps]
	return ""
