extends RefCounted
## Challenges (training/challenges.json, challenge_catalog.gd, challenge_score.gd, training_snapshot.gd, core/setup_radios.gd,
## training_cli.gd, home screen third mode).

const BESTS := "user://_test_challenges_bests.json"


func test_challenges_are_well_formed() -> String:
	var list := ChallengeCatalog.load_all()
	var ids := list.map(func(c): return c.id)
	for want in ["xwind_pune", "ils_mumbai_night", "spot_juhu", "short_konkan", "strip_aamby"]:
		if not want in ids:
			return "missing challenge " + want
	for c in list:
		for k in ["id", "title", "summary", "goal", "setup", "steps", "grades", "aircraft"]:
			if not c.has(k):
				return "challenge %s lacks %s" % [c.get("id", "?"), k]
		if c.aircraft.is_empty() or c.aircraft.any(func(a): return not str(a) in AircraftDef.list_ids()):
			return "%s: every candidate aircraft must be installed: %s" % [c.id, c.aircraft]
		if not ChallengeFit.check(c, str(c.aircraft[0])).ok:
			return "%s: the first candidate must fit its own challenge: %s" % [c.id, ChallengeFit.check(c, str(c.aircraft[0])).reasons]
		# conditions, tracks, grades that read nothing, abort ranges, marks, bands: the load-time validator
		# (training/challenge_validate.gd; each class of bad input is rejected in tests/test_challenge_resolve.gd)
		var errs := ChallengeValidate.entry_errors(c)
		if not errs.is_empty():
			return str(errs[0])
	if not ChallengeCatalog.errors().is_empty():
		return "challenges.json does not validate: %s" % ChallengeCatalog.errors()[0]
	return ""


func test_challenge_runways_exist() -> String:
	var data = Paths.load_json("runways.json")
	if not data is Dictionary:
		return "runways.json not found"
	for c in ChallengeCatalog.load_all():
		var snap := TrainingSnapshot.new()
		snap.find_runway(data.runways, str(c.setup.airport), str(c.setup.runway))
		if snap.rw.is_empty():
			return "%s: no runway %s at %s" % [c.id, c.setup.runway, c.setup.airport]
		for k in ["mark_m", "stop_m"]:
			if float(c.get(k, 0.0)) >= float(snap.rw.length):
				return "%s: %s is past the end of the runway" % [c.id, k]
	return ""


func test_setup_radios_tunes_the_challenge_ils() -> String:
	var keep := Props.dump("controls/nav1")
	var db := NavDatabase.new()
	var ch := ChallengeCatalog.find("ils_mumbai_night")
	var err := ""
	Props.set_v("controls/nav1/freq_mhz", 116.6)
	SetupRadios.apply(ch.setup, db, "VABB", false)
	var s := IlsPick.for_runway(db.ils, ["VABB"], "27")
	if s.is_empty():
		err = "the nav database has no VABB 27 ILS"
	elif absf(Props.get_f("controls/nav1/freq_mhz") - float(s.mhz)) > 0.001:
		err = "NAV1 should be on the VABB 27 ILS %.2f, is %.2f" % [float(s.mhz), Props.get_f("controls/nav1/freq_mhz")]
	elif absf(Props.get_f("controls/nav1/obs_deg") - roundf(float(s.course_true))) > 0.5:
		err = "the OBS should be set to the localizer course"
	Props.set_v("controls/nav1/freq_mhz", 116.6)
	SetupRadios.apply({}, db, "VABB", false)  # no radios key: NAV1 is left alone
	if err == "" and absf(Props.get_f("controls/nav1/freq_mhz") - 116.6) > 0.001:
		err = "a setup without radios must not touch NAV1"
	for k in Props.dump("controls/nav1"):
		Props.erase(k)
	Props.restore(keep)
	return err


func test_begin_lesson_drops_a_previous_challenges_radios() -> String:
	var keep_setup: Dictionary = Session.setup.duplicate(true)
	var keep_backup: Dictionary = Session._lesson_backup.duplicate(true)
	Session._lesson_backup = {}
	ChallengeCatalog.begin(ChallengeCatalog.find("ils_mumbai_night"))
	var err := ""
	if Session.mode != "challenge" or Session.training != "ils_mumbai_night" or Session.assist != "off":
		err = "a challenge starts in challenge mode with no help (%s, %s, %s)" % [Session.mode, Session.training, Session.assist]
	elif not Session.setup.has("radios"):
		err = "the challenge's radios should be in the setup"
	TrainingLogic.begin(TrainingLogic.find("landing"), "full")
	if err == "" and (Session.setup.has("radios") or Session.mode != "lesson"):
		err = "a lesson after a challenge must not keep its radios or mode"
	Session.end_lesson()
	if err == "" and (Session.mode != "lesson" or Session.training != ""):
		err = "end_lesson should leave lesson mode and no training"
	Session.setup = keep_setup
	Session._lesson_backup = keep_backup
	return err


