extends RefCounted
## Derived challenge data (training/challenge_resolve.gd and its helpers): templates, wind from the runway heading, a target
## density altitude, scaling to the aircraft, shared rules and grades, per-aircraft variants, and the validator that rejects
## each class of bad input. The frozen-copy guardrail is tests/test_challenge_golden.gd.

var _file = null


func _json() -> Dictionary:
	if _file == null:
		_file = JSON.parse_string(FileAccess.get_file_as_string(ChallengeCatalog.PATH))
	return _file


func _raw(id: String) -> Dictionary:
	for c in _json().challenges:
		if c.id == id:
			return (c as Dictionary).duplicate(true)
	return {}


func _resolve(raw: Dictionary, aircraft := "c172") -> Dictionary:
	return ChallengeResolve.resolve(raw, aircraft, _json().shared, SetupChecks.runways())


## The errors of a raw challenge after `mutate` changed it.
func _errors_after(id: String, mutate: Callable, aircraft := "c172") -> Array:
	var raw := _raw(id)
	mutate.call(raw)
	return _resolve(raw, aircraft).errors


func _has(errs: Array, part: String) -> bool:
	return errs.any(func(e): return str(e).contains(part))


func _rw(setup: Dictionary) -> Dictionary:
	return ChallengeResolve.runway_of(SetupChecks.runways(), setup)


func test_the_catalog_loads_clean_and_once() -> String:
	var errs := ChallengeCatalog.errors()
	if not errs.is_empty():
		return "challenges.json does not validate: %s" % errs[0]
	if ChallengeCatalog.load_all().size() != 5 or not is_same(ChallengeCatalog.load_all(), ChallengeCatalog.load_all()):
		return "five challenges, the same list every time (parsed once)"
	if not is_same(ChallengeCatalog.find("spot_juhu"), ChallengeCatalog.find("spot_juhu", "c172")):
		return "find(id, the aircraft it was written for) is the cached challenge"
	return ""


func test_card_numbers_are_the_sims_numbers() -> String:
	var ch := ChallengeCatalog.find("strip_aamby")
	var rw := _rw(ch.setup)
	var a := AtmosphereISA.new()  # the flight's own maths (fdm_node: delta_t = temp_c - 15, qnh)
	a.delta_t = float(ch.setup.temp_c) - 15.0
	a.qnh_pa = float(ch.setup.qnh_hpa) * 100.0
	a.update(float(rw.elev))
	var da := AtmosphereISA.density_altitude(a.density) / 0.3048
	var facts := ChallengeSetup.facts(ch.setup, rw)
	if absf(float(facts.da_ft) - da) > 1.0:
		return "da_ft fact %.1f, AtmosphereISA %.1f" % [facts.da_ft, da]
	var re := RegEx.create_from_string("(?i)density altitude (?:is )?(?:about )?([0-9],[0-9]{3}) ft")
	var found := 0
	for text in [ch.summary, ch.goal]:
		for m in re.search_all(text):
			found += 1
			if float(m.get_string(1).replace(",", "")) != snappedf(da, 100.0):
				return "the card says %s, the sim's air is %.0f ft (to 100)" % [m.get_string(1), da]
	if found != 2:
		return "summary and goal each state the density altitude (found %d)" % found
	if not ch.summary.contains("true airspeed is %d %% above" % roundi((1.0 / sqrt(a.density / 1.225) - 1.0) * 100.0)):
		return "the TAS excess on the card: %s" % ch.summary
	if not ch.goal.contains("%d m in" % int(ch.stop_m)) or not ch.summary.contains("%s m strip" % ChallengeExpr.fmt(float(rw.length), 100.0)):
		return "the stop line and the runway length on the card: %s" % ch.goal
	# the speeds: the text, the Configure step and the approach band all come from one number
	var vapp := roundf(65.0 + 4.0)
	var between: Array = ch.steps[0].done.filter(func(c): return c[0] == "ias")[0][2]
	if between != [vapp - 7.0, vapp + 5.0] or not ch.steps[0].text.contains("%d knots" % int(vapp)):
		return "Configure: %s / %s" % [between, ch.steps[0].text]
	var app: Dictionary = ch.grades.filter(func(g): return g.name == "app_ias")[0]
	if app.good != [vapp - 3.0, vapp + 3.0]:
		return "approach band %s" % [app.good]
	# a texts' {n} / {step} stay for the run time
	# (the Mumbai ILS is the A320's: its before-the-runway rule is the one that names the step)
	var ils_rules: Array = ChallengeCatalog.find("ils_mumbai_night").abort.filter(func(r): return str(r.reason).begins_with("You touched the ground during the approach"))
	if ils_rules.size() != 1 or not ils_rules[0].reason.contains("{n}") or not ils_rules[0].reason.contains("{step}"):
		return "{n} and {step} must survive the templates: %s" % [ils_rules]
	return ""


