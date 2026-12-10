extends RefCounted
## Cessna 208B cruise and climb cards. Sources, tables and tolerances: docs/C208-DATA.md.
## Airframe cards fly the 675 shp 208B POH tables (208BPHBUS, cargo pod, 8,750 lb, 1,900 rpm) at the POH's torque: the
## same airframe and pod as the EX, so they check drag, lift and propeller efficiency with actual AFM numbers. EX cards fly
## full EX power against the (secondary) Textron / AOPA figures. Field cards: test_c208_cards_field.gd; stall, glide and
## stability: test_c208_cards_air.gd.

const KT := 0.514444
const FT := 0.3048
const POH_KG := 8750.0 * 0.45359237


static func _check(name: String, got: float, want: float, tol: float) -> String:
	print("    %s: sim %.1f, book %.1f (%+.1f %%, tolerance %.0f %%)" % [name, got, want, (got / want - 1.0) * 100.0, tol * 100.0])
	return "" if absf(got - want) <= absf(want) * tol else "%s %.1f outside %.0f %% of %.1f" % [name, got, tol * 100.0, want]


## Level at alt_ft with the torque held at ftlb (ITT capped at itt_c): returns [KTAS, shp, fuel pph].
func _cruise(alt_ft: float, dev: float, ftlb: float, itt_c := 2000.0, kg := POH_KG) -> Array:
	var r := C208Rig.new(kg)
	r.isa_dev(dev)
	r.airborne(alt_ft * FT, 150.0)
	r.h.mode = "alt"
	r.h.target_alt = alt_ft * FT
	r.h.run(200.0, func():
		r.hold_torque(ftlb, itt_c)
		return false)
	print("    %.0f ft ISA%+.0f: %.0f ft-lb, %.0f shp, ITT %.0f C, Ng %.1f %%, %.0f pph, blade %.1f deg, thrust %.0f N (eta %.3f), alpha %.1f deg, elevator %.2f" % [
		alt_ft, dev, r.torque_ftlb(), r.shp(), r.itt_c(), r.engine().ng * 100.0, r.fuel_pph(), r.prop().blade_deg,
		r.f.prop.thrust, r.f.prop.thrust * r.f.vt / maxf(r.engine().power_w, 1.0), rad_to_deg(r.f.alpha), r.f.fcs.pitch])
	return [r.h.ktas(), r.shp(), r.fuel_pph()]


## POH Fig 5-19 sheet 2: 2,000 ft, 10 C, 1,865 ft-lb: 168 KTAS.
func test_c208_card_cruise_2000ft_poh() -> String:
	return _check("KTAS 2,000 ft 1,865 ft-lb", _cruise(2000.0, -1.0, 1865.0)[0], 168.0, 0.03)


## POH Fig 5-19 sheet 6: 10,000 ft, 0 C, 1,580 ft-lb: 170 KTAS.
func test_c208_card_cruise_10000ft_poh() -> String:
	return _check("KTAS 10,000 ft 1,580 ft-lb", _cruise(10000.0, 4.8, 1580.0)[0], 170.0, 0.03)


## POH Fig 5-19 sheet 10: 18,000 ft, -30 C, 1,361 ft-lb: 167 KTAS.
func test_c208_card_cruise_18000ft_poh() -> String:
	return _check("KTAS 18,000 ft 1,361 ft-lb", _cruise(18000.0, -9.3, 1361.0)[0], 167.0, 0.03)


## EX maximum cruise at 10,000 ft ISA, 8,807 lb: torque to 2,397 ft-lb or ITT 805 C, whichever first. Textron product
## card 185 KTAS (cargo pod); AOPA Pilot 2015: about 65 gal/h = 435 pph (Blackhawk PT6A-140 retrofit, AOPA 2017: 417 pph).
func test_c208_card_cruise_ex_max() -> String:
	var res := _cruise(10000.0, 0.0, 2397.0, 805.0, C208Rig.MTOW_KG)
	var err := _check("EX max cruise KTAS 10,000 ft", res[0], 185.0, 0.03)
	var ff := _check("EX max cruise fuel pph", res[2], 430.0, 0.10)
	return err if err != "" else ff


## Rate of climb (fpm) at kias, torque ftlb (lever held there), over 40 s after 25 s settling.
func _climb(alt_ft: float, dev: float, kias: float, ftlb: float, kg: float, itt_c := 2000.0) -> float:
	var r := C208Rig.new(kg)
	r.isa_dev(dev)
	r.airborne(alt_ft * FT + 60.0, kias)
	r.f.engine.throttle = 0.8
	r.h.mode = "speed"
	r.h.target_cas = kias * KT
	var step := func():
		r.hold_torque(ftlb, itt_c)
		return false
	r.h.run(25.0, step)
	var a0 := r.f.altitude()
	r.h.run(40.0, step)
	var fpm := (r.f.altitude() - a0) / FT * 1.5
	print("    climb from %.0f ft ISA%+.0f at %.0f KCAS, %.0f kg: %.0f ft-lb, %.0f shp, ITT %.0f C" % [
		alt_ft, dev, r.h.kcas(), kg, r.torque_ftlb(), r.shp(), r.itt_c()])
	return fpm


## POH Fig 5-14 (675 shp: 1,865 ft-lb), 8,750 lb, 104 KIAS: sea level 15 C 925 fpm. 8,000 ft ISA 785 fpm is a lower
## bound only: the chart's torque there is "1,865 ft-lb or less, within the 765 C max-climb ITT" of the PT6A-114A, and
## its ITT likely runs out first, so the airframe at the full 1,865 ft-lb may climb up to 20 % better.
func test_c208_card_climb_poh_8750() -> String:
	var a := _check("fpm SL 8,750 lb", _climb(0.0, 0.0, 104.0, 1865.0, POH_KG), 925.0, 0.12)
	var b8 := _climb(8000.0, 0.0, 104.0, 1865.0, POH_KG)
	print("    fpm 8,000 ft 8,750 lb: sim %.0f, book %.0f or more (%+.1f %%, band -5..+20 %%)" % [b8, 785.0, (b8 / 785.0 - 1.0) * 100.0])
	if a == "" and (b8 < 785.0 * 0.95 or b8 > 785.0 * 1.2):
		return "fpm 8,000 ft 8,750 lb %.0f outside -5..+20 %% of 785" % b8
	return a


## POH Fig 5-14, 7,300 lb, sea level 15 C: 1,240 fpm.
func test_c208_card_climb_poh_7300() -> String:
	return _check("fpm SL 7,300 lb", _climb(0.0, 0.0, 104.0, 1865.0, 7300.0 * 0.45359237), 1240.0, 0.12)


## EX at 8,807 lb, sea level ISA, full power (2,397 ft-lb): Textron product card 1,275 fpm (cargo pod).
func test_c208_card_climb_ex() -> String:
	return _check("EX fpm SL 8,807 lb", _climb(0.0, 0.0, 104.0, 2397.0, C208Rig.MTOW_KG, 820.0), 1275.0, 0.12)