func test_challenge_command_line() -> String:
	var keep_setup: Dictionary = Session.setup.duplicate(true)
	var keep_backup: Dictionary = Session._lesson_backup.duplicate(true)
	Session._lesson_backup = {}
	var err := ""
	if not TrainingCli.apply({"challenge": "spot_juhu"}) or Session.training != "spot_juhu" or Session.mode != "challenge":
		err = "--challenge=spot_juhu should start the spot landing"
	elif TrainingCli.apply({"challenge": "nope"}):
		err = "an unknown challenge starts nothing"
	elif TrainingCli.apply({"airport": "VAJJ"}):
		err = "no --lesson / --challenge: nothing to start"
	Session.end_lesson()
	Session.setup = keep_setup
	Session._lesson_backup = keep_backup
	return err


## The Mumbai ILS is flown in the A320 only: no --aircraft picks the A320 (also when Free flight is the Cessna), --aircraft=c172 is
## refused ("Not yet written for this aircraft", the reason any aircraft that fits the runway but is not a candidate gets).
func test_the_mumbai_ils_command_line_picks_the_a320_and_refuses_the_cessna() -> String:
	var keep_setup: Dictionary = Session.setup.duplicate(true)
	var keep_backup: Dictionary = Session._lesson_backup.duplicate(true)
	Session._lesson_backup = {}
	Session.setup.aircraft = "c172"
	var err := ""
	var ch := ChallengeCatalog.find("ils_mumbai_night")
	var why := ChallengeFit.refusal(ch, "c172")
	if ChallengeFit.candidates(ch) != ["a320"] or why != "Not yet written for this aircraft":
		err = "the Cessna fits the runway but is refused for the Mumbai ILS: not written for it: '%s'" % why
	elif TrainingCli.apply({"challenge": "ils_mumbai_night", "aircraft": "c172"}) or Session.training != "" or Session.setup.aircraft != "c172":
		err = "--aircraft=c172 starts nothing and leaves the setup alone (%s, %s)" % [Session.training, Session.setup.aircraft]
	elif not TrainingCli.apply({"challenge": "ils_mumbai_night"}) or Session.training != "ils_mumbai_night" or Session.setup.aircraft != "a320":
		err = "no --aircraft: the challenge starts in the A320 (%s, %s)" % [Session.training, Session.setup.aircraft]
	Session.end_lesson()
	if err == "" and (not TrainingCli.apply({"challenge": "ils_mumbai_night", "aircraft": "a320"}) or Session.setup.aircraft != "a320"):
		err = "--aircraft=a320 starts it"
	Session.end_lesson()
	Session.setup = keep_setup
	Session._lesson_backup = keep_backup
	return err


func test_score_item_bands() -> String:
	var cases := [
		[0.0, [-3, 3], [-8, 8], 1.0], [3.0, [-3, 3], [-8, 8], 1.0], [8.0, [-3, 3], [-8, 8], 0.4], [-8.0, [-3, 3], [-8, 8], 0.4],
		[5.5, [-3, 3], [-8, 8], 0.7], [8.1, [-3, 3], [-8, 8], 0.0], [NAN, [-3, 3], [-8, 8], 0.0],
		[-12.0, [-3, 6], [-12, 30], 0.4], [30.0, [-3, 6], [-12, 30], 0.4], [18.0, [-3, 6], [-12, 30], 0.7],  # lopsided spot bands
		[-0.1, [0, 330], [0, 450], 0.0], [450.0, [0, 330], [0, 450], 0.4]]  # no "ok" room below good: just under it is 0
	for c in cases:
		var got := ChallengeScore.item(c[0], c[1], c[2])
		if absf(got - float(c[3])) > 0.001:
			return "item(%s, %s, %s) = %.3f, wanted %.3f" % [c[0], c[1], c[2], got, c[3]]
	return ""