func test_number_formats() -> String:
	var cases := [[5101.0, 100.0, "5,100"], [1195.7, 100.0, "1,200"], [992.0, 1.0, "992"], [0.5, 0.5, "0.5"], [-3.0, 1.0, "-3"],
		[2277.0, 10.0, "2,280"], [12.0, 0.1, "12.0"], [0.0, 1.0, "0"]]
	for c in cases:
		var got := ChallengeExpr.fmt(c[0], c[1])
		if got != c[2]:
			return "fmt(%s, %s) = '%s', wanted '%s'" % [c[0], c[1], got, c[2]]
	var errs := []
	var v := ChallengeExpr.number("round(vref*0.94)", {"vref": 65.0}, errs, "t")
	if v != 61.0 or not errs.is_empty():
		return "round(65*0.94) = %s %s" % [v, errs]
	if ChallengeExpr.number("vso*1.3", {"vso": 40.0}, errs, "t") != 52.0:
		return "40 * 1.3 must be 52 exactly after tidying"
	ChallengeExpr.number("nope*2", {"vso": 40.0}, errs, "t")
	return "" if _has(errs, "nope") else "an unknown name must be an error that names the expression"


func test_wind_direction_comes_from_the_runway_heading() -> String:
	var cases := [[90.0, 10.0, 0.0, "right", 90.0, 10.0], [90.0, 0.0, 10.0, "right", 180.0, 10.0], [90.0, 0.0, 10.0, "left", 0.0, 10.0],
		[90.0, -10.0, 0.0, "right", 270.0, 10.0], [273.53, 0.0, 15.0, "right", 4.0, 15.0], [317.26, 13.4, 4.2, "left", 300.0, 14.0]]
	for c in cases:
		var w := ChallengeSetup.wind_from_block({"head_kt": c[1], "cross_kt": c[2], "side": c[3]}, c[0])
		if w.wind_dir_deg != c[4] or w.wind_kt != c[5]:
			return "runway %.2f head %s cross %s %s: got %s, wanted %s / %s" % [c[0], c[1], c[2], c[3], w, c[4], c[5]]
	# every challenge written with a wind block: its components, recomputed from the derived direction, are the ones written
	# (for each aircraft that flies it: the A320's own block when its per_aircraft patch states one, else the base block; the Mumbai
	# ILS is A320-only, so find(id) is the A320's challenge and the base block is checked for the Cessna's resolve of it as well)
	for raw in _json().challenges:
		for ac in ["c172", "a320"]:
			var block = raw.setup.get("wind", null)
			var patch = raw.get("per_aircraft", {}).get(ac, {}).get("setup", {})
			if patch is Dictionary and patch.has("wind"):
				block = patch.wind
			if block == null:
				continue
			var ch := ChallengeCatalog.find(raw.id, ac)
			if ch.is_empty():
				continue  # it does not resolve for that aircraft (a stop line past the runway)
			var hdg := float(_rw(ch.setup).hdg)
			var rel := deg_to_rad(float(ch.setup.wind_dir_deg) - hdg)
			var head: float = float(ch.setup.wind_kt) * cos(rel)
			var cross: float = float(ch.setup.wind_kt) * sin(rel)
			var want_cross: float = float(block.cross_kt) * (-1.0 if block.side == "left" else 1.0)
			if absf(head - float(block.head_kt)) > 0.6 or absf(cross - want_cross) > 0.6:
				return "%s (%s): wind %s/%s on %.1f gives head %.1f cross %.1f, written %s" % [raw.id, ac, ch.setup.wind_dir_deg, ch.setup.wind_kt, hdg, head, cross, block]
	var f := ChallengeSetup.facts(ChallengeCatalog.find("xwind_pune").setup, _rw(ChallengeCatalog.find("xwind_pune").setup))
	return "" if f.wind_side == "right" and f.lee_side == "left" and absf(float(f.xwind_kt) - 15.0) < 0.1 else "xwind_pune facts: %s" % [f]


