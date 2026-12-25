extends RefCounted
## M3 flight-model test cards vs the C172S POH (2550 lb, sea level, ISA, no wind).
## Each card prints its measurement; tolerance is +/-10 % unless noted.

const KT := 0.514444
const FT := 0.3048


static func _check(name: String, got: float, want: float, tol := 0.10) -> String:
	print("    %s: got %.1f, POH %.1f" % [name, got, want])
	if absf(got - want) > absf(want) * tol:
		return "%s %.1f outside %.0f%% of %.1f" % [name, got, tol * 100.0, want]
	return ""


func test_fdm_static_rpm() -> String:
	var h := FdmHarness.new()
	h.f.set_on_ground(0, 0, 0)
	h.mode = "none"
	h.f.prop.rpm = 1000.0
	h.f.engine.throttle = 1.0
	h.f.gear.brake_left = 1.0
	h.f.gear.brake_right = 1.0
	h.run(15.0)
	if absf(h.f.pos_n) > 2.0:
		return "brakes did not hold: moved %.1f m" % h.f.pos_n
	return _check("static RPM", h.f.prop.rpm, 2360.0, 0.03)


func test_fdm_mag_drop() -> String:
	var h := FdmHarness.new()
	h.f.set_on_ground(0, 0, 0)
	h.mode = "none"
	h.f.gear.brake_left = 1.0
	h.f.gear.brake_right = 1.0
	h.f.prop.rpm = 1700.0
	h.f.engine.throttle = 0.42
	h.run(10.0)
	var both := h.f.prop.rpm
	h.f.engine.magnetos = 1
	h.run(5.0)
	var drop := both - h.f.prop.rpm
	print("    run-up %.0f RPM, left-mag drop %.0f RPM" % [both, drop])
	if drop < 50.0 or drop > 150.0:
		return "mag drop %.0f RPM not in 50..150" % drop
	return ""


func test_fdm_takeoff_roll() -> String:
	var h := FdmHarness.new()
	var f := h.f
	f.set_on_ground(0, 0, 0)
	h.mode = "none"
	f.fcs.flap_cmd = 1  # 10 deg, POH short-field config
	f.prop.rpm = 2300.0
	f.engine.throttle = 1.0
	h.run(1.0)  # settle on the gear
	var n0 := f.pos_n
	var roll := [0.0, 0.0]
	# Rotate so the wheels leave at the book's lift-off speed, 51 KIAS = 57.6 KCAS flaps 10 (IM Fig 5-4, Fig 5-1).
	# Rotating at 51 KCAS lifted off about 6 kt early and hid a ground roll 10 % long (FINDINGS.md C172-9).
	h.run(60.0, func():
		f.fcs.yaw = clampf(-3.0 * f.euler().z if f.euler().z < PI else 3.0 * (TAU - f.euler().z), -1, 1)
		f.fcs.pitch = 0.6 if h.kcas() > 57.0 else 0.0
		if not f.gear.wow:
			roll[0] = f.pos_n - n0
			roll[1] = h.kcas()
			return true
		return false)
	if roll[0] <= 0.0:
		return "never lifted off"
	if absf(roll[1] - 57.6) > 1.5:
		return "lift-off at %.1f KCAS, book 57.6" % roll[1]
	return _check("ground roll ft", roll[0] / FT, 960.0, 0.10)


func test_fdm_climb_vy() -> String:
	var h := FdmHarness.new()
	h.f.set_airborne(0, 0, 300, 0, 74 * KT, 0.12)
	h.f.prop.rpm = 2400.0
	h.f.engine.throttle = 1.0
	h.mode = "speed"
	h.target_cas = 74 * KT
	h.run(40.0)
	var alt0 := h.f.altitude()
	h.run(60.0)
	var roc := (h.f.altitude() - alt0) / FT
	var mid := (alt0 + h.f.altitude()) / 2.0 / FT
	print("    at %.0f KCAS, %.0f RPM, window centred on %.0f ft" % [h.kcas(), h.f.prop.rpm, mid])
	# IM Fig 5-7, ISA: 730 fpm at sea level, 655 at 2,000 ft. With the thrust factor at J 0.48 at 1.15 (now 1.09) it climbed 6 % over.
	return _check("climb fpm", roc, lerpf(730.0, 655.0, mid / 2000.0), 0.05)


