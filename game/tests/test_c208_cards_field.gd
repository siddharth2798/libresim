extends RefCounted
## Cessna 208B take-off and landing cards. Airframe cards fly the 208B POH short-field tables (675 shp, 1,865 ft-lb,
## cargo pod, flaps 20, paved dry, no wind; landing flaps FULL, idle, maximum braking, no reverse); the EX card flies full
## EX power against the Textron product card. Sources and tolerances: docs/C208-DATA.md.

const KT := 0.514444
const FT := 0.3048
const LB := 0.45359237


static func _check(name: String, got: float, want: float, tol: float) -> String:
	print("    %s: sim %.0f, book %.0f (%+.1f %%, tolerance %.0f %%)" % [name, got, want, (got / want - 1.0) * 100.0, tol * 100.0])
	return "" if absf(got - want) <= absf(want) * tol else "%s %.0f outside %.0f %% of %.0f" % [name, got, tol * 100.0, want]


## Short-field take-off: torque set on the brakes, release, rotate 3 kt before lift-off speed vlof (KCAS: the POH's
## KIAS through its airspeed calibration, Fig 5-1: flaps 20, 70 KIAS = 74 KCAS), hold the lift-off attitude until v50,
## then v50 to 50 ft. ex false: the 675 shp POH's flaps 20 (its four detents, C208Rig poh_flaps); ex true: the EX's
## TO/APR 15 deg (EASA TCDS IM.A.226). Returns [ground roll ft, total to 50 ft ft, rudder used on the roll (+ right)].
func _takeoff(kg: float, alt_ft: float, dev: float, ftlb: float, vlof: float, v50: float, itt_c := 2000.0, ex := false) -> Array:
	var r := C208Rig.new(kg, 0.37, not ex)
	var f := r.f
	r.isa_dev(dev)
	f.fcs.flap_cmd = 1 if ex else 2
	f.fcs.snap_flaps()
	r.field(alt_ft * FT)
	r.ground()
	r.h.mode = "none"
	r.h.run(1.0)
	var h0 := f.altitude()
	f.gear.brake_left = 1.0
	f.gear.brake_right = 1.0
	r.h.run(12.0, func():
		r.hold_torque(ftlb, itt_c)
		return false)
	f.gear.brake_left = 0.0
	f.gear.brake_right = 0.0
	var n0 := f.pos_n
	var out := [0.0, 0.0, 0.0, 0]
	r.h.run(90.0, func():
		r.hold_torque(ftlb, itt_c)
		if out[0] == 0.0 and f.gear.wow:
			if r.h.kcas() < vlof - 3.0:
				out[2] += r.steer()
				out[3] += 1
				f.fcs.pitch = 0.0
			else:
				r.h.mode = "pitch"  # rotate to the lift-off attitude, 7 deg (tail strike at about 11 deg)
				r.h.target_pitch = deg_to_rad(7.0)
		elif out[0] == 0.0:
			out[0] = f.pos_n - n0
			print("    lift-off at %.0f KCAS, pitch %.1f deg" % [r.h.kcas(), rad_to_deg(f.euler().y)])
		else:  # climb out: pitch for the 50 ft speed, never below 4 deg (no push-over back onto the runway)
			r.h.mode = "pitch"
			r.h.target_pitch = clampf(deg_to_rad(7.0) + 0.06 * (f.cas - v50 * KT), deg_to_rad(4.0), deg_to_rad(15.0))
		if f.altitude() - h0 > 50.0 * FT:
			out[1] = f.pos_n - n0
			return true
		return false)
	var rudder: float = out[2] / maxf(out[3], 1)
	print("    %.0f kg, %.0f ft ISA%+.0f, flaps %.0f: %.0f ft-lb, %.0f shp, thrust %.0f N; roll %.0f ft, 50 ft %.0f ft at %.0f KCAS; mean rudder %+.2f" % [
		kg, alt_ft, dev, f.fcs.flap_deg, r.torque_ftlb(), r.shp(), f.prop.thrust, out[0] / FT, out[1] / FT, r.h.kcas(), rudder])
	return [out[0] / FT, out[1] / FT, rudder, f.fcs.flap_deg]


## POH Fig 5-10 sheet 2, 8,750 lb, flaps 20, lift-off 70 / 83 KIAS at 50 ft: sea level 15 C 1,405 / 2,500 ft;
## 4,000 ft 7 C 1,730 / 3,050 ft.
func test_c208_card_takeoff_8750() -> String:
	var errs := []
	var a := _takeoff(8750.0 * LB, 0.0, 0.0, 1865.0, 74.0, 84.0)
	errs.append(_check("roll SL 8,750 lb", a[0], 1405.0, 0.15))
	errs.append(_check("50 ft SL 8,750 lb", a[1], 2500.0, 0.15))
	var b := _takeoff(8750.0 * LB, 4000.0, 0.0, 1865.0, 74.0, 84.0)
	errs.append(_check("roll 4,000 ft 8,750 lb", b[0], 1730.0, 0.15))
	errs.append(_check("50 ft 4,000 ft 8,750 lb", b[1], 3050.0, 0.15))
	return errs.reduce(func(x, y): return x if x != "" else y, "")