func test_a_target_density_altitude_round_trips() -> String:
	for elev in [0.0, 694.0, 1800.0]:
		for qnh in [1008.0, 1013.25]:
			for target in [0.0, 2500.0, 5100.0, 8000.0]:
				var t := ChallengeSetup.temp_for_density_altitude(target, elev, qnh)
				var back := float(ChallengeSetup.air(elev, t, qnh).da_ft)
				if absf(back - target) > 10.0:  # temp_c is kept to 0.1 C, about 12 ft of density altitude
					return "DA %.0f ft at %.0f m, QNH %.2f: temp %.1f C gives %.0f ft" % [target, elev, qnh, t, back]
	if ChallengeSetup.temp_for_density_altitude(0.0, 0.0, 1013.25) != 15.0:
		return "standard day: 15 C at sea level has density altitude 0"
	var ch := ChallengeCatalog.find("strip_aamby")
	if ch.setup.has("da_ft") or float(ch.setup.temp_c) != 38.5:
		return "strip_aamby: da_ft 5100 at QNH 1008 over VAAV is temp_c 38.5, got %s" % ch.setup.get("temp_c")
	return ""


func test_temperature_and_pressure_are_never_inherited() -> String:
	for c in ChallengeCatalog.load_all():
		if not c.setup.has("temp_c") or not c.setup.has("qnh_hpa"):
			return "%s: temp_c and qnh_hpa must be in the resolved setup" % c.id
	var raw := _raw("spot_juhu")
	raw.setup.erase("temp_c")
	raw.setup.erase("qnh_hpa")
	var res := _resolve(raw)
	if float(res.entry.setup.temp_c) != float(Session.DEFAULT.temp_c) or float(res.entry.setup.qnh_hpa) != float(Session.DEFAULT.qnh_hpa):
		return "a setup that states neither gets the game default, not the pilot's: %s" % res.entry.setup
	return ""


func test_speeds_and_lengths_scale_to_the_aircraft() -> String:
	var perf := AircraftDef.load_def("a320").section("performance")
	if perf.is_empty():
		return "the A320 has no performance block (game/aircraft/a320/aircraft.json)"
	var raw := _raw("short_konkan")
	raw.setup.airport = "VABB"  # a runway long enough for the airliner: only the scaling is under test
	raw.setup.runway = "27"
	var res := _resolve(raw, "a320")
	if not res.errors.is_empty():
		return "short_konkan on the A320: %s" % res.errors[0]
	var ch: Dictionary = res.entry
	var vapp := roundf(float(perf.vref_kias) * 0.94)
	if not ch.summary.contains("%d knots" % int(vapp)):
		return "approach speed %d kt should be on the card: %s" % [vapp, ch.summary]
	var td: Dictionary = ch.grades.filter(func(g): return g.name == "td_ias")[0]
	if absf(float(td.good[0]) - float(perf.vso_kias) * 1.125) > 0.01 or absf(float(td.ok[1]) - float(perf.vso_kias) * 1.425) > 0.01:
		return "touchdown speed band %s / %s against Vso %s" % [td.good, td.ok, perf.vso_kias]
	var sigma := float(ChallengeSetup.facts(ch.setup, _rw(ch.setup)).sigma)
	if absf(float(ch.stop_m) - snappedf(float(perf.landing_distance_m) / sigma * 1.02, 10.0)) > 0.01:
		return "stop line %s from landing distance %s / sigma %.3f" % [ch.stop_m, perf.landing_distance_m, sigma]
	var c172 := ChallengeCatalog.find("short_konkan")
	if float(ch.stop_m) <= float(c172.stop_m):
		return "an airliner needs a longer stop line than the C172's %s: %s" % [c172.stop_m, ch.stop_m]
	if ChallengeCatalog.find("short_konkan", "a320").get("stop_m", 0.0) != 0.0:
		return "on the real 992 m strip the airliner's stop line is past the end of the runway: find() gives nothing"
	return ""