func test_score_total_weights_and_stars() -> String:
	var lesson := {"grades": [
		{"label": "a", "source": "rec", "name": "a", "good": [0, 1], "ok": [0, 2], "weight": 3},
		{"label": "b", "source": "rec", "name": "b", "good": [0, 1], "ok": [0, 2]}]}
	var run := TrainingLogic.new_run(lesson)
	run.rec = {"a": 0.5, "b": 2.0}  # a = 1.0 (weight 3), b = 0.4 (weight 1)
	var s := ChallengeScore.score(run)
	if int(s.total) != 850 or int(s.stars) != 3:
		return "weights: wanted 850 and 3 stars, got %d and %d" % [s.total, s.stars]
	run.rec = {"a": 2.0}  # b never happened: 0
	s = ChallengeScore.score(run)
	if int(s.total) != 300 or int(s.stars) != 1:
		return "a missing value scores 0: wanted 300 and 1 star, got %d and %d" % [s.total, s.stars]
	if ChallengeScore.stars_for(800) != 3 or ChallengeScore.stars_for(799) != 2 or ChallengeScore.stars_for(550) != 2 or ChallengeScore.stars_for(549) != 1:
		return "star thresholds"
	return ""


func test_best_only_goes_up_and_is_not_written_by_probes() -> String:
	var keep_path := ChallengeScore.save_path
	var keep_i := Session.interactive_override
	ChallengeScore.save_path = BESTS
	DirAccess.remove_absolute(ProjectSettings.globalize_path(BESTS))
	var err := ""
	Session.interactive_override = 0
	var r := ChallengeScore.save_best("spot_juhu", 700, 2)
	if not r.new_best or FileAccess.file_exists(BESTS):
		err = "a probe run reports the result but writes no file"
	Session.interactive_override = 1
	ChallengeScore.save_best("spot_juhu", 700, 2)
	r = ChallengeScore.save_best("spot_juhu", 600, 2)
	if err == "" and (r.new_best or int(r.best) != 700 or int(r.attempts) != 2):
		err = "a lower score keeps the best: %s" % r
	r = ChallengeScore.save_best("spot_juhu", 910, 3)
	if err == "" and (not r.new_best or ChallengeScore.best_of("spot_juhu") != 910 or int(ChallengeScore.load_bests().spot_juhu.stars) != 3):
		err = "a higher score is the new best: %s" % r
	DirAccess.remove_absolute(ProjectSettings.globalize_path(BESTS))
	ChallengeScore.save_path = keep_path
	Session.interactive_override = keep_i
	return err


func test_snapshot_runway_metrics() -> String:
	var s := TrainingSnapshot.new()
	s.set_runway(Vector2.ZERO, 90.0, 0.0, 1000.0)  # runway pointing east: right of it is south
	s.mark_m = 150.0
	var m := s.runway_metrics(Vector3(100, -5, 0), 95.0, 100.0, 10.0)
	if absf(m.along - 100.0) > 0.01 or absf(m.cross - 5.0) > 0.01 or absf(m.rem - 900.0) > 0.01 or absf(m.mark + 50.0) > 0.01:
		return "along / cross / rem / mark: %s" % m
	if absf(m.crab - 5.0) > 0.01:
		return "crab should be +5 (nose right), got %.2f" % m.crab
	if absf(m.drift - 10.0 * sin(deg_to_rad(10.0))) > 0.01:
		return "drift to the right should be positive, got %.2f" % m.drift
	s.set_runway(Vector2.ZERO, 2.0, 0.0, 1000.0)
	m = s.runway_metrics(Vector3(0, 100, 0), 358.0, 358.0, 10.0)
	if absf(m.crab + 4.0) > 0.01 or m.drift >= 0.0:
		return "crab wraps across north: wanted -4 and a drift to the left, got %.2f / %.2f" % [m.crab, m.drift]
	return ""


func test_snapshot_reads_the_ils_needles() -> String:
	var keep := Props.dump("avionics/nav1")
	for k in keep:
		Props.erase(k)
	var err := ""
	Props.set_v("avionics/nav1/valid", true)
	Props.set_v("avionics/nav1/kind", "ILS")
	Props.set_v("avionics/nav1/cdi_raw", 1.5)
	Props.set_v("avionics/nav1/gs_valid", true)
	Props.set_v("avionics/nav1/gs_raw", -0.5)
	var r := TrainingSnapshot.radio_metrics()
	if absf(r.loc - 3.0) > 0.001 or absf(r.gs_dots + 1.0) > 0.001 or r.ils_ok != 1.0:  # full scale = 2 dots, as on the PFD
		err = "ILS needles in dots (1.5 and -0.5 of full scale are 3 and -1 dots): %s" % r
	Props.set_v("avionics/nav1/kind", "VOR")
	r = TrainingSnapshot.radio_metrics()
	if err == "" and (r.loc != 0.0 or r.gs_dots != 0.0 or r.ils_ok != 0.0):
		err = "a VOR is no ILS: %s" % r
	for k in Props.dump("avionics/nav1"):
		Props.erase(k)
	Props.restore(keep)
	return err


