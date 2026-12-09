extends RefCounted
## Which aircraft may fly a challenge (training/challenge_fit.gd): the fit of each aircraft to each challenge's runway and
## weather, the aircraft choices and default, starting a challenge in another aircraft without touching the Free-flight setup,
## the bests per aircraft and the command-line refusal. Fake challenges and synthetic runways make the logic independent of
## runways.json; one test prints the real table (needs the data, skipped without it).

const BESTS := "user://_test_challenge_fit_bests.json"
const FIVE := ["xwind_pune", "ils_mumbai_night", "spot_juhu", "short_konkan", "strip_aamby"]


## A one-runway airport list (the runways.json shape): 09/27, `length` m long, at `elev` m.
static func rw(airport: String, length: float, width: float, elev: float) -> Array:
	return [{"airport": airport, "length": length, "width": width, "surface": "asphalt", "ends": [
		{"ident": "09", "x": 0.0, "y": 0.0, "h": elev, "heading_true": 90.0},
		{"ident": "27", "x": length, "y": 0.0, "h": elev, "heading_true": 270.0}]}]


## A copy of the spot landing with its own id, candidates, airport (runway 09) and weather: the "challenge written for two aircraft".
static func fake(airport := "ZZZZ", aircraft: Array = ["c172", "a320"], temp := 30.0, qnh := 1012.0) -> Dictionary:
	var ch := ChallengeCatalog.find("spot_juhu").duplicate(true)
	ch.id = "fake_multi"
	ch.aircraft = aircraft
	ch.setup.airport = airport
	ch.setup.runway = "09"
	ch.setup.temp_c = temp
	ch.setup.qnh_hpa = qnh
	return ch


func _m(v: float) -> String:
	return "%d" % roundi(v)


func test_fit_table_for_the_five_challenges() -> String:
	var runways := SetupChecks.runways()
	if runways.is_empty():
		print("    runways.json not installed: table skipped")
		return ""
	print("    %-18s %-12s %6s %6s %5s %6s %6s %6s %-5s  %s" % ["challenge", "aircraft", "has m", "wide", "DA ft", "dry m", "needs", "wide", "fits", "reason"])
	for id in FIVE:
		var ch := ChallengeCatalog.find(id)
		for ac in ["c172", "a320"]:
			var c := ChallengeFit.check(ch, ac)
			print("    %-18s %-12s %6s %6s %5s %6s %6s %6s %-5s  %s" % [id, ac, _m(c.has.length_m), _m(c.has.width_m), _m(c.needs.da_ft),
				_m(c.needs.landing_m), _m(c.needs.required_m), _m(c.needs.width_m), c.fits, "; ".join(c.reasons)])
			if ac == "c172" and id == "ils_mumbai_night":  # the Mumbai ILS is the A320's alone: the Cessna fits the runway but is not a candidate
				if c.ok or not c.fits or c.written or c.reasons != ["Not yet written for this aircraft"]:
					return "ils_mumbai_night is A320-only: the Cessna fits the runway but is not written for it: %s" % [c]
			elif ac == "c172" and not c.ok:
				return "%s: the Cessna must fit its own challenge: %s" % [id, c.reasons]
			if ac == "a320" and id in ["spot_juhu", "short_konkan"] and c.fits:
				return "%s: the A320 cannot land on a %d m runway (needs %d m)" % [id, c.has.length_m, c.needs.required_m]
			if ac == "a320" and c.ok != (id in ["xwind_pune", "ils_mumbai_night", "strip_aamby"]):
				return "%s: the A320 is written for Pune, Mumbai and the light-weight Aamby strip only, got ok=%s %s" % [id, c.ok, c.reasons]
	return ""


func test_a320_is_refused_on_a_short_high_hot_strip_with_a_reason() -> String:
	var ch := fake("ZZZZ", ["c172", "a320"], 38.5, 1008.0)
	var c := ChallengeFit.check(ch, "a320", rw("ZZZZ", 1196.0, 30.0, 689.0))  # Aamby Valley: 1,196 m at 2,260 ft
	if c.ok or c.fits or c.reasons.size() != 1:
		return "an A320 on 1,196 m must be refused with one reason: %s" % [c]
	var r: String = c.reasons[0]
	if not (r.begins_with("Runway 1,196 m: the A320-family needs about ") and r.ends_with(" m here")):
		return "reason wording: %s" % r
	var c172 := ChallengeFit.check(ch, "c172", rw("ZZZZ", 1196.0, 30.0, 689.0))
	if not c172.ok or not c172.reasons.is_empty():
		return "the Cessna fits there: %s" % [c172]
	if float(c.needs.required_m) < 2000.0 or float(c.needs.required_m) > 3500.0:
		return "the A320 needs about 2,000 to 3,500 m there, computed %d" % c.needs.required_m
	return ""


