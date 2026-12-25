extends RefCounted
## Cessna 208B stall, glide and hands-off stability cards against the 208B POH (cargo pod; the EX has the same wing,
## flaps and pod). Sources and tolerances: docs/C208-DATA.md. Speeds are CAS (the POH's KCAS columns).

const KT := 0.514444
const FT := 0.3048
const LB := 0.45359237


static func _check(name: String, got: float, want: float, tol: float) -> String:
	print("    %s: sim %.1f, book %.1f (%+.1f %%, tolerance %.0f %%)" % [name, got, want, (got / want - 1.0) * 100.0, tol * 100.0])
	return "" if absf(got - want) <= absf(want) * tol else "%s %.1f outside %.0f %% of %.1f" % [name, got, tol * 100.0, want]


## Power idle, decelerating at about 1 kt/s holding height, wings level: the lowest CAS before 50 ft is lost.
func _stall(flaps: int, kg: float, cg := 0.403) -> float:
	var r := C208Rig.new(kg, cg, true)  # the POH's flap detents: Fig 5-6 gives stalls at 0 / 10 / 20 / 30 deg
	r.airborne(1000.0, 100.0 if flaps == 0 else 85.0, flaps)
	r.h.mode = "alt"
	r.h.target_alt = 1000.0
	var min_cas := [999.0]
	var v0 := r.h.kcas()
	var t := [0.0]
	r.h.run(150.0, func():
		t[0] += C208Rig.DT
		var target: float = (v0 - t[0]) * KT  # the POH entry: 1 kt/s
		r.hold_torque(maxf((target - r.f.cas) * 3000.0 + 400.0, 0.0))  # power holds the 1 kt/s, idle once it can't
		min_cas[0] = minf(min_cas[0], r.h.kcas())
		return r.f.altitude() < 1000.0 - 50.0 * FT)
	print("    (flaps %d, %.0f kg, CG %.1f %% MAC: stalled at alpha %.1f deg, elevator %.2f, trim %.2f)" % [
		flaps, kg, r.cg_mac() * 100.0, rad_to_deg(r.f.alpha), r.f.fcs.pitch, r.f.fcs.pitch_trim])
	return min_cas[0]


## POH Fig 5-6, 8,750 lb, most rearward CG, KCAS: UP 78, 10 deg 69, 20 deg 63, FULL 60.
func test_c208_card_stall_by_flap() -> String:
	var want := [78.0, 69.0, 63.0, 60.0]
	var err := ""
	for i in 4:
		var e := _check("stall KCAS flaps %d, 8,750 lb" % [0, 10, 20, 30][i], _stall(i, 8750.0 * LB), want[i], 0.05)
		err = e if err == "" else err
	return err


## The EX's flaps (EASA TCDS IM.A.226 section 2.2): UP, TO/APR 15 deg, LAND 30 deg, VFE 150 / 125 KIAS. The sim had
## the 675 shp 208B's UP / 10 / 20 / FULL with 175 KIAS at 10. The cockpit lever, the air start (TO/APR on a 4 nm final)
## and the take-off checklist follow the three detents.
func test_c208_ex_flaps() -> String:
	var def := AircraftDef.load_def("c208")
	var f := FDM.new(def)
	var degs := []
	for i in f.fcs.flap_detents():
		f.fcs.flap_cmd = i
		f.fcs.snap_flaps()
		degs.append(f.fcs.flap_deg)
	if degs != [0.0, 15.0, 30.0]:
		return "flap detents %s, want [0, 15, 30]" % [degs]
	var lim := def.section("limits")
	for c in [[15.0, 150.0], [30.0, 125.0]]:
		if not is_equal_approx(FlapSpeeds.vfe(lim, c[0]), c[1]):
			return "VFE at %.0f deg is %.0f, want %.0f" % [c[0], FlapSpeeds.vfe(lim, c[0]), c[1]]
	var lever: Dictionary = def.section("cockpit").get("levers", {}).get("flaps_lever", {})
	if lever.get("values", []).size() != 3:
		return "the cockpit flap lever has %d positions, want 3" % lever.get("values", []).size()
	if int(def.air_start().get("flaps", -1)) != 1:
		return "the air start should be at TO/APR (detent 1), not %s" % def.air_start().get("flaps")
	return ""


## Lighter: stall speed goes as sqrt(weight): 6,250 lb is 0.845 x the 8,750 lb figures (UP 66, FULL 51 KCAS).
## Forward CG (32.5 % MAC, the 8,807 lb limit), POH Fig 5-6: UP 78, FULL 61 KCAS: the elevator must still reach the stall.
func test_c208_card_stall_light_and_forward_cg() -> String:
	var errs := []
	errs.append(_check("stall KCAS UP 6,250 lb", _stall(0, 6250.0 * LB), 78.0 * sqrt(6250.0 / 8750.0), 0.06))
	errs.append(_check("stall KCAS FULL 6,250 lb", _stall(3, 6250.0 * LB), 60.0 * sqrt(6250.0 / 8750.0), 0.06))
	errs.append(_check("stall KCAS UP 8,750 lb fwd CG", _stall(0, 8750.0 * LB, 0.325), 78.0, 0.05))
	errs.append(_check("stall KCAS FULL 8,750 lb fwd CG", _stall(3, 8750.0 * LB, 0.325), 61.0, 0.05))
	return errs.reduce(func(x, y): return x if x != "" else y, "")


