extends RefCounted
## GFC 700 of the Cessna 208B (systems/gfc700*.gd), closed loop with the real FDM (tests/c208_ap_rig.gd): altitude and heading
## hold in calm air and in light turbulence, a HDG turn within the bank limit, ALTS captures from VS and FLC climbs, FLC speed,
## the disconnects (pilot force, pilot trim, AP DISC) and the engagement interlocks (no power, AHRS failed). The nav modes:
## tests/test_c208_autopilot_nav.gd.

const FT := 0.3048
const KT := 0.514444

var _rigs: Array = []
var _db: NavDatabase


func teardown() -> void:
	for r in _rigs:
		r.free_all()
	_rigs.clear()


func _rig(alt_ft: float, kias: float, hdg: float, o := {}) -> C208ApRig:
	if _db == null:
		_db = NavDatabase.new()
	var r := C208ApRig.new(_db, 0.0, 0.0, alt_ft * FT, hdg, kias, o)
	_rigs.append(r)
	return r


## AP on, then ALT and HDG: 3 minutes within 50 ft and 3 deg.
func _hold(turb: float) -> String:
	var r := _rig(8000.0, 150.0, 90.0, {"turb": turb, "seed": 7})
	r.press("ap")
	if not Props.get_b("ap/ap1") or Props.get_v("ap/fma/lateral") != "ROL" or Props.get_v("ap/fma/vertical") != "PIT":
		return "AP did not engage in ROL / PIT: %s" % r.fma()
	r.press("alt")
	r.press("hdg")
	var ref: float = Props.get_f("ap/sel_alt_ft")
	var worst_ft := 0.0
	var worst_deg := 0.0
	var trim0 := Props.get_f("controls/pitch_trim")
	for k in r.ticks(180.0):
		r.step()
		worst_ft = maxf(worst_ft, absf(r.alt_ft() - ref))
		worst_deg = maxf(worst_deg, absf(wrapf(r.hdg_deg() - 90.0, -180.0, 180.0)))
	print("    hold 3 min (turbulence %.1f): worst %.0f ft, %.2f deg; trim %.3f -> %.3f, %s" % [turb, worst_ft, worst_deg,
		trim0, Props.get_f("controls/pitch_trim"), r.fma()])
	if not Props.get_b("ap/ap1") or Props.get_v("ap/fma/vertical") != "ALT" or Props.get_v("ap/fma/lateral") != "HDG":
		return "modes changed: %s" % r.fma()
	if worst_ft > 50.0 or worst_deg > 3.0:
		return "altitude off by up to %.0f ft (50), heading by %.1f deg (3)" % [worst_ft, worst_deg]
	return ""


func test_altitude_and_heading_hold_calm() -> String:
	return _hold(0.0)


func test_altitude_and_heading_hold_light_turbulence() -> String:
	return _hold(0.3)


func test_hdg_turn_within_the_bank_limit() -> String:
	var r := _rig(6000.0, 150.0, 90.0)
	r.press("ap")
	r.press("alt")
	r.press("hdg")
	Props.set_v("controls/g1000/hdg_bug_deg", MagField.mag_from_grid(210.0, Vector2.ZERO))  # the rig flies at the origin
	var worst := 0.0
	var alt0 := r.alt_ft()
	var alt_worst := 0.0
	for k in r.ticks(90.0):
		r.step()
		worst = maxf(worst, absf(r.bank_deg()))
		alt_worst = maxf(alt_worst, absf(r.alt_ft() - alt0))
	var err := absf(wrapf(r.hdg_deg() - 210.0, -180.0, 180.0))
	print("    HDG 090 -> 210: worst bank %.1f deg, heading error %.1f deg after 90 s, altitude within %.0f ft" % [worst, err, alt_worst])
	if worst > 25.0:
		return "banked %.1f deg (limit 25)" % worst
	if worst < 15.0:
		return "the turn was too shallow: %.1f deg" % worst
	if alt_worst > 100.0:
		return "lost %.0f ft in the turn" % alt_worst
	return "" if err < 3.0 else "heading %.1f deg off the bug after 90 s" % err