func test_a_narrow_runway_refuses_the_a320() -> String:
	var ch := fake()
	var c := ChallengeFit.check(ch, "a320", rw("ZZZZ", 4000.0, 18.0, 10.0))
	if c.fits or not str(c.reasons[0]).begins_with("Runway 18 m wide: the A320-family needs 30 m"):
		return "an 18 m wide runway is too narrow for the A320: %s" % [c.reasons]
	if not ChallengeFit.check(ch, "c172", rw("ZZZZ", 4000.0, 18.0, 10.0)).ok:
		return "18 m is wide enough for the Cessna"
	return ""


func test_density_altitude_raises_the_needed_distance() -> String:
	var low := ChallengeFit.check(fake("ZZZZ", ["c172"], 15.0, 1013.25), "c172", rw("ZZZZ", 2000.0, 30.0, 0.0))
	var hot := ChallengeFit.check(fake("ZZZZ", ["c172"], 38.0, 1013.25), "c172", rw("ZZZZ", 2000.0, 30.0, 0.0))
	var high := ChallengeFit.check(fake("ZZZZ", ["c172"], 15.0, 1013.25), "c172", rw("ZZZZ", 2000.0, 30.0, 1500.0))
	var low_req := float(low.needs.required_m)
	if absf(float(low.needs.sigma) - 1.0) > 0.002 or absf(float(low.needs.da_ft)) > 60.0:
		return "ISA sea level is density ratio 1 and density altitude 0: %s" % [low.needs]
	if float(hot.needs.required_m) <= low_req * 1.05 or float(hot.needs.da_ft) < 1500.0:
		return "a 38 C sea level is a density altitude of about 2,000+ ft and 5+ %% more runway: %s" % [hot.needs]
	if float(high.needs.required_m) <= low_req * 1.10:
		return "a 1,500 m field needs more than 10 %% more: %s" % [high.needs]
	var s := float(hot.needs.sigma)
	if absf(float(hot.needs.required_m) - low_req * float(low.needs.sigma) / s) > 0.5:
		return "the needed distance scales with 1 / sigma"
	var perf := AircraftDef.load_def("c172").section("performance")
	if absf(low_req - float(perf.landing_distance_m) * float(perf.safety_factor) / float(low.needs.sigma)) > 0.5:
		return "needed = landing_distance_m * safety_factor / sigma"
	return ""


func test_the_challenge_temperature_is_the_sea_level_one() -> String:
	# 30 C at sea level and 1,000 m up: the air at the threshold is 6.5 K cooler (the flight model's own atmosphere)
	var sigma := ChallengeFit.density_ratio(1000.0, 30.0, 1012.0)
	var naive := (1012.0 * 100.0 * pow((288.15 - 6.5) / 288.15, 5.2559)) / (287.053 * (273.15 + 30.0)) / 1.225  # 30 C at the threshold
	if sigma <= naive + 0.015:
		return "the air at 1,000 m is cooler than the sea-level temperature: sigma %.3f vs %.3f" % [sigma, naive]
	var a := AtmosphereISA.new()
	a.delta_t = 15.0
	a.qnh_pa = 101200.0
	a.update(1000.0)
	if absf(sigma - a.density / 1.225) > 1e-6:
		return "the density is AtmosphereISA's (delta_t = temp_c - 15)"
	return ""


func test_unknown_aircraft_and_missing_performance() -> String:
	var ch := fake()
	var c := ChallengeFit.check(ch, "zeppelin", rw("ZZZZ", 4000.0, 30.0, 0.0))
	if c.ok or c.fits or not str(c.reasons[0]).contains("Unknown aircraft"):
		return "an unknown aircraft is refused: %s" % [c]
	if ChallengeFit.refusal(ch, "zeppelin") == "" or ChallengeFit.refusal(ch, "c172", rw("ZZZZ", 4000.0, 30.0, 0.0)) != "":
		return "refusal(): the reason, or empty when it may fly"
	for id in AircraftDef.list_ids():
		if AircraftDef.load_def(id).section("performance").is_empty():
			return "%s has no performance block" % id
		for k in ["weight_kg", "vso_kias", "vref_kias", "landing_distance_m", "min_runway_width_m", "safety_factor", "source"]:
			if not AircraftDef.load_def(id).section("performance").has(k):
				return "%s performance lacks %s" % [id, k]
	return ""


