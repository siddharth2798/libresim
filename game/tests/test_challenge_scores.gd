extends Node
## What a challenge writes into the pilot's challenges.json (training/challenge_score.gd save_best, challenge_history.gd) and when
## (training_session.gd): the best, the attempt history, the best before this run, nothing from a probe, nothing from a crashed
## or not-completed flight. Scratch files under user://_test_leaderboard/; the player's pilots and scores are never touched.

const F := preload("res://tests/leaderboard_fixture.gd")
const FILE := F.ROOT + "scores.json"
const J := "spot_juhu"

var _keep := {}
var _flight: Node


func _begin(interactive: int) -> void:
	_keep = {"path": ChallengeScore.save_path, "i": Session.interactive_override, "setup": Session.setup}
	Session.setup = Session.DEFAULT.duplicate(true)
	ChallengeScore.save_path = FILE
	Session.interactive_override = interactive
	DirAccess.make_dir_recursive_absolute(F.ROOT)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(FILE))


func teardown() -> void:
	if _flight != null and is_instance_valid(_flight):
		_flight.free()
	_flight = null
	if not _keep.is_empty():
		ChallengeScore.save_path = _keep.path
		Session.interactive_override = _keep.i
		Session.setup = _keep.setup
		_keep = {}
	Pilots.reset_store()
	F.cleanup()


func _file() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(FILE)) if FileAccess.file_exists(FILE) else {}


# ---- save_best -------------------------------------------------------------------------------------

func test_each_scored_attempt_joins_the_history_and_the_best_before_it_is_reported() -> String:
	_begin(1)
	var a := ChallengeScore.save_best(J, 700, 2)
	var b := ChallengeScore.save_best(J, 640, 2)
	var c := ChallengeScore.save_best(J, 912, 3)
	var e: Dictionary = _file().get(J, {})
	var h: Array = e.get("history", [])
	if h.map(func(x): return int(x.s)) != [700, 640, 912] or h.map(func(x): return int(x.n)) != [1, 2, 3]:
		return "the history lists every attempt with its number: %s" % [h]
	if not str(h[0].d).contains(":") or str(h[0].d).length() < 16:
		return "an attempt has the date and the time: '%s'" % h[0].d
	if int(a.prev_best) != 0 or int(b.prev_best) != 700 or int(c.prev_best) != 700 or not c.new_best or b.new_best:
		return "prev_best is the best before the run: %s %s %s" % [a.prev_best, b.prev_best, c.prev_best]
	if int(e.best) != 912 or int(e.attempts) != 3 or int(e.stars) != 3:
		return "best, attempts and stars are as before: %s" % [e]
	return "" if (c.bests as Dictionary)[J].history.size() == 3 else "the result carries the whole table, this run in it"


func test_a_probe_run_reports_its_result_but_writes_nothing() -> String:
	_begin(0)
	var r := ChallengeScore.save_best(J, 800, 3)
	var ok: bool = not FileAccess.file_exists(FILE) and int((r.bests as Dictionary)[J].best) == 800 and (r.bests as Dictionary)[J].history.size() == 1
	return "" if ok else "a non-interactive run writes no file but still reports itself (%s)" % [r]


func test_an_entry_saved_before_the_history_gets_one_and_keeps_its_best() -> String:
	_begin(1)
	FileAccess.open(FILE, FileAccess.WRITE).store_string(JSON.stringify({J: {"best": 777, "stars": 3, "date": "2026-11-30", "attempts": 4}}))
	var r := ChallengeScore.save_best(J, 500, 1)
	var e: Dictionary = _file()[J]
	if int(e.best) != 777 or str(e.date) != "2026-11-30" or int(e.attempts) != 5 or r.new_best or int(r.prev_best) != 777:
		return "the old best, its date and the count go on: %s" % [e]
	return "" if e.history.size() == 1 and int(e.history[0].s) == 500 else "the history starts with this run: %s" % [e.history]


func test_a_damaged_entry_does_not_stop_the_next_score_from_being_saved() -> String:
	_begin(1)
	FileAccess.open(FILE, FileAccess.WRITE).store_string(JSON.stringify({J: "oops", "xwind_pune": {"best": 600, "stars": 2, "date": "d", "attempts": 1}}))
	var r := ChallengeScore.save_best(J, 650, 2)
	var f := _file()
	return "" if r.new_best and int(f[J].best) == 650 and int(f.xwind_pune.best) == 600 else "the damaged entry is replaced and the others kept: %s" % [f]


# ---- what the flight records -----------------------------------------------------------------------