func test_aircraft_numbers_and_the_c172_fallback() -> String:
	var perf := {"vso_kias": 50.0, "vref_kias": 70.0, "landing_roll_m": 300.0, "landing_distance_m": 600.0}
	var r := ChallengeAircraft.from_block(perf, "c172")
	if r != {"vso": 50.0, "vref": 70.0, "roll": 300.0, "ld": 600.0}:
		return "the block's numbers win: %s" % r
	if ChallengeAircraft.from_block({}, "c172") != ChallengeAircraft.C172_FALLBACK:
		return "a C172 without a performance block uses the documented fallback"
	if not ChallengeAircraft.from_block({}, "a320").is_empty() or ChallengeAircraft.from_block({"vso_kias": 100.0}, "a320").size() != 1:
		return "another aircraft has only what its own block states"
	var live := ChallengeAircraft.refs("c172")
	return "" if live.has("vso") and live.has("vref") and live.has("roll") and live.has("ld") else "the C172's references: %s" % [live]


func test_shared_rules_and_grades_are_expanded_with_overrides() -> String:
	var spot := ChallengeCatalog.find("spot_juhu")
	if spot.abort.size() != 7:
		return "spot_juhu: 2 + 1 + 4 shared rules, found %d" % spot.abort.size()
	if spot.abort[1].when[0][2] != 80.0 or spot.abort[1].when[1][2] != 700.0:
		return "the challenge's vars change the shared too_low numbers: %s" % [spot.abort[1].when]
	if not str(spot.abort[3].tip).contains("before the bar") or spot.abort[4].tip != "Close the throttle after touchdown.":
		return "an override changes one tip and leaves the others: %s / %s" % [spot.abort[3].tip, spot.abort[4].tip]
	if spot.grades[1].weight != 1.0 or spot.grades[1].good != [-3.0, 3.0]:
		return "a shared grade used as it is: %s" % [spot.grades[1]]
	if ChallengeCatalog.find("xwind_pune").grades[0].weight != 2.0:
		return "a shared grade with its weight overridden"
	return ""


func test_per_aircraft_variants_patch_the_challenge() -> String:
	var raw := _raw("strip_aamby")
	raw.per_aircraft = {"c172": {"title": "Variant title", "setup": {"turbulence": 0.9, "convection": null}, "vars": {"max_sink_fpm": 900},
		"grades": {"td_sink": null, "stop_along": {"weight": 9}}, "abort": {"landed_short": null, "float": {"tip": "Float tip"}},
		"steps": {"configure": {"text": "Configure at {vapp}."}}}}
	var res := _resolve(raw)
	if not res.errors.is_empty():
		return "the variant should resolve: %s" % res.errors[0]
	var ch: Dictionary = res.entry
	if ch.title != "Variant title" or ch.setup.turbulence != 0.9 or ch.setup.has("convection"):
		return "top-level keys replace, setup merges and null removes: %s %s" % [ch.title, ch.setup]
	if ch.abort.size() != 8 or ch.abort.any(func(r): return r.reason == "You landed short of the runway."):
		return "a null removes a rule by its id (8 left of 9): %d" % ch.abort.size()
	if not ch.abort.any(func(r): return r.tip == "Float tip") or not ch.abort.any(func(r): return r.when.size() > 1 and r.when[1][2] == -900.0 and str(r.reason).contains("900 ft")):
		return "a rule keys patch and a var change reach the rules and texts"
	if ch.grades.any(func(g): return g.name == "td_sink") or ch.grades[0].weight != 9.0:
		return "a grade is removed by null and patched by name"
	if ch.steps[0].text != "Configure at 69.":
		return "a step is patched by id: %s" % ch.steps[0].text
	var other := _raw("strip_aamby")  # a variant for an aircraft only changes that aircraft
	other.per_aircraft = {"a320": {"title": "A320 title"}}
	return "" if _resolve(other).entry.title == "Mountain strip at Aamby Valley" and _resolve(other, "a320").entry.title == "A320 title" else "a variant must apply to its own aircraft only"