## Climb at 8,000 ft ISA, 72 KIAS, full throttle, mixture at best power (the book leans for maximum RPM above
## 3,000 ft): [IM] Fig 5-6 gives 405 fpm at 0 C. Engine power at altitude (test_engine_power.gd) and the propeller's
## thrust at J ~0.51 set it together: book power with the old 1.07 thrust factor climbed 483 fpm (FINDINGS.md C172-4).
func test_fdm_climb_8000_ft() -> String:
	var h := FdmHarness.new(2550.0)
	h.f.atmo.update(7750.0 * FT)  # 40 s to settle, then the 30 s window is centred near 8,000 ft
	h.f.set_airborne(0, 0, 7750.0 * FT, 0, 72 * KT * sqrt(1.225 / h.f.atmo.density), 0.12)  # 72 KCAS as true airspeed
	h.f.prop.rpm = 2500.0
	h.f.engine.throttle = 1.0
	h.f.engine.mixture = 1.18 * EnginePiston.STOICH / (0.0834 * sqrt(101325.0 / h.f.atmo.pressure))
	h.mode = "speed"
	h.target_cas = 72 * KT
	h.run(40.0)
	var alt0 := h.f.altitude()
	h.run(30.0)
	var roc := (h.f.altitude() - alt0) / FT * 2.0
	print("    at %.0f KCAS, %.0f RPM, %.0f hp, window %.0f-%.0f ft" % [h.kcas(), h.f.prop.rpm, h.f.engine.power_w / 745.7, alt0 / FT, h.f.altitude() / FT])
	return _check("climb fpm at 8,000 ft", roc, 405.0, 0.10)


## Full-power climb rate (fpm) and gradient (climb / TAS) holding this KCAS near sea level, flaps up.
static func _climb_at(kcas: float) -> Vector2:
	var h := FdmHarness.new()
	h.f.set_airborne(0, 0, 300, 0, kcas * KT, 0.12)
	h.f.prop.rpm = 2400.0
	h.f.engine.throttle = 1.0
	h.mode = "speed"
	h.target_cas = kcas * KT
	h.run(40.0)
	var alt0 := h.f.altitude()
	h.run(30.0)
	var vz := (h.f.altitude() - alt0) / 30.0
	return Vector2(vz / FT * 60.0, vz / h.f.vt)


## The shape of the climb: the book's best angle is 62 KIAS (62 KCAS) and best rate 74 KIAS (73 KCAS) (IM Sec 4, Fig 5-1).
## So the gradient at 62 must be at least the one at 74, and 86 KCAS must climb slower than 74. Before, too much
## induced drag and too flat a thrust curve put Vy near 92 KCAS and Vx near 83 (FINDINGS.md C172-1).
func test_fdm_climb_vx_vy_speeds() -> String:
	var c62 := _climb_at(62.0)
	var c74 := _climb_at(74.0)
	var c86 := _climb_at(86.0)
	print("    62 KCAS %.0f fpm %.1f %%, 74 KCAS %.0f fpm %.1f %%, 86 KCAS %.0f fpm %.1f %%" % [
		c62.x, c62.y * 100.0, c74.x, c74.y * 100.0, c86.x, c86.y * 100.0])
	if c62.y < c74.y:
		return "gradient at 62 KCAS %.1f %% below the one at 74 (%.1f %%): Vx too fast" % [c62.y * 100.0, c74.y * 100.0]
	if c86.x >= c74.x:
		return "climbs faster at 86 KCAS (%.0f fpm) than at 74 (%.0f): Vy too fast" % [c86.x, c74.x]
	return ""


## Full throttle, level at sea level: the book's maximum speed is 126 KTAS (IM Sec 1); before, 134 (FINDINGS.md C172-4).
func test_fdm_max_speed() -> String:
	var h := FdmHarness.new()
	h.f.set_airborne(0, 0, 100, 0, 60.0, 0.03)
	h.f.prop.rpm = 2600.0
	h.f.engine.throttle = 1.0
	h.mode = "alt"
	h.target_alt = 100.0
	h.run(150.0)
	print("    %.0f RPM" % h.f.prop.rpm)
	return _check("max KTAS", h.ktas(), 126.0, 0.025)


func test_fdm_cruise_75() -> String:
	var h := FdmHarness.new(2550.0)
	var f := h.f
	f.set_airborne(0, 0, 6000 * FT, 0, 110 * KT)
	f.prop.rpm = 2500.0
	h.mode = "alt"
	h.target_alt = 6000 * FT
	f.engine.mixture = 0.82  # leaned for cruise (best power)
	var target := 0.75 * f.engine.max_power
	f.engine.throttle = 0.8
	h.run(120.0, func():
		f.engine.throttle = clampf(f.engine.throttle + (target - f.engine.power_w) * 2e-8, 0.2, 1.0)
		return false)
	print("    %.0f hp, %.0f RPM, alt %.0f ft" % [f.engine.power_w / 745.7, f.prop.rpm, f.altitude() / FT])
	return _check("cruise KTAS", h.ktas(), 122.0)


