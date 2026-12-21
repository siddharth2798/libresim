extends RefCounted
## Airspeed indicator calibration (systems/pitot_static.gd): the book KIAS for a KCAS, by flap setting, with the
## angle of attack of that flight condition. The C172S book table (IM Fig 5-1, Fig 5-3) is the whole installed error,
## so the angle of attack adds nothing on top of it; before, a cos^2(alpha) factor counted it twice and the ASI
## read 3-4.5 kt below the book near the stall (docs/knowledge/aircraft/FINDINGS.md C172-3).

const KEYS := ["atmosphere/pressure_pa", "fdm/cas_mps", "fdm/tas_mps", "fdm/alpha_rad", "fdm/flap_deg",
	"systems/alternate_static", "failures/pitot_blocked", "failures/static_blocked", "icing/pitot_blocked",
	"icing/static_blocked", "systems/pitot_static/pitot_pa", "systems/pitot_static/static_pa", "systems/pitot_static/oat_k"]


## KIAS the instrument sees at this KCAS, flap angle and angle of attack (sea level, normal static source).
static func _kias(ps: PitotStatic, kcas: float, flap_deg: float, alpha_deg: float) -> float:
	Props.set_v("atmosphere/pressure_pa", 101325.0)
	Props.set_v("fdm/cas_mps", kcas * Units.KT)
	Props.set_v("fdm/tas_mps", kcas * Units.KT)
	Props.set_v("fdm/flap_deg", flap_deg)
	Props.set_v("fdm/alpha_rad", deg_to_rad(alpha_deg))
	ps.update()
	var qc := Props.get_f("systems/pitot_static/pitot_pa") - Props.get_f("systems/pitot_static/static_pa")
	return AtmosphereISA.cas_from_qc(qc) / Units.KT


## Run f(ps) on a PitotStatic for this aircraft with the probe props cleared; the Props tree is given back as it was.
static func _with(aircraft_id: String, f: Callable) -> String:
	var snap: Dictionary = Props._p.duplicate(true)
	for k in KEYS:
		Props._p.erase(k)
	var ps := PitotStatic.new()
	ps.def = AircraftDef.load_def(aircraft_id)
	var err: String = f.call(ps)
	ps.free()
	Props._p = snap
	return err


func test_asi_c172_reads_book_kias() -> String:
	return _with("c172", func(ps: PitotStatic) -> String:
		# [KCAS, flap deg, alpha deg (about the 1 g value), book KIAS, tolerance]
		var cases := [
			[53.0, 0.0, 16.0, 48.0, 1.5],   # clean stall, Fig 5-3
			[62.0, 0.0, 11.0, 60.0, 1.0],   # Fig 5-1 flaps up
			[70.0, 0.0, 8.0, 70.0, 1.0],
			[87.0, 0.0, 4.0, 90.0, 1.0],
			[117.0, 0.0, 1.0, 120.0, 1.0],
			[51.0, 10.0, 14.0, 43.0, 1.5],  # flaps 10 stall
			[63.0, 10.0, 8.0, 60.0, 1.0],
			[89.0, 10.0, 3.0, 90.0, 1.0],
			[48.0, 30.0, 14.0, 40.0, 1.5],  # flaps FULL stall
			[50.0, 30.0, 12.0, 40.0, 1.5],  # Fig 5-1 flaps FULL 40 KIAS
			[63.0, 30.0, 7.0, 60.0, 1.0],
			[72.0, 20.0, 5.0, 70.5, 0.5],   # between the 10 and FULL tables: blended (71.1 at 10, 70 at FULL)
		]
		for c in cases:
			var got := _kias(ps, c[0], c[1], c[2])
			if absf(got - c[3]) > c[4]:
				return "%.0f KCAS flaps %.0f alpha %.0f: ASI %.1f, book %.1f KIAS" % [c[0], c[1], c[2], got, c[3]]
		return "")


## C172-12: the alternate (cabin) static source reads the book's table ([IM] Fig 5-1 sheet 2, flaps up), and the
## altimeter rises by tens of feet, under 50 ft in the normal range. (Before: a fixed -0.1 inHg, +94 ft and the ASI +10 kt
## and more at 100 KCAS.)
func test_asi_c172_alternate_static_reads_book() -> String:
	return _with("c172", func(ps: PitotStatic) -> String:
		Props.set_v("systems/alternate_static", true)
		for c in [[68.0, 70.0], [95.0, 100.0], [115.0, 120.0], [154.0, 160.0]]:  # [KCAS, book KIAS]
			var got := _kias(ps, c[0], 0.0, 4.0)
			if absf(got - c[1]) > 1.5:
				return "alternate static at %.0f KCAS: ASI %.1f, book %.0f KIAS" % [c[0], got, c[1]]
		_kias(ps, 100.0, 0.0, 4.0)
		var dp := 101325.0 - Props.get_f("systems/pitot_static/static_pa")
		var ft := dp / (1.225 * 9.80665) / 0.3048
		if ft < 15.0 or ft > 50.0:
			return "alternate static at 100 KCAS lifts the altimeter %.0f ft (book: under 50)" % ft
		return "")


func test_asi_angle_of_attack_adds_no_error() -> String:
	return _with("a320", func(ps: PitotStatic) -> String:
		# the A320 table is zero: what the probe reads must not change with alpha
		var flat := _kias(ps, 140.0, 0.0, 0.0)
		var high := _kias(ps, 140.0, 0.0, 10.0)
		if absf(flat - 140.0) > 0.2 or absf(high - flat) > 0.2:
			return "A320 140 KCAS: ASI %.1f at alpha 0, %.1f at alpha 10 (want 140 both)" % [flat, high]
		return "")