## Climb 2,000 ft to the selected altitude in VS (1,000 ft/min) or FLC (110 KIAS) with climb power; overshoot < 100 ft.
func _alts(mode: String) -> String:
	var r := _rig(4000.0, 140.0, 0.0)
	Props.set_v("controls/g1000/alt_sel_ft", 6000.0)
	r.press("ap")
	if mode == "VS":
		r.press("vs")
		r.press("nose_up", 10)
	else:
		r.press("flc")
		r.press("nose_up", 30)  # 140 -> 110 KIAS
	if Props.get_v("ap/fma/vertical_armed") != "ALTS":
		return "%s: ALTS not armed: %s" % [mode, r.fma()]
	Props.set_v("controls/throttle", 0.85)
	var peak := 0.0
	var seen := []
	for k in r.ticks(240.0):
		r.step()
		peak = maxf(peak, r.alt_ft())
		var v := str(Props.get_v("ap/fma/vertical", ""))
		if seen.is_empty() or seen[-1] != v:
			seen.append(v)
	print("    %s climb to 6,000: modes %s, peak %.0f ft, now %.0f ft, %.0f KIAS" % [mode, seen, peak, r.alt_ft(), r.kias()])
	if seen != [mode, "ALTS", "ALT"]:
		return "%s: vertical modes %s, want [%s, ALTS, ALT]" % [mode, seen, mode]
	if peak - 6000.0 > 100.0:
		return "%s: overshot by %.0f ft" % [mode, peak - 6000.0]
	return "" if absf(r.alt_ft() - 6000.0) < 50.0 else "%s: settled at %.0f ft" % [mode, r.alt_ft()]


func test_alts_capture_from_a_vs_climb() -> String:
	return _alts("VS")


func test_alts_capture_from_an_flc_climb() -> String:
	return _alts("FLC")


func test_flc_holds_the_speed() -> String:
	var r := _rig(4000.0, 140.0, 0.0)
	Props.set_v("controls/g1000/alt_sel_ft", 9000.0)
	r.press("ap")
	r.press("flc")
	r.press("nose_up", 30)
	Props.set_v("controls/throttle", 0.85)
	r.run(30.0)
	var worst := 0.0
	for k in r.ticks(60.0):
		r.step()
		worst = maxf(worst, absf(r.kias() - 110.0))
	print("    FLC 110 KIAS: worst %.1f kt over 60 s, climbing %.0f ft/min" % [worst, Props.get_f("fdm/vs_mps") / FT * 60.0])
	return "" if worst < 5.0 else "speed %.1f kt off 110 in FLC" % worst


## The real GFC 700: a pilot pulling on the yoke overpowers the servo (it slips) but does not disconnect it; the autotrim runs
## against the force (out of trim, ELE mistrim shown); let go, the AP flies back to its altitude and the trim comes back.
func test_pilot_force_overpowers_without_disconnect() -> String:
	var r := _rig(5000.0, 140.0, 0.0)
	r.press("ap")
	r.press("alt")
	var ref: float = Props.get_f("ap/sel_alt_ft")
	r.run(5.0)
	var trim0 := Props.get_f("controls/pitch_trim")
	var peak := 0.0
	var mis := ""
	for k in r.ticks(8.0):
		Props.set_v("controls/pitch", 0.4)  # the pilot pulls (an input device writes the stick every frame)
		r.step()
		peak = maxf(peak, r.alt_ft() - ref)
		if str(Props.get_v("ap/mistrim", "")) != "":
			mis = str(Props.get_v("ap/mistrim"))
	var trim1 := Props.get_f("controls/pitch_trim")
	var disc := not Props.get_b("ap/ap1") or Props.get_b("ap/disconnect_warning")
	for k in r.ticks(60.0):
		Props.set_v("controls/pitch", 0.0)  # let go (a keyboard at rest writes 0)
		r.step()
	var back := r.alt_ft() - ref
	print("    pull 0.4 for 8 s: %+.0f ft at most, mistrim %s, trim %.3f -> %.3f; 60 s after release %+.0f ft, trim %.3f, mistrim '%s'" % [
		peak, mis, trim0, trim1, back, Props.get_f("controls/pitch_trim"), Props.get_v("ap/mistrim", "")])
	if disc:
		return "the pilot's force disconnected the AP"
	if mis != "DN":
		return "no elevator mistrim (DN) while the pilot pulled: '%s'" % mis
	if trim1 >= trim0 - 0.01:
		return "the autotrim did not run against the pull: %.3f -> %.3f" % [trim0, trim1]
	if peak < 20.0:
		return "the pull did not overpower the servo (%.0f ft)" % peak
	if absf(back) > 50.0 or str(Props.get_v("ap/mistrim", "")) != "":
		return "after release: %+.0f ft from the altitude, mistrim '%s'" % [back, Props.get_v("ap/mistrim", "")]
	return "" if Props.get_b("ap/ap1") else "AP dropped out"


