extends RefCounted
## The C172's IO-360 against the book ([IM] Fig 5-8, Sec 4): full-throttle power at altitude and the idle speed.
## (docs/knowledge/aircraft/FINDINGS.md C172-4, C172-17.)

const DT := 1.0 / 120.0
const HP := 745.7


func _engine() -> Array:
	var u := PowerUnit.from_config(AircraftDef.load_def("c172").config())[0]
	return [u.engine, u.thruster]


## Shaft power (fraction of the rated 180 hp) at full throttle, held at `rpm`, mixture at "recommended lean"
## (phi 1.10, 50 F rich of peak), ISA at `alt_m`.
func _full_throttle_frac(alt_m: float, rpm: float) -> float:
	var e: EnginePiston = _engine()[0]
	var isa := AtmosphereISA.new()
	isa.update(alt_m)
	var p := isa.pressure
	var t := isa.temperature
	e.throttle = 1.0
	e.magnetos = 3
	e.fuel_ok = true
	e.mixture = 1.10 * EnginePiston.STOICH / (0.0834 * sqrt(101325.0 / p))
	for i in 240:
		e.update(DT, rpm, p, t, 40.0)
	return e.power_w / e.max_power


## Before: a low-manifold-pressure loss on the absolute pressure also cut full-throttle power at altitude, 72 % at
## 8,000 ft and 2,700 RPM against the book's 77 %, so the climb fell off too fast with height (798 fpm at sea level,
## 393 at 8,000 ft; book 730 and 410).
func test_engine_power_at_8000_ft_is_the_book() -> String:
	var frac := _full_throttle_frac(8000.0 * 0.3048, 2700.0)
	print("    8,000 ft ISA, 2,700 RPM, recommended lean: %.1f %% (book 77 %%)" % (frac * 100.0))
	if absf(frac - 0.77) > 0.025:
		return "full-throttle power at 8,000 ft %.1f %%, book 77 %%" % (frac * 100.0)
	return ""


## Sea level is where the engine is calibrated: the fix must not move it.
func test_engine_power_at_sea_level_unchanged() -> String:
	var frac := _full_throttle_frac(0.0, 2700.0)
	print("    sea level ISA, 2,700 RPM, recommended lean: %.1f %%" % (frac * 100.0))
	if absf(frac - 1.0) > 0.03:
		return "full-throttle power at sea level %.1f %% of 180 hp" % (frac * 100.0)
	return ""


## {rpm, running} after 20 s at closed throttle, standing still, ISA + `dev_k` at `alt_m`.
func _idle(alt_m: float, dev_k: float, mixture: float) -> Dictionary:
	var ep := _engine()
	var e: EnginePiston = ep[0]
	var pr: Propeller = ep[1]
	var isa := AtmosphereISA.new()
	isa.delta_t = dev_k
	isa.update(alt_m)
	e.throttle = 0.0
	e.mixture = mixture
	e.magnetos = 3
	e.fuel_ok = true
	pr.rpm = 900.0
	for i in int(20.0 / DT):
		e.update(DT, pr.rpm, isa.pressure, isa.temperature, 0.0)
		pr.update(DT, e.torque, 0.0, isa.density, isa.sound_speed)
	return {"rpm": pr.rpm, "running": e.running}


## Idle, throttle closed, standing still: the book says "approximately 600 RPM" ([IM] Sec 4 Before Takeoff).
func test_engine_idles_near_600_rpm() -> String:
	var r := _idle(0.0, 0.0, 1.0)
	print("    idle %.0f RPM (book about 600)" % r.rpm)
	if not r.running or absf(r.rpm - 600.0) > 20.0:
		return "idle %.0f RPM (running %s), book about 600" % [r.rpm, r.running]
	return ""


## Leh's field height (10,700 ft): the engine keeps idling, full rich and leaned, and never faster than at sea level (the
## same closed throttle passes less air there).
func test_engine_idles_at_leh() -> String:
	var sea: float = _idle(0.0, 0.0, 1.0).rpm
	for mix in [1.0, 0.75]:
		var r := _idle(10700.0 * 0.3048, 0.0, mix)
		print("    10,700 ft, mixture %.2f: idle %.0f RPM (sea level %.0f)" % [mix, r.rpm, sea])
		if not r.running or r.rpm < 400.0 or r.rpm > sea + 20.0:
			return "idle at 10,700 ft, mixture %.2f: %.0f RPM (running %s), sea level %.0f" % [mix, r.rpm, r.running, sea]
	return ""