func test_a_fitting_aircraft_that_is_not_a_candidate_is_not_yet_written() -> String:
	var ch := fake("ZZZZ", ["c172"])
	var long_rw := rw("ZZZZ", 4000.0, 45.0, 10.0)
	var c := ChallengeFit.check(ch, "a320", long_rw)
	if c.ok or not c.fits or c.written or c.reasons != ["Not yet written for this aircraft"]:
		return "an A320 that fits a Cessna-only challenge: not yet written: %s" % [c]
	if ChallengeFit.eligible(ch, long_rw) != ["c172"]:
		return "eligible = candidates that fit: %s" % [ChallengeFit.eligible(ch, long_rw)]
	var short := ChallengeFit.check(ch, "a320", rw("ZZZZ", 900.0, 45.0, 10.0))
	if short.ok or not str(short.reasons[0]).begins_with("Runway 900 m"):
		return "a short runway is the reason, not 'not yet written': %s" % [short.reasons]
	var opts: Array = ChallengeFit.choices(ch, "a320", long_rw).options
	if opts.map(func(o): return o.id).slice(0, 2) != ["c172", "a320"] or opts[1].ok or opts[1].reason != "Not yet written for this aircraft":
		return "the picker lists the A320 greyed with that reason: %s" % [opts]
	if ChallengeFit.choices(ch, "a320", long_rw).default != "c172":
		return "the only eligible aircraft is the default even if the Free-flight one is another"
	return ""


func test_choices_default_to_the_free_flight_aircraft_when_it_is_eligible() -> String:
	var ch := fake()
	var long_rw := rw("ZZZZ", 4000.0, 45.0, 10.0)
	var short_rw := rw("ZZZZ", 1200.0, 45.0, 10.0)
	var a: Dictionary = ChallengeFit.choices(ch, "a320", long_rw)
	var b: Dictionary = ChallengeFit.choices(ch, "c172", long_rw)
	var c: Dictionary = ChallengeFit.choices(ch, "a320", short_rw)
	if a.default != "a320" or b.default != "c172":
		return "both eligible: the Free-flight aircraft wins (%s, %s)" % [a.default, b.default]
	if c.default != "c172" or c.options[1].ok or not str(c.options[1].reason).contains("needs about"):
		return "the A320 does not fit 1,200 m: default the Cessna, A320 greyed with a length reason: %s" % [c]
	if not ChallengeFit.eligible(ch, long_rw) == ["c172", "a320"] or ChallengeFit.eligible(ch, short_rw) != ["c172"]:
		return "eligible lists"
	var d: Dictionary = ChallengeFit.choices(ch, "zeppelin", long_rw)
	return "" if d.default == "c172" else "an unknown Free-flight aircraft: the first eligible one"


func test_starting_in_another_aircraft_leaves_the_free_flight_setup_alone() -> String:
	var keep_setup: Dictionary = Session.setup.duplicate(true)
	var keep_backup: Dictionary = Session._lesson_backup.duplicate(true)
	Session._lesson_backup = {}
	Session.setup.aircraft = "c172"
	var free: Dictionary = Session.setup.duplicate(true)
	var runways := SetupChecks._runways
	SetupChecks._runways = rw("ZZZZ", 4000.0, 45.0, 10.0)
	var ch := fake()
	var err := ""
	ChallengeCatalog.begin(ch, "a320")
	var def := AircraftDef.load_def("a320")
	if Session.setup.aircraft != "a320" or Session.training != "fake_multi" or Session.mode != "challenge" or Session.assist != "off":
		err = "the chosen aircraft flies the challenge (%s, %s, %s)" % [Session.setup.aircraft, Session.training, Session.mode]
	elif absf(float(Session.setup.air_kt) - float(AirStart.of(def).kias)) > 0.01:
		err = "the Cessna's 75 kt air start must not reach the A320: its own %s, got %s" % [AirStart.of(def).kias, Session.setup.air_kt]
	elif ch.setup.has("aircraft") or not ch.setup.has("air_kt"):
		err = "the shared challenge must not be written to"
	elif Session._lesson_backup.get("aircraft") != "c172":
		err = "the Free-flight setup is kept for the way back"
	Session.end_lesson()
	if err == "" and (Session.setup != free or Session.training != ""):
		err = "going back to the menu gives the Free-flight setup back unchanged"
	ChallengeCatalog.begin(ch, "c172")  # the challenge's own aircraft keeps its numbers
	if err == "" and (Session.setup.aircraft != "c172" or float(Session.setup.air_kt) != 75.0):
		err = "the first candidate keeps the challenge's own air start: %s %s" % [Session.setup.aircraft, Session.setup.air_kt]
	Session.end_lesson()
	Session.setup.aircraft = "a320"  # free flight in the A320: no choice made, an eligible challenge uses it
	var free_a320: Dictionary = Session.setup.duplicate(true)
	ChallengeCatalog.begin(ch)
	if err == "" and Session.setup.aircraft != "a320":
		err = "no aircraft given: the Free-flight aircraft when it is eligible, got %s" % Session.setup.aircraft
	Session.end_lesson()
	if err == "" and Session.setup != free_a320:
		err = "the Free-flight A320 setup is unchanged"
	SetupChecks._runways = runways
	Session.setup = keep_setup
	Session._lesson_backup = keep_backup
	return err


