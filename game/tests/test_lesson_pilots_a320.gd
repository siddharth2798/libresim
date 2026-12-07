extends RefCounted
## The scripted A320 crew of the challenge probe (tests/lesson_pilots_a320.gd): the pure parts (wind components, the Vapp additive
## and its limits, the configuration table, the pilot kinds) against the A320 variant of the challenge it flies. The A320 blocks of
## challenges.json themselves are tests/test_a320_challenge_drafts.gd.

const Crew := preload("res://tests/lesson_pilots_a320.gd")


func test_wind_components() -> String:
	# Pune: wind from 004 on runway 28 (273.5 true) is a crosswind from the right and no headwind
	var xw := Crew.crosswind_kt(4.0, 15.0, 273.5)
	var hw := Crew.headwind_kt(4.0, 15.0, 273.5)
	if absf(xw - 15.0) > 0.01 or absf(hw) > 0.2:
		return "090 degrees off the runway is all crosswind (from the right): xw %.2f hw %.2f" % [xw, hw]
	# Mumbai: 240 on runway 27 (269.4): the wind is 29 degrees to the left of the nose, a headwind with a crosswind from the left
	hw = Crew.headwind_kt(240.0, 20.0, 269.4)
	xw = Crew.crosswind_kt(240.0, 20.0, 269.4)
	if absf(hw - 20.0 * cos(deg_to_rad(29.4))) > 0.01 or xw >= 0.0 or absf(xw + 20.0 * sin(deg_to_rad(29.4))) > 0.01:
		return "240/20 on 269.4: hw %.2f (want 17.4) xw %.2f (want -9.8, from the left)" % [hw, xw]
	if Crew.headwind_kt(90.0, 10.0, 270.0) > -9.9:
		return "a wind from behind is a tailwind (negative headwind)"
	return ""


func test_vapp_additive_is_a_third_of_the_headwind_between_5_and_15_kt() -> String:
	var rows := [[0.0, 5.0], [9.0, 5.0], [15.0, 5.0], [21.0, 7.0], [30.0, 10.0], [45.0, 15.0], [90.0, 15.0], [-12.0, 5.0]]  # headwind -> additive
	for r in rows:
		var a := Crew.wind_additive_kt(r[0])
		if absf(a - float(r[1])) > 0.001:
			return "headwind %.0f kt gives +%.2f kt, want +%.0f" % [r[0], a, r[1]]
	# the whole Vapp: Vls 134.1 kt, wind 240/20 on 269.4 (headwind 17.4 kt): +5.8 kt
	var v := Crew.vapp_kt(134.1, 240.0, 20.0, 269.4)
	if absf(v - (134.1 + 17.4 / 3.0)) > 0.1:
		return "Vapp %.2f, want %.2f" % [v, 134.1 + 17.4 / 3.0]
	if absf(Crew.vapp_kt(134.1, 4.0, 15.0, 273.5) - 139.1) > 0.001:
		return "a pure crosswind adds the 5 kt minimum"
	return ""


func test_configuration_goes_one_detent_at_a_time_inside_the_flap_speeds() -> String:
	var L := Crew.LEVER_CONF3
	var F := Crew.LEVER_FULL
	if Crew.next_lever(3, 1600.0, 160.0, true) != L:
		return "CONF 2 on the path at 160 kt: CONF 3 next"
	if Crew.next_lever(3, 1600.0, 160.0, false) != 3:
		return "off the path the crew waits"
	if Crew.next_lever(3, 1600.0, 190.0, true) != 3:
		return "above VFE CONF 3 (185 kt) the flaps stay"
	if Crew.next_lever(L, 1800.0, 150.0, true) != F:
		return "CONF 3 below 1,900 ft and 156 kt: FULL next"
	if Crew.next_lever(L, 2400.0, 150.0, true) != L:
		return "above 1,900 ft FULL waits"
	if Crew.next_lever(L, 1800.0, 165.0, true) != L:
		return "above 156 kt FULL waits (VFE FULL is 177 kt, the crew slows first)"
	if Crew.next_lever(L, 1000.0, 150.0, true, 400.0) != L or Crew.next_lever(L, 390.0, 150.0, true, 400.0) != F:
		return "the late-flaps pilot selects FULL only below 400 ft"
	if Crew.next_lever(F, 500.0, 135.0, true) != F:
		return "FULL stays FULL"
	return ""


func test_pilot_kinds() -> String:
	var g := Crew.options({})
	if g.kind != "good" or g.vbias != 0.0 or g.autobrake != 2 or g.full_ra_ft != Crew.FULL_BELOW_RA_FT or g.path_low_ft != 0.0:
		return "the good pilot: %s" % [g]
	if Crew.options({"pilot": "fast"}).vbias != 20.0 or Crew.options({"pilot": "fast", "vbias": "3"}).vbias != 23.0:
		return "the fast pilot flies Vapp + 20 kt (+ --vbias)"
	if Crew.options({"pilot": "late_flaps"}).full_ra_ft != 400.0 or Crew.options({"pilot": "short"}).path_low_ft <= 0.0:
		return "late flaps and short"
	if Crew.options({"pilot": "nobrake"}).autobrake != 0 or Crew.options({"pilot": "flare_late"}).flare_ra_ft >= Crew.FLARE_RA_FT:
		return "no brakes and a late flare"
	var sf := Crew.options({"autobrake": "3", "reverse": "2", "aim": "150"})
	if g.reverse != 1 or g.aim_m != 300.0 or sf.autobrake != 3 or sf.reverse != 2 or sf.aim_m != 150.0 or Crew.options({"pilot": "nobrake", "autobrake": "3"}).autobrake != 0:
		return "short field options: --autobrake=3 --reverse=2 --aim=150 (the no-brakes pilot still uses none): %s %s" % [g, sf]
	if Crew.options({"p_dec_kp": "0.3"}).gains.get("dec_kp", 0.0) != 0.3:
		return "--p_<gain> reaches the crew"
	return ""


func test_the_crew_flies_the_challenge_the_a320_variant_resolves_to() -> String:
	# the crew's Vapp rule is the card's: the crew reads the setup's wind, the card its vapp var; both give Vls + the additive
	var c172: Dictionary = ChallengeCatalog.find("xwind_pune")
	var e: Dictionary = ChallengeCatalog.find("xwind_pune", "a320")
	if e.is_empty() or e.setup.wind_kt == c172.setup.wind_kt or c172.setup.wind_kt != 15.0:
		return "the A320 has its own wind (22 kt), the Cessna's 15 kt is unchanged: %s / %s" % [e.get("setup", {}).get("wind_kt"), c172.setup.wind_kt]
	var rw := TrainingSnapshot.new()
	rw.find_runway(SetupChecks.runways(), str(e.setup.airport), str(e.setup.runway))
	var xw := Crew.crosswind_kt(float(e.setup.wind_dir_deg), float(e.setup.wind_kt), float(rw.rw.hdg))
	if absf(xw - 22.0) > 0.3 or Crew.wind_additive_kt(Crew.headwind_kt(float(e.setup.wind_dir_deg), float(e.setup.wind_kt), float(rw.rw.hdg))) != Crew.WIND_ADD_MIN_KT:
		return "22 kt across the runway from the right and the 5 kt minimum additive: xwind %.2f" % xw
	if e.setup.fuel_gal != 4500.0 or float(c172.setup.fuel_gal) != 17.0:
		return "the A320 carries its own payload; the Cessna's is untouched"
	return ""