func test_absavg_tracks_the_size_of_a_deviation() -> String:
	var run := TrainingLogic.new_run({"steps": [{"title": "t", "text": "", "done": [["agl", "<", -1]],
		"track": [{"name": "d", "metric": "loc", "reduce": "absavg"}]}], "grades": []})
	TrainingLogic.step(run, {"agl": 100.0, "loc": 1.0}, 0.1)
	TrainingLogic.step(run, {"agl": 100.0, "loc": -1.0}, 0.1)
	var v := TrainingLogic.result(run, "trk", "d")
	return "" if absf(v - 1.0) < 0.001 else "left and right deviations must not cancel: %.3f" % v


func test_challenge_run_scores_and_short_landing_aborts() -> String:
	var ch := ChallengeCatalog.find("spot_juhu")
	var run := TrainingLogic.new_run(ch)
	var base := {"ias": 65.0, "gs": 60.0, "agl": 300.0, "vs": -400.0, "wow": 0.0, "along": -1500.0, "dist": 1500.0, "rem": 2600.0, "cross": 0.0, "mark": -1650.0}
	var seq := [
		[{}, 2.0], [{"along": -10.0, "dist": 10.0, "agl": 60.0, "mark": -160.0}, 0.2],  # final done
		[{"wow": 1.0, "agl": 0.0, "vs": -150.0, "along": 152.0, "dist": 0.0, "mark": 2.0, "cross": 1.0}, 0.2],  # on the bar
		[{"wow": 1.0, "agl": 0.0, "gs": 1.0, "along": 400.0, "dist": 0.0, "mark": 250.0}, 1.2]]  # stopped for a second
	var finished := false
	for s in seq:
		var snap := base.duplicate()
		snap.merge(s[0], true)
		finished = TrainingLogic.step(run, snap, s[1]).finished or finished
	if not finished:
		return "the spot landing should finish (step %d)" % run.step
	var sc := ChallengeScore.score(run)
	if int(sc.total) < 950:
		return "a landing on the bar and the centreline should score near 1000, got %d" % sc.total
	run = TrainingLogic.new_run(ch)
	var ab := {}
	for s in [[{}, 2.0], [{"along": -10.0, "dist": 10.0, "agl": 60.0}, 0.2], [{"wow": 1.0, "agl": 0.0, "along": -30.0, "dist": 30.0}, 0.2],
			[{"wow": 1.0, "agl": 0.0, "along": -25.0, "dist": 25.0}, 0.5]]:
		var snap := base.duplicate()
		snap.merge(s[0], true)
		var ev := TrainingLogic.step(run, snap, s[1])
		if not ev.aborted.is_empty():
			ab = ev.aborted
	return "" if str(ab.get("reason", "")).contains("short") else "touching down before the threshold should end it: %s" % ab


## The in-flight scripts are not built by the other tests (they need the flight scene): a parse error there would pass the suite.
func test_challenge_flight_scripts_compile() -> String:
	for p in ["res://training/training_session.gd", "res://training/challenge_hud.gd", "res://training/challenge_report.gd", "res://training/challenge_marks.gd",
			"res://training/training_snapshot.gd", "res://core/setup_radios.gd", "res://ui/menu/challenges_page.gd"]:
		var s: GDScript = load(p)
		if s == null or not s.can_instantiate():
			return "%s does not compile" % p
	return ""


func test_home_shows_challenges_as_third_mode() -> String:
	var info := HomeShortcuts.challenge_info([{"id": "a", "title": "A"}, {"id": "b", "title": "B"}], {"b": {"best": 640}})
	if info.get("title", "") != "B · best 640" or info.get("detail", "") != "1 of 2 challenges flown":
		return "challenge card texts: %s" % info
	if not HomeShortcuts.challenge_info([{"id": "a", "title": "A"}], {}).is_empty():
		return "nothing flown: no card box"
	var modes: Array = preload("res://ui/menu/home_screen.gd").MODES
	if modes.size() != 3 or modes[2][0] != "challenges":
		return "Challenges must be the home screen's third mode"
	return ""