## Engine shut down, propeller feathered, flaps up, best glide 95 KIAS at 8,750 lb (POH Fig 3-1): 13.0 : 1 with the cargo
## pod (42.1 to 43.5 nm from 20,000 ft, read off the enlarged chart; the first reading, 37.5 nm = 11.4 : 1, was wrong).
func test_c208_card_glide() -> String:
	var r := C208Rig.new(8750.0 * LB)
	r.airborne(3000.0, 95.0)
	var e := r.engine()
	e.condition = 0.0
	e.prop_lever = 0.0
	r.h.mode = "speed"
	r.h.target_cas = 95.0 * KT
	r.h.run(40.0)
	var a0 := r.f.altitude()
	var d0 := Vector2(r.f.pos_n, r.f.pos_e)
	r.h.run(90.0)
	var ratio := Vector2(r.f.pos_n, r.f.pos_e).distance_to(d0) / (a0 - r.f.altitude())
	print("    feathered: blade %.1f deg, %.0f rpm, %.0f N; %.0f KCAS, %.0f fpm" % [
		r.prop().blade_deg, r.f.prop.rpm, r.f.prop.thrust, r.h.kcas(), r.h.fpm()])
	return _check("glide ratio, feathered", ratio, 13.0, 0.05)


## Steady descent at 78 KCAS, flaps FULL, power lever IDLE, 8,500 lb, 2,000 ft: returns fpm (positive down).
func _idle_descent(condition: float) -> float:
	var r := C208Rig.new(8500.0 * LB)
	r.airborne(2600.0 * FT, 78.0, 2)  # FULL
	r.engine().condition = condition
	r.f.engine.throttle = 0.0
	r.h.mode = "speed"
	r.h.target_cas = 78.0 * KT
	r.h.run(20.0)
	var a0 := r.f.altitude()
	r.h.run(20.0)
	var fpm := (a0 - r.f.altitude()) / FT * 3.0
	print("    %s IDLE: Ng %.1f %%, %.0f shp, prop %.0f rpm, blade %.1f deg, thrust %.0f N, %.0f KCAS, %.0f fpm down" % [
		"HIGH" if condition > 1.5 else "LOW", r.engine().ng * 100.0, r.shp(), r.f.prop.rpm, r.prop().blade_deg,
		r.f.prop.thrust, r.h.kcas(), fpm])
	return fpm


## Flight idle, flaps FULL, 78 KIAS: the POH lands at HIGH IDLE (p. 4-29 Before Landing; Section 4 Landing: HIGH IDLE
## until clear of the runway) and its short-field landing (Fig 5-26: 50 ft at 78 KIAS, 825 ft to touchdown near 62 KCAS) spends 50 ft of
## height plus (78^2 - 62^2) / 2g = 99 ft of speed in 825 ft: (D - T) / W = 0.18, i.e. about 1,400 fpm at 78 KCAS in a
## steady idle descent (ground effect in the flare only lowers the drag: this is if anything a lower bound). The
## propeller at the low-pitch stop gives drag at idle, not thrust; LOW IDLE (less gas power) descends steeper still.
func test_c208_card_idle_descent_full_flaps() -> String:
	var hi := _idle_descent(2.0)
	var lo := _idle_descent(1.0)
	var err := _check("HIGH IDLE descent fpm, flaps FULL, 78 KCAS", hi, 1400.0, 0.20)
	if err == "" and lo < hi:
		err = "LOW IDLE (%.0f fpm) should descend at least as steeply as HIGH IDLE (%.0f fpm)" % [lo, hi]
	if err == "" and lo > hi * 1.4:
		err = "LOW IDLE %.0f fpm much steeper than HIGH IDLE %.0f fpm" % [lo, hi]
	return err


## Trimmed at 140 KIAS, 6,000 ft, mid CG, hands off (wings leveller only): the phugoid stays small and damped.
func test_c208_card_hands_off() -> String:
	var r := C208Rig.new(C208Rig.MTOW_KG, 0.36)
	var f := r.f
	r.airborne(6000.0 * FT, 140.0)
	r.h.mode = "alt"
	r.h.target_alt = 6000.0 * FT
	r.h.run(60.0, func():
		r.hold_torque(1700.0)
		return false)
	f.fcs.pitch_trim = clampf(f.fcs.pitch_trim + f.fcs.pitch, -1.0, 1.0)
	f.fcs.pitch = 0.0
	r.h.mode = "none"
	var a0 := f.altitude()
	var v0 := r.h.kcas()
	var worst := [0.0, 0.0]
	r.h.run(90.0, func():
		worst[0] = maxf(worst[0], absf(f.altitude() - a0))
		worst[1] = maxf(worst[1], absf(r.h.kcas() - v0))
		f.fcs.roll = clampf(-2.0 * f.euler().x - 0.5 * f.w_b.x, -1, 1)
		return false)
	print("    trim %.2f; hands off 90 s: height within %.0f ft, speed within %.1f kt" % [f.fcs.pitch_trim, worst[0] / FT, worst[1]])
	if absf(f.fcs.pitch_trim) > 0.95:
		return "trim runs out at 140 KIAS (%.2f)" % f.fcs.pitch_trim
	return "" if worst[0] / FT < 200.0 and worst[1] < 8.0 else "hands-off excursion %.0f ft / %.1f kt" % [worst[0] / FT, worst[1]]