func test_disconnect_on_pilot_trim_and_ap_disc() -> String:
	var r := _rig(5000.0, 140.0, 0.0)
	r.press("ap")
	r.run(2.0)
	Props.set_v("controls/pitch_trim", Props.get_f("controls/pitch_trim") + 0.02)  # the trim switch
	r.step()
	if Props.get_b("ap/ap1"):
		return "manual trim did not disconnect the AP"
	r.press("ap")
	r.run(1.0)
	if not Props.get_b("ap/ap1"):
		return "AP did not engage again"
	r.press("disc")
	if Props.get_b("ap/ap1") or Props.get_b("ap/yd"):
		return "AP DISC left AP %s / YD %s" % [Props.get_b("ap/ap1"), Props.get_b("ap/yd")]
	return ""


## The AFCS key strip bumps the same counters as the keys, and the PFD draws the status box with the GFC 700's words.
func test_afcs_strip_and_pfd_status_box() -> String:
	var r := _rig(5000.0, 140.0, 0.0)
	var keys := G1000AfcsKeys.new()
	var pfd := G1000Pfd.new()
	var err := ""
	keys.dry_paint()
	keys._press("ap", MOUSE_BUTTON_LEFT, Vector2.ZERO)
	keys._press("vs", MOUSE_BUTTON_LEFT, Vector2.ZERO)
	r.step()
	if not Props.get_b("ap/ap1") or Props.get_v("ap/fma/vertical") != "VS":
		err = "strip clicks AP, VS gave %s" % r.fma()
	elif G1000AfcsKeys.state("vs") != 2 or G1000AfcsKeys.state("ap") != 2:
		err = "the strip does not show AP / VS active"
	elif pfd.dry_paint() < 50:
		err = "the PFD drew almost nothing"
	keys.free()
	pfd.free()
	return err


func test_not_engageable_without_power_or_ahrs() -> String:
	var r := _rig(5000.0, 140.0, 0.0)
	Props.set_v("systems/electrical/avionics_powered", false)
	r.press("ap")
	if Props.get_b("ap/ap1"):
		return "engaged without avionics power"
	Props.set_v("systems/electrical/avionics_powered", true)
	Props.set_v("failures/ahrs", true)
	r.press("ap")
	if Props.get_b("ap/ap1"):
		return "engaged with the AHRS failed"
	Props.set_v("failures/ahrs", false)
	r.press("ap")
	if not Props.get_b("ap/ap1"):
		return "did not engage with power and AHRS"
	Props.set_v("systems/electrical/avionics_powered", false)
	r.step()
	if Props.get_b("ap/ap1") or not Props.get_b("ap/disconnect_red"):
		return "power loss: AP %s, red alert %s" % [Props.get_b("ap/ap1"), Props.get_b("ap/disconnect_red")]
	return ""