func test_the_validator_rejects_each_class_of_bad_input() -> String:
	if not _resolve(_raw("strip_aamby")).errors.is_empty():
		return "the unchanged challenge must validate"
	var cases := [
		["unknown key", "spot_juhu", func(r): r.colour = "red", "unknown key 'colour'"],
		["missing key", "spot_juhu", func(r): r.erase("goal"), "'goal' is missing"],
		["unknown setup key", "spot_juhu", func(r): r.setup.wnd_kt = 3, "unknown key 'wnd_kt'"],
		["unknown step key", "spot_juhu", func(r): r.steps[0].colour = 1, "steps[0]: unknown key"],
		["bad metric", "spot_juhu", func(r): r.steps[0].done[0][0] = "altitude", "bad condition"],
		["bad operator", "spot_juhu", func(r): r.steps[0].done[0][1] = "~", "bad condition"],
		["bad reduce", "short_konkan", func(r): r.steps[1].track[0].reduce = "median", "track"],
		["grade reads nothing", "spot_juhu", func(r): r.grades[0].name = "td_nothing", "reads nothing"],
		["abort range past the steps", "spot_juhu", func(r): r.abort.append({"steps": [0, 9], "when": [["wow", "==", 1]], "reason": "x"}), "outside the 3 steps"],
		["abort range backwards", "spot_juhu", func(r): r.abort.append({"steps": [2, 1], "when": [["wow", "==", 1]], "reason": "x"}), "first <= last"],
		["abort role in use", "spot_juhu", func(r): r.abort.append({"steps": ["flare", "flare"], "when": [["wow", "==", 1]], "reason": "x"}), "neither a step id nor a step role"],
		["abort without a reason", "spot_juhu", func(r): r.abort.append({"steps": [0, 0], "when": [["wow", "==", 1]]}), "no reason"],
		["stop line past the runway", "short_konkan", func(r): r.stop_m = 5000, "not inside the runway"],
		["spot without mark_m", "spot_juhu", func(r): r.erase("mark_m"), "needs mark_m"],
		["unknown mark", "spot_juhu", func(r): r.marks = ["cone"], "unknown mark"],
		["template with no value", "spot_juhu", func(r): r.summary = "Land at {nope} m.", "{nope}"],
		["bad expression", "short_konkan", func(r): r.grades[3].good = ["vapp-", 1], "bad expression"],
		["name the aircraft lacks", "short_konkan", func(r): r.vars.vapp = "vref*xyz", "xyz"],
		["unknown shared rule", "spot_juhu", func(r): r.abort[1] = {"rule": "no_such"}, "no shared abort rule"],
		["unknown shared set", "spot_juhu", func(r): r.abort[0] = {"set": "no_such"}, "no shared abort set"],
		["unknown shared grade", "spot_juhu", func(r): r.grades[1] = {"use": "no_such"}, "no shared grade"],
		["wind both ways", "spot_juhu", func(r): r.setup.wind_kt = 8.0, "use one"],
		["wind block incomplete", "spot_juhu", func(r): r.setup.wind = {"head_kt": 8.0}, "setup wind must be"],
		["da_ft and temp_c", "strip_aamby", func(r): r.setup.temp_c = 30.0, "da_ft and temp_c"],
		["gust below the wind", "spot_juhu", func(r): r.setup.gust_kt = 3.0, "below wind_kt"],
		["ok inside good", "spot_juhu", func(r): r.grades[0].ok = [-1, 1], "must contain the good band"],
		["no weight", "spot_juhu", func(r): r.grades[0].weight = 0, "weight must be above 0"],
		["duplicate step id", "strip_aamby", func(r): r.steps[1].id = "configure", "used twice"],
		["bad var name", "strip_aamby", func(r): r.vars["Bad Name"] = 1, "not a usable name"],
		["var shadows a fact", "strip_aamby", func(r): r.vars.wind_kt = 3, "already a built-in"],
		["unknown runway", "spot_juhu", func(r): r.setup.runway = "99", "not in the runway data"],
		["unknown aircraft", "spot_juhu", func(r): r.aircraft = ["nope"], "not installed"],
		["patch of nothing", "strip_aamby", func(r): r.per_aircraft = {"c172": {"grades": {"nothing": {"weight": 2}}}}, "no name 'nothing'"],
	]
	for c in cases:
		var errs := _errors_after(c[1], c[2])
		if errs.is_empty():
			return "%s: nothing was reported" % c[0]
		if not _has(errs, c[3]):
			return "%s: the message should contain '%s', got: %s" % [c[0], c[3], errs]
	var no_perf := _resolve(_raw("short_konkan"), "nope")  # an aircraft with no reference numbers
	return "" if _has(no_perf.errors, "vref") else "a challenge scaled to an aircraft without vref must say so: %s" % [no_perf.errors]
