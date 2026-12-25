extends RefCounted
## The ram air turbine and the emergency generator (systems/airliner_hydraulics.gd, airliner_electrical.gd), run together as
## in the game. Book: docs/knowledge/aircraft/a320_systems.md (NTSB AAR-10/03 1.6.5, AAIB 2/2008 1.6.5.4): all main AC lost
## above 100 kt puts the RAT out, it pressurises BLUE, BLUE drives the generator that feeds AC ESS and, by the ESS TR, DC ESS.

const F = preload("res://tests/airliner_fixtures.gd")
const E := "systems/electrical/"


## Electrical and hydraulics, engines at 60 % N2, everything normal, `kt` CAS, for 15 s.
func _rig(kt: float, wow := false) -> Array:
	F.engines(60.0, 60.0, wow)
	Props.set_v("fdm/cas_mps", kt * Units.KT)
	var rig := [F.node(AirlinerElectrical, F.def()), F.node(AirlinerHydraulics, F.def())]
	F.run(rig, 15.0, 0.05)
	return rig


func _lose_generators(on := true) -> void:
	Props.set_v("failures/gen1", on)
	Props.set_v("failures/gen2", on)


func _free(rig: Array) -> void:
	for n in rig:
		n.free()


func test_airliner_rat_powers_blue_and_the_essential_buses() -> String:
	return F.guard(func():
		var rig := _rig(250.0)
		var normal: bool = not Props.get_b("hyd/rat_out") and not Props.get_b(E + "emer_gen_on")
		F.engines(5.0, 5.0, false)  # both engines out: no generators, no engine pumps
		F.run(rig, 1.5, 0.05)
		var first: String = Props.get_v(E + "ac_ess_src")  # the batteries bridge the gap
		F.run(rig, 60.0, 0.05)
		var blue: float = rig[1].psi.blue
		var src := [Props.get_v(E + "ac_ess_src"), Props.get_v(E + "dc_ess_src"), Props.get_v(E + "dc_bat_src")]
		var volts := Props.get_f(E + "dc_ess_v")
		var amps := Props.get_f(E + "battery_amps")
		var load_pct := Props.get_f(E + "emer_gen_load_pct")
		var surfaces := [Props.get_f("systems/hydraulics/slats_rate_factor"), Props.get_f("systems/hydraulics/flaps_rate_factor")]
		var out: bool = Props.get_b("hyd/rat_out") and Props.get_b(E + "emer_gen_on") and Props.get_b(E + "emer") and not Props.get_b(E + "ac1_on")
		var wa: AirlinerWarnings = F.node(AirlinerWarnings, F.def())
		wa.update()
		var memo: String = Props.get_v("ewd/memo_text")
		wa.free()
		_free(rig)
		if not normal:
			return "the RAT must stay in with the generators on line"
		if first != "INV":
			return "before the RAT is out the batteries feed AC ESS, got " + first
		if not out:
			return "both generators lost at 250 kt: want the RAT out, the emergency generator on, AC 1 still dead"
		if blue < 2400.0:
			return "the RAT should hold BLUE up (%.0f psi)" % blue
		if src != ["EMER", "ESS TR", "BAT"] or not is_equal_approx(volts, 28.0):
			return "AC ESS / DC ESS / DC BAT sources %s, DC ESS %.1f V" % [src, volts]
		if amps >= 0.0 or amps < -8.0:
			return "the batteries should carry DC BAT only (%.1f A)" % amps
		if load_pct <= 0.0 or load_pct >= 100.0:
			return "emergency generator load %.0f %%" % load_pct
		if surfaces != [0.5, 0.0]:
			return "on BLUE alone the slats run at half speed and the flaps not at all, got %s" % [surfaces]
		if not "RAT OUT" in memo or not "EMER GEN" in memo:
			return "memo should show RAT OUT and EMER GEN: " + memo
		return "")


func test_airliner_rat_stays_in_when_it_should() -> String:
	return F.guard(func():
		var bad := ""
		for c in [["below 100 kt", 90.0, false, false, 20.0], ["on the ground", 130.0, true, false, 20.0],
				["with the APU generator on", 250.0, false, true, 20.0], ["for a 0.5 s bus transfer", 250.0, false, false, 0.5]]:
			var rig := _rig(c[1], c[2])
			Props.set_v("apu/running", c[3])
			_lose_generators()
			F.run(rig, c[4], 0.05)
			_lose_generators(false)
			F.run(rig, 10.0, 0.05)
			if Props.get_f("hyd/rat_pos") > 0.0:
				bad = "the RAT came out " + c[0]
			Props.set_v("apu/running", false)
			_free(rig)
		return bad)


func test_airliner_emer_gen_needs_blue_and_airspeed() -> String:
	return F.guard(func():
		var rig := _rig(250.0)
		_lose_generators()
		F.run(rig, 20.0, 0.05)
		var on := Props.get_b(E + "emer_gen_on")
		Props.set_v("failures/hyd_B", true)
		F.run(rig, 10.0, 0.05)
		var no_blue: String = Props.get_v(E + "ac_ess_src")
		Props.set_v("failures/hyd_B", false)
		F.run(rig, 10.0, 0.05)
		var again := Props.get_b(E + "emer_gen_on")
		F.engines(5.0, 5.0, true)  # landing roll: the turbine slows down
		Props.set_v("fdm/cas_mps", 40.0 * Units.KT)
		F.run(rig, 30.0, 0.05)
		var slow: String = Props.get_v(E + "ac_ess_src")
		_free(rig)
		if not on or not again:
			return "emergency generator should run on the RAT (%s, after BLUE came back %s)" % [on, again]
		if no_blue != "INV" or slow != "INV":
			return "without BLUE (%s) or airspeed (%s) the batteries take AC ESS" % [no_blue, slow]
		return "")


func test_airliner_rat_stays_out_and_is_saved() -> String:
	return F.guard(func():
		var rig := _rig(250.0)
		_lose_generators()
		F.run(rig, 20.0, 0.05)
		_lose_generators(false)
		F.run(rig, 5.0, 0.05)
		var back: bool = Props.get_v(E + "ac_ess_src") == "AC1" and not Props.get_b(E + "emer_gen_on") and Props.get_b("hyd/rat_out")
		var saved: Dictionary = JSON.parse_string(JSON.stringify(rig[1].save_state()))
		var other: AirlinerHydraulics = F.node(AirlinerHydraulics, F.def())
		other.load_state(saved)
		var kept := other.rat and other.rat_pos == 1.0
		other.load_state({"psi": saved.psi})  # a save from before the RAT existed
		var stowed := not other.rat and other.rat_pos == 0.0
		other.free()
		_free(rig)
		if not back:
			return "generators back: AC ESS on AC 1, the emergency generator off, the RAT still out"
		return "" if kept and stowed else "RAT state in a save: kept %s, old save stowed %s" % [kept, stowed])