## POH Fig 5-10 sheet 5, 7,300 lb, lift-off 61 / 73 KIAS at 50 ft: sea level 15 C 880 / 1,540 ft; 4,000 ft 7 C
## 1,080 / 1,855 ft.
func test_c208_card_takeoff_7300() -> String:
	var errs := []
	var a := _takeoff(7300.0 * LB, 0.0, 0.0, 1865.0, 67.0, 77.0)
	errs.append(_check("roll SL 7,300 lb", a[0], 880.0, 0.15))
	errs.append(_check("50 ft SL 7,300 lb", a[1], 1540.0, 0.15))
	var b := _takeoff(7300.0 * LB, 4000.0, 0.0, 1865.0, 67.0, 77.0)
	errs.append(_check("roll 4,000 ft 7,300 lb", b[0], 1080.0, 0.15))
	errs.append(_check("50 ft 4,000 ft 7,300 lb", b[1], 1855.0, 0.15))
	return errs.reduce(func(x, y): return x if x != "" else y, "")


## EX, 8,807 lb, sea level ISA, full power (2,397 ft-lb): Textron product card 1,399 ft roll, 2,160 ft over 50 ft. The
## PT6A-140 turns a clockwise propeller (seen from behind): the roll needs right rudder (torque, P-factor, slipstream).
func test_c208_card_takeoff_ex() -> String:
	var a := _takeoff(C208Rig.MTOW_KG, 0.0, 0.0, 2397.0, 74.0, 84.0, 820.0, true)
	if not is_equal_approx(a[3], 15.0):
		return "the EX card should take off at TO/APR 15 deg, not %.1f" % a[3]
	var e1 := _check("EX roll SL", a[0], 1399.0, 0.20)  # secondary figure, conditions not published: wider band
	var e2 := _check("EX 50 ft SL", a[1], 2160.0, 0.15)
	if a[2] < 0.02:
		return "the take-off roll should need right rudder (mean %+.2f)" % a[2]
	return e1 if e1 != "" else e2


## Short-field landing: 78 KIAS at 50 ft, power idle, flare, maximum braking, no reverse. Returns [roll ft, total ft].
func _landing(alt_ft: float, dev: float) -> Array:
	var r := C208Rig.new(8500.0 * LB)
	var f := r.f
	r.isa_dev(dev)
	r.field(alt_ft * FT)
	r.ground()
	r.h.mode = "none"
	r.h.run(1.0)
	var h0 := f.altitude()
	r.airborne(h0 + 250.0 * FT, 78.0, 2)  # FULL (30 deg)
	r.engine().condition = 2.0  # HIGH IDLE until clear of the runway (POH p. 4-29 Before Landing)
	r.h.mode = "speed"
	r.h.target_cas = 78.0 * KT
	var out := [-1.0, -1.0, 0.0, 0.0, 0.0]  # x at 50 ft, x at touchdown, x stopped, touchdown KCAS, sink m/s
	r.h.run(200.0, func():
		var agl := f.altitude() - h0
		if out[0] < 0.0:
			r.hold_torque(250.0)
			if agl < 50.0 * FT:
				out[0] = f.pos_n
				f.engine.throttle = 0.0
		elif out[1] < 0.0:
			f.engine.throttle = 0.0
			r.h.mode = "pitch"
			var vs := -f.velocity_ned().z
			# keep the approach sink to about 20 ft, then flare: sink eased to a hold-off, touchdown at about 120-200 fpm
			# once near the stall
			if out[4] == 0.0:
				out[4] = maxf(-vs, 1.0)
			var want := -clampf(agl * 0.35, 0.6 if r.h.kcas() > 66.0 else 1.0, out[4])
			r.h.target_pitch = clampf(f.alpha + atan2(want, f.vt) + 0.05 * (want - vs), -0.05, 0.19)
			if agl < 30.0 * FT and out[3] == 0.0:
				out[3] = -1.0
				print("    30 ft: %.0f KCAS, prop %.0f N at %.0f rpm, blade %.1f deg, %.0f fpm" % [r.h.kcas(), f.prop.thrust, f.prop.rpm, r.prop().blade_deg, vs / FT * 60.0])
			if f.gear.wow:
				out[1] = f.pos_n
				out[3] = r.h.kcas()
				out[4] = vs
				r.h.mode = "none"
		else:
			f.fcs.pitch = 0.0
			r.steer()
			f.gear.brake_left = 1.0
			f.gear.brake_right = 1.0
			if f.vt < 0.5:
				out[2] = f.pos_n
				return true
		return false)
	print("    landing %.0f ft ISA%+.0f: air %.0f ft, touchdown %.0f KCAS at %.0f fpm, roll %.0f ft%s" % [alt_ft, dev,
		(out[1] - out[0]) / FT, out[3], out[4] / FT * 60.0, (out[2] - out[1]) / FT, " CRASHED" if f.damage.crashed else ""])
	return [(out[2] - out[1]) / FT, (out[2] - out[0]) / FT]


## POH Fig 5-26 sheet 2, 8,500 lb, flaps FULL, 78 KIAS: sea level 15 C 915 / 1,740 ft; 4,000 ft 20 C 1,075 / 1,970 ft.
func test_c208_card_landing() -> String:
	var errs := []
	var a := _landing(0.0, 0.0)
	errs.append(_check("landing roll SL", a[0], 915.0, 0.15))
	errs.append(_check("landing 50 ft SL", a[1], 1740.0, 0.15))
	var b := _landing(4000.0, 13.0)
	errs.append(_check("landing roll 4,000 ft 20 C", b[0], 1075.0, 0.15))
	errs.append(_check("landing 50 ft 4,000 ft 20 C", b[1], 1970.0, 0.15))
	return errs.reduce(func(x, y): return x if x != "" else y, "")
