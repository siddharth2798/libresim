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


## Idle, throttle closed, standing still: the book says "approximately 600 RPM" ([IM] Sec 4 Before Takeoff). Was 571.
func test_engine_idles_near_600_rpm() -> String:
	var ep := _engine()
	var e: EnginePiston = ep[0]
	var pr: Propeller = ep[1]
	e.throttle = 0.0
	e.mixture = 1.0
	e.magnetos = 3
	e.fuel_ok = true
	pr.rpm = 900.0
	for i in int(20.0 / DT):
		e.update(DT, pr.rpm, 101325.0, 288.15, 0.0)
		pr.update(DT, e.torque, 0.0, 1.225, 340.3)
	print("    idle %.0f RPM (book about 600)" % pr.rpm)
	if not e.running or absf(pr.rpm - 600.0) > 20.0:
		return "idle %.0f RPM (running %s), book about 600" % [pr.rpm, e.running]
	return ""