## A TrainingSession in a challenge with its HUD, in a scratch pilot list, ready for _finish() / _abort().
func _session() -> TrainingSession:
	_begin(1)
	Pilots.use_store(F.store("session", [["Asha", "blue"]]))
	var ch := ChallengeCatalog.find(J)
	_flight = Node.new()
	var ui := Control.new()
	ui.name = "UI"
	_flight.add_child(ui)
	var ts := TrainingSession.new()
	_flight.add_child(ts)
	ts.challenge = true
	ts._lesson = ch
	ts._hud = ChallengeHud.new()
	ui.add_child(ts._hud)
	ts._hud.setup(ch, "off")
	ts.run = TrainingLogic.new_run(ch)
	add_child(_flight)
	return ts


## The spot landing flown to the end on the bar and the centreline (the run that scores near 1000).
func _fly_well(ts: TrainingSession) -> void:
	var base := {"ias": 65.0, "gs": 60.0, "agl": 300.0, "vs": -400.0, "wow": 0.0, "along": -1500.0, "dist": 1500.0, "rem": 2600.0, "cross": 0.0, "mark": -1650.0}
	for s in [[{}, 2.0], [{"along": -10.0, "dist": 10.0, "agl": 60.0, "mark": -160.0}, 0.2],
			[{"wow": 1.0, "agl": 0.0, "vs": -150.0, "along": 152.0, "dist": 0.0, "mark": 2.0, "cross": 1.0}, 0.2],
			[{"wow": 1.0, "agl": 0.0, "gs": 8.0, "along": 400.0, "dist": 0.0, "mark": 250.0}, 0.2]]:
		var snap := base.duplicate()
		snap.merge(s[0], true)
		TrainingLogic.step(ts.run, snap, s[1])


func test_a_crashed_or_not_completed_flight_is_never_recorded() -> String:
	var ts := _session()
	ts._abort(TrainingLogic.abort(ts.run, "You crashed during step {n}, {step}.", ""), true)
	if FileAccess.file_exists(FILE) or ts.result_kind != "incomplete" or not ts._hud._result is Control:
		return "a crash is shown, and not recorded"
	ts.run = TrainingLogic.new_run(ts._lesson)
	ts._abort(TrainingLogic.abort(ts.run, "Touched down short of the threshold during step {n}.", ""), false)
	if FileAccess.file_exists(FILE) or not ts.score.is_empty():
		return "not completed: no score, nothing written"
	return ""


## The report of the Aamby Valley A320 run: a rule broke on the way (the 500 ft sink gate), the pilot landed and stopped. It used to
## end as "No score"; now it is scored, lower by the fault's factor, and recorded like any other landing.
func test_a_landing_with_a_broken_rule_is_scored_lower_and_recorded() -> String:
	var ts := _session()
	_fly_well(ts)
	var clean := ChallengeScore.score(ts.run)
	ts.run.faults = [{"title": "x", "reason": "A rule was broken on the way.", "tip": "Fly it again.", "hint": "", "step": 0, "steps": [], "severity": "moderate"}]
	ts._finish()
	if ts.result_kind != "complete" or ts.score.is_empty() or not FileAccess.file_exists(FILE):
		return "a finished run with a broken rule is scored and recorded: %s %s" % [ts.result_kind, ts.score.keys()]
	var want := roundi(float(clean.total) * 0.85)
	if int(ts.score.total) != want or int(ts.score.base) != int(clean.total):
		return "a moderate fault is 85 %% of %d = %d: %s" % [clean.total, want, ts.score.total]
	var cut: Array = ts.score.deductions
	if cut.size() != 1 or int(cut[0].points) != int(clean.total) - want or str(cut[0].reason) != "A rule was broken on the way.":
		return "the deduction names the rule and the points it cost: %s" % [cut]
	return "" if int(_file().get(J, {}).get("best", 0)) == want else "the lowered score is the one recorded: %s" % [_file()]


func test_two_faults_cost_less_than_twice_one_and_a_severe_one_halves() -> String:
	var one := ChallengeFaults.apply(1000, [{"reason": "a", "severity": "major"}])
	var two := ChallengeFaults.apply(1000, [{"reason": "a", "severity": "major"}, {"reason": "b", "severity": "major"}])
	var sev := ChallengeFaults.apply(800, [{"reason": "c", "severity": "severe"}])
	var plain := ChallengeFaults.apply(900, [{"reason": "d"}])  # no severity: moderate
	if one.total != 700 or two.total != 490 or sev.total != 400 or plain.total != 765:
		return "major 700, two majors 490, severe of 800 is 400, moderate of 900 is 765: %d %d %d %d" % [one.total, two.total, sev.total, plain.total]
	var sum := 0
	for d in two.deductions:
		sum += int(d.points)
	return "" if sum == 1000 - int(two.total) and two.deductions.size() == 2 else "the deductions add up to what was lost: %s" % [two]