## C172-6: leaned to the book's "50 F rich of peak EGT" ([IM] Fig 5-8), the mixture sits near phi 1.1 and the engine burns
## what the book's fuel flows imply: 0.44-0.52 lb/hp/h at about half power (8,000 ft ISA, 2,300 RPM: book 48 %, 7.1 gph,
## 0.49). Before: 50 F rich of peak was phi 1.27, and the cruise used 8-18 % more fuel than the book.
func test_engine_lean_50f_rich_of_peak() -> String:
	var e: EnginePiston = FDM.new(AircraftDef.load_def("c172")).engine
	e.magnetos = 3
	e.throttle = 0.75
	var p_amb := 75262.0  # ISA 8,000 ft
	var t_amb := 272.3
	var rows: Array = []  # [mixture, egt_k, fuel_kgs, power_w]
	var m := 1.0
	while m >= 0.4:
		e.mixture = m
		for i in 600:  # 20 s at 30 Hz: the EGT settles
			e.update(1.0 / 30.0, 2300.0, p_amb, t_amb, 55.0)
		rows.append([m, e.egt_k, e.fuel_flow_kgs, e.power_w])
		m -= 0.01
	var i_peak := 0
	for i in rows.size():
		if rows[i][1] > rows[i_peak][1]:
			i_peak = i
	var pick := 0
	for i in range(i_peak, -1, -1):
		if rows[i][1] <= rows[i_peak][1] - 27.8:  # 50 F
			pick = i
			break
	var r: Array = rows[pick]
	var phi := float(r[0]) * 0.0834 * sqrt(101325.0 / p_amb) / EnginePiston.STOICH
	var bsfc := float(r[2]) * 3600.0 / 0.4536 / (float(r[3]) / 745.7)
	print("    50 F rich of peak at 8,000 ft, 2,300 RPM: mixture %.2f, phi %.2f, %.0f hp, %.3f lb/hp/h" % [r[0], phi,
		float(r[3]) / 745.7, bsfc])
	if phi < 1.04 or phi > 1.16:
		return "50 F rich of peak at phi %.2f (a real engine: about 1.1)" % phi
	if bsfc < 0.44 or bsfc > 0.52:
		return "specific consumption %.3f lb/hp/h at 50 F rich of peak (book about 0.49)" % bsfc
	return ""


func _stall(flap: int) -> float:
	var h := FdmHarness.new()
	var f := h.f
	f.set_airborne(0, 0, 1000, 0, 75 * KT)
	f.fcs.flap_cmd = flap
	f.engine.throttle = 0.0
	f.prop.rpm = 900.0
	h.mode = "alt"
	h.target_alt = 1000
	var min_cas := [999.0]
	h.run(90.0, func():
		min_cas[0] = minf(min_cas[0], h.kcas())
		return f.altitude() < 1000.0 - 50.0 * FT)  # stalled when height can't be held
	return min_cas[0]


func test_fdm_stall_clean() -> String:
	return _check("clean stall KCAS", _stall(0), 53.0)


func test_fdm_stall_full_flaps() -> String:
	return _check("flaps 30 stall KCAS", _stall(3), 48.0)


func test_fdm_glide() -> String:
	var h := FdmHarness.new()
	var f := h.f
	f.set_airborne(0, 0, 2000, 0, 68 * KT)
	f.engine.magnetos = 0
	f.engine.throttle = 0.0
	f.prop.rpm = 1200.0
	h.mode = "speed"
	h.target_cas = 68 * KT
	h.run(30.0)
	var a0 := f.altitude()
	var d0 := Vector2(f.pos_n, f.pos_e)
	h.run(90.0)
	var ratio := Vector2(f.pos_n, f.pos_e).distance_to(d0) / (a0 - f.altitude())
	print("    windmilling %.0f RPM" % f.prop.rpm)
	# The book's glide is with the propeller windmilling (C172-10: engine friction falls with RPM; before it stopped).
	if f.prop.rpm < 300.0:
		return "the propeller stopped in the 68 KCAS glide (%.0f RPM); the book's glide windmills" % f.prop.rpm
	return _check("glide ratio", ratio, 9.0, 0.15)


func test_fdm_hands_off_stability() -> String:
	# Trim in level flight with the autopilot, transfer elevator to trim, release.
	var h := FdmHarness.new()
	var f := h.f
	f.set_airborne(0, 0, 1000, 0, 100 * KT)
	f.prop.rpm = 2400.0
	f.engine.throttle = 0.65
	h.mode = "alt"
	h.target_alt = 1000
	h.run(60.0)
	f.fcs.pitch_trim = f.fcs.pitch
	f.fcs.pitch = 0.0
	h.mode = "none"
	var a0 := f.altitude()
	var worst := [0.0]
	h.run(60.0, func():
		worst[0] = maxf(worst[0], absf(f.altitude() - a0))
		f.fcs.roll = clampf(-2.0 * f.euler().x - 0.5 * f.w_b.x, -1, 1)  # wings leveller only
		return false)
	print("    max altitude deviation %.0f ft over 60 s hands-off" % (worst[0] / FT))
	if worst[0] / FT > 150.0:
		return "phugoid too large or divergent: %.0f ft" % (worst[0] / FT)
	return ""