func test_bests_are_kept_per_aircraft() -> String:
	var keep_path := ChallengeScore.save_path
	var keep_i := Session.interactive_override
	ChallengeScore.save_path = BESTS
	var abs_path := ProjectSettings.globalize_path(BESTS)
	DirAccess.remove_absolute(abs_path)
	Session.interactive_override = 1
	var err := ""
	var f := FileAccess.open(BESTS, FileAccess.WRITE)  # a file saved before there was a choice: the id is the Cessna's key
	f.store_string('{"spot_juhu": {"best": 640, "stars": 2, "date": "2026-11-01", "attempts": 3}}')
	f.close()
	if ChallengeScore.best_of("spot_juhu") != 640 or ChallengeScore.best_of("spot_juhu", "c172") != 640:
		err = "saved Cessna bests stay valid"
	var r := ChallengeScore.save_best("spot_juhu", 900, 3, "a320")
	if err == "" and (not r.new_best or int(r.attempts) != 1 or int(r.best) != 900):
		err = "the A320's first run is its own first best: %s" % r
	if err == "" and (ChallengeScore.best_of("spot_juhu") != 640 or ChallengeScore.best_of("spot_juhu", "a320") != 900):
		err = "an A320 run must not overwrite or compare with the Cessna's best"
	r = ChallengeScore.save_best("spot_juhu", 700, 2)  # the Cessna, 700 beats 640
	if err == "" and (not r.new_best or int(r.attempts) != 4 or ChallengeScore.best_of("spot_juhu", "a320") != 900):
		err = "the Cessna's own best goes on from 640: %s" % r
	var bests := ChallengeScore.load_bests()
	if err == "" and (not bests.has("spot_juhu@a320") or ChallengeScore.best_key("spot_juhu", "c172") != "spot_juhu" or ChallengeScore.best_key("spot_juhu", "") != "spot_juhu"):
		err = "keys: id for the Cessna, id@aircraft for another: %s" % [bests.keys()]
	if err == "" and int(ChallengeScore.entry_any(bests, "spot_juhu").best) != 900:
		err = "the home card shows the best over every aircraft"
	if err == "" and HomeShortcuts.challenge_info([{"id": "x", "title": "X"}], {"x@a320": {"best": 710}}).get("title", "") != "X · best 710":
		err = "a challenge flown only in another aircraft counts as flown"
	DirAccess.remove_absolute(abs_path)
	ChallengeScore.save_path = keep_path
	Session.interactive_override = keep_i
	return err


func test_command_line_checks_the_fit() -> String:
	var keep_setup: Dictionary = Session.setup.duplicate(true)
	var keep_backup: Dictionary = Session._lesson_backup.duplicate(true)
	Session._lesson_backup = {}
	var runways := SetupChecks._runways
	var list := ChallengeCatalog.load_all()
	var ch := fake("ZZZZ", ["c172", "a320"])
	list.append(ch)
	SetupChecks._runways = rw("ZZZZ", 1196.0, 45.0, 689.0)
	var err := ""
	if TrainingCli.apply({"challenge": "fake_multi", "aircraft": "a320"}) or Session.training != "":
		err = "--aircraft=a320 on a 1,196 m runway starts nothing"
	elif not ChallengeFit.refusal(ch, "a320").contains("needs about"):
		err = "the refusal says why: %s" % ChallengeFit.refusal(ch, "a320")
	elif TrainingCli.apply({"challenge": "fake_multi", "aircraft": "zeppelin"}) or Session.training != "":
		err = "an unknown aircraft starts nothing"
	elif TrainingCli.apply({"challenge": "spot_juhu", "aircraft": "a320"}) or Session.training != "":
		err = "an A320 on a Cessna-only challenge starts nothing"
	if err == "":
		SetupChecks._runways = rw("ZZZZ", 4000.0, 45.0, 10.0)
		if not TrainingCli.apply({"challenge": "fake_multi", "aircraft": "a320"}) or Session.training != "fake_multi" or Session.setup.aircraft != "a320":
			err = "--aircraft=a320 on 4,000 m starts the challenge in the A320"
		Session.end_lesson()
		if err == "" and (not TrainingCli.apply({"challenge": "fake_multi"}) or Session.training != "fake_multi"):
			err = "no --aircraft: starts as before"
		Session.end_lesson()
	list.erase(ch)
	SetupChecks._runways = runways
	Session.setup = keep_setup
	Session._lesson_backup = keep_backup
	return err