func test_a_go_around_clears_the_faults_and_the_next_approach_is_scored_alone() -> String:
	var run := TrainingLogic.new_run(ChallengeCatalog.find(J))
	run.defer = true
	run.faults = [{"reason": "Unstable", "severity": "major"}]
	run.fired = {3: true}
	run.step = 1
	var snap := {"agl": 150.0, "vs": 0.0, "wow": 0.0}
	ChallengeFaults.go_around(run, snap, 0.1)  # the low point of the approach
	var gone := false
	for i in 120:  # 800 ft a minute from 150 ft: 300 ft up after 3.8 s, and the climb must then hold for 3 s
		snap.agl = 150.0 + float(i) * 8.0
		snap.vs = 800.0
		if ChallengeFaults.go_around(run, snap, 0.1):
			gone = true
			break
	if not gone:
		return "a 3 s climb of 300 ft or more from a low approach is a go-around"
	ChallengeFaults.restart_approach(run)
	if not run.faults.is_empty() or not run.fired.is_empty() or run.step != 0 or int(run.go_arounds) != 1:
		return "after a go-around: no faults, back to step 0, one go-around counted: %s" % [run]
	var wheels := {"agl": 2.0, "vs": 0.0, "wow": 1.0}  # a touch-and-go after the wheels touched is not a go-around
	var run2 := TrainingLogic.new_run(ChallengeCatalog.find(J))
	run2.step = (run2.lesson.steps as Array).size() - 1
	for i in 80:
		wheels.agl = float(i) * 6.0
		wheels.vs = 800.0
		wheels.wow = 1.0 if i == 0 else 0.0
		if ChallengeFaults.go_around(run2, wheels, 0.1):
			return "on the roll-out step a climb is the aircraft taking off again, a fault and not a go-around"
	return ""


## Every challenge ends on the roll-out step when the aircraft is on the ground at 2 kt or less for a second (it used to be 10 or 15
## kt, a walking pace), and not in the air or while rolling: the card then comes up by itself.
func test_every_challenge_ends_when_the_aircraft_stops_on_the_ground() -> String:
	for aircraft in ["c172", "a320", "c208"]:
		for ch in ChallengeCatalog.for_aircraft(aircraft):
			var last: Dictionary = ch.steps[ch.steps.size() - 1]
			var done: Array = last.done
			if done.size() != 2 or str(done[0][0]) != "gs" or float(done[0][2]) != 2.0 or str(done[1][0]) != "wow" or float(last.get("hold", 0.0)) != 1.0:
				return "%s (%s): the last step ends at a stop (gs <= 2 kt, wheels on the ground, 1 s): %s" % [ch.id, aircraft, last.done]
	var run := TrainingLogic.new_run(ChallengeCatalog.find(J))
	run.step = (run.lesson.steps as Array).size() - 1
	var finished := false
	for s in [[{"wow": 1.0, "gs": 12.0}, 3.0], [{"wow": 0.0, "gs": 1.0}, 3.0]]:  # walking pace, then slow in the air: not stopped
		for i in int(s[1] * 10.0):
			finished = finished or TrainingLogic.step(run, s[0], 0.1).finished
	if finished:
		return "12 kt on the ground, or 1 kt with the wheels up, is not a stop"
	for i in 15:
		finished = finished or TrainingLogic.step(run, {"wow": 1.0, "gs": 1.0}, 0.1).finished
	return "" if finished else "1 kt on the ground for 1.5 s ends the challenge"


func test_a_completed_challenge_is_recorded_and_its_card_shows_the_pilot() -> String:
	var ts := _session()
	_fly_well(ts)
	ts._finish()
	var e: Dictionary = _file().get(J, {})
	if ts.result_kind != "complete" or int(e.get("attempts", 0)) != 1 or (e.get("history", []) as Array).size() != 1:
		return "a completed challenge writes its best and one history entry: %s" % [e]
	var card := ts._hud._result as ChallengeCard
	if card == null or card.state != "best":
		return "the first score is a personal best, on the result card"
	var texts := card.find_children("*", "Label", true, false).map(func(l): return (l as Label).text)
	return "" if "Asha" in texts or texts.any(func(t): return str(t).contains("Asha")) else "the card names the pilot: %s" % [texts]
