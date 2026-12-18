class_name TrainingSession
extends Node
## Runs a training lesson inside the flight scene (Session.training = lesson id, set by the Training page or --lesson=ID). Each
## 30 Hz tick it builds a snapshot of the flight (speed, height, runway-relative position, glide-path deviation ...), advances
## the lesson (training_logic.gd), drives the card / gauges (training_hud.gd), the 3D markers (training_markers.gd) and coach
## messages, and shows the graded result at the end.
## Assist level (Session.assist): full = markers + gauges + hints; light = card + hints + callouts; off = card and warnings only.
## A lesson ends graded (all steps done) or "not completed" (touched down or left the approach too early, crashed ...: abort
## rules in lessons.json): the pilot always gets a result card. Try again / F5 restarts it.
## A challenge (Session.mode "challenge", challenge_catalog.gd) runs the same way with no coaching and nothing on screen while
## flying (no clock, no step card, no step-done toasts; a goal toast at the start): its own ground marks (challenge_marks.gd),
## and at the end one report card (challenge_hud.gd) with the goal, steps, time and a score out of 1000 with a saved best
## (challenge_score.gd).
## A challenge's broken abort rule does not stop it: every one is kept once (run.faults) and costs points when the flight ends
## (challenge_faults.gd); a go-around before touchdown restarts the approach and clears them. The flight ends when the aircraft has
## stopped (the last step: ground speed 2 kt or less for 1 s, or standing still 2 s) with a score and a chime. Only a crash or a gear
## failure ends it at once, with no score.
## The snapshot (metrics) is training_snapshot.gd. A lesson of kind "controls" is run by control_lesson.gd instead (the aircraft
## held still). Dials pointed out, New idea cards and the dial check of the first lessons: lesson_guide.gd. `run`, `stars` and `result_kind` stay here, so the logbook and the flight log read every lesson the same way.

const TICK_HZ := 30.0  # docs/USAGE.md "Tick rates"

var fdm_node: FdmNode
var airports: AirportBuilder
var terrain: TerrainQuadtree
var run: Dictionary = {}
var _lesson: Dictionary
var _held: ControlLesson  # runs a lesson of kind "controls"
var _hud: TrainingHud  # a ChallengeHud in a challenge
var guide: LessonGuide  # null in a challenge
var _markers: TrainingMarkers
var _marks: ChallengeMarks  # a challenge's own ground marks (spot, stop line), at every assist level
var _shot := TrainingSnapshot.new()
var _rw := {}
var challenge := false
var _intro_shown := false  # a challenge's goal toast, shown on the first tick of each attempt
var score := {}  # a finished challenge's ChallengeScore.score() plus best / new_best
var _stopped_t := 0.0  # s standing still on the ground (flight_over)
var _snap := {}
var _tick := TickRate.new(TICK_HZ)
var result_kind := ""  # "" while flying the lesson, then "complete" or "incomplete"
var stars := 0  # a finished lesson's stars (the pilot's logbook line, core/logbook_recorder.gd); a challenge's are in `score`


func setup(f: FdmNode, ab: AirportBuilder, t: TerrainQuadtree) -> void:
	fdm_node = f
	airports = ab
	terrain = t
	if Session.training == "":
		set_physics_process(false)
		return
	challenge = Session.mode == "challenge"
	_lesson = TrainingLogic.current()
	if _lesson.is_empty():
		push_warning("unknown %s %s" % [Session.mode, Session.training])
		set_physics_process(false)
		return
	if str(_lesson.get("kind", "")) == "controls":
		set_physics_process(false)
		_held = ControlLesson.begin(self, f)
		return
	var raw := _lesson
	if not challenge:
		_lesson = LessonGuide.with_keys(raw)
	if challenge:
		ChallengeSound.preload_async()  # the completion chime, loaded in the background (nothing reads a file at the end)
	_hud = ChallengeHud.new() if challenge else TrainingHud.new()
	get_parent().get_node("UI").add_child(_hud)
	_hud.setup(_lesson, Session.assist)
	_hud.retry.connect(retry)
	_hud.next_lesson.connect(_next_lesson)
	_hud.to_menu.connect(_to_menu)
	if airports != null and airports.data != null:
		_shot.find_runway(airports.data.runways, str(Session.setup.airport), str(Session.setup.runway))
	_shot.mark_m = float(_lesson.get("mark_m", 0.0))
	_rw = _shot.rw
	if not _rw.is_empty() and not (_lesson.get("marks", []) as Array).is_empty():
		_marks = ChallengeMarks.new()
		get_parent().add_child(_marks)
		_marks.setup(_lesson, _rw, t.height_at if t else Callable())
	if Session.assist == "full" and not _rw.is_empty():
		_markers = TrainingMarkers.new()
		get_parent().add_child(_markers)
		_markers.setup(_rw.thr, _rw.hdg, _rw.elev, _rw.length, t.height_at if t else Callable())
		for m in _lesson.get("markers", []):
			match m:
				"centreline": _markers.add_centreline()
				"hoops": _markers.add_rings()
				"aimpoint": _markers.add_aimpoint()
	if not challenge:
		guide = LessonGuide.attach(self, _hud, raw)
	restart()


## The same lesson with other texts (the pilot changed a key).
func use_lesson(lesson: Dictionary) -> void:
	_lesson = lesson
	run.lesson = lesson
	_hud._lesson = lesson
	_hud.show_step(run.step)


func _to_menu() -> void:
	BusyOverlay.load_scene(get_tree(), "res://ui/menu/start_screen.tscn", "Loading the menu…")


## "Try again": put the aircraft back at the lesson start (what F5 does; it calls restart()).
func retry() -> void:
	var flight := get_parent()
	if flight.has_method("_reset"):
		flight._reset()
	else:
		get_tree().reload_current_scene()


## (Re)start the lesson from step 1 (also on F5).
func restart() -> void:
	if _lesson.is_empty():
		return
	run = TrainingLogic.new_run(_lesson)
	run.defer = challenge  # a challenge's broken rule shows at the end of the flight, not mid-air
	if challenge:
		_seed_weather()
	_stopped_t = 0.0
	ChallengeSound.stop(self)
	result_kind = ""
	stars = 0
	score = {}
	if _held != null:
		_held.restart()
		return
	_intro_shown = false
	_hud.reset()
	_hud.show_step(0)
	_enter_step(0)
	if _markers:
		_markers.reset_rings()


## A challenge's gusts and turbulence repeat in every attempt (Weather.seed_noise: the seed is the challenge and the aircraft, or
## the challenge's own gust_seed, ChallengeGust), so scores compare. Lessons and free flight never get here and stay random.
func _seed_weather() -> void:
	var w := get_parent().get_node_or_null("Weather") as Weather if get_parent() != null else null
	if w != null:
		w.seed_noise(ChallengeGust.key(_lesson, str(Session.setup.get("aircraft", AircraftDef.DEFAULT_ID)), OS.get_cmdline_user_args(), Session.interactive()))


## True when this flight's gusts repeat every attempt (the result card says so only then).
func same_weather() -> bool:
	var w := get_parent().get_node_or_null("Weather") as Weather if get_parent() != null else null
	return w != null and w.seeded_key != ""


## The flight as metrics now (training_snapshot.gd); the probes' scripted pilots read it too (tests/lesson_pilots.gd).
func _snapshot() -> Dictionary:
	return _shot.take(fdm_node.position_enu())


func _physics_process(dt: float) -> void:
	var h := _tick.step(dt)
	if h > 0.0:
		update(h)


## One lesson check for `dt`, the true time since the last (the step hold timers count it).
func update(dt: float) -> void:
	if run.is_empty() or run.done or fdm_node.paused or fdm_node.replaying:
		return
	if challenge and not _intro_shown:
		_intro_shown = true
		(_hud as ChallengeHud).show_intro()
	if fdm_node.fdm.damage.crashed:
		_abort(TrainingLogic.abort(run, "You crashed during step {n}, {step}.", str(_lesson.get("crash_tip", ""))), true)
		return
	if challenge and not fdm_node.fdm.damage.gear_failed.is_empty():  # a broken landing earns no score
		_abort(TrainingLogic.abort(run, gear_failure_reason(fdm_node.fdm.damage), str(_lesson.get("crash_tip", ""))), false)
		return
	_snap = _snapshot()
	if _markers != null:
		_markers.fly(_snap)
	var ev := TrainingLogic.step(run, _snap, dt)
	if ev.go_around:  # the faults and the numbers so far are gone; the approach counts again from here
		_notify("Go-around: your score restarts on the next approach", "", Notifications.INFO)
		_stopped_t = 0.0
		return
	if Session.assist != "off" or challenge:  # a challenge keeps its warnings (stand-ins for real cues); no hints or gauges
		for c in ev.say:
			_coach(str(c[0]), int(c[1]))
	if not run.done:
		_hud.update_gauges(_snap, run.s0)
	if ev.completed >= 0:
		if not challenge:  # a challenge shows no progress while flying; the report lists the steps
			for k in ev.skipped:
				_notify("✓  " + str(_lesson.steps[k].title), "", Notifications.INFO)
			var did := "✓  " + str(_lesson.steps[ev.completed].title)
			if ev.finished or not _hud.say(did, false):
				_notify(did, "", Notifications.INFO)
		if ev.finished:
			_finish()
		else:
			_hud.show_step(run.step)
			_enter_step(run.step)
	elif not ev.aborted.is_empty():
		_abort(ev.aborted, false)
	elif challenge and not run.done:  # a challenge ends once it stands still for 2 s (its steps may never finish: short of the
		_stopped_t = _stopped_t + dt if standing(_snap) else 0.0  # runway, off it): the parts not flown score 0
		if _stopped_t >= 2.0:
			_finish()


## On the ground and (nearly) stopped.
static func standing(snap: Dictionary) -> bool:
	return float(snap.get("wow", 0.0)) > 0.5 and float(snap.get("gs", 99.0)) <= 2.0


## Why a challenge ended on a gear failure: the failure's own message, not the latest damage event (a tail strike or a
## nose-first landing can come after it).
static func gear_failure_reason(dm: Damage) -> String:
	var why := "The landing gear failed during step {n}, {step}"
	return why + (": " + dm.gear_reason if dm.gear_reason != "" else ".")


func _enter_step(i: int) -> void:
	var st: Dictionary = _lesson.steps[i]
	if guide != null:
		guide.enter(i)
	if guide == null or not guide.holding():
		_speak(str(st.text))
	if _markers == null:
		return
	if st.has("beacon_dhdg"):  # beacon in the direction of the target heading
		var hd := fposmod(rad_to_deg(Props.get_f("fdm/heading_rad")), 360.0)
		_markers.set_beacon(fdm_node.position_enu(), hd + float(st.beacon_dhdg))
	else:
		_markers.clear_beacon()


## The lesson cannot be finished: tell the pilot why (coach line + result card, or the ended
## lesson card after a crash, where the crash card has the buttons).
func _abort(info: Dictionary, crashed: bool) -> void:
	result_kind = "incomplete"
	if challenge:
		info["time"] = run.t  # the report says how long the run lasted
	if _markers:
		_markers.clear_beacon()
	_coach(str(info.reason), 1)
	if crashed:
		_hud.show_ended(info)
	else:
		_hud.show_incomplete(info)


func _finish() -> void:
	result_kind = "complete"
	if challenge:
		run.done = true
		score = ChallengeScore.score(run)
		score.merge(ChallengeScore.save_best(str(_lesson.id), int(score.total), int(score.stars), str(Session.setup.get("aircraft", AircraftDef.DEFAULT_ID))))
		score["same_weather"] = same_weather()
		(_hud as ChallengeHud).show_score(score)
		ChallengeSound.play(self)
		if _markers:
			_markers.clear_beacon()
		return
	var grade := TrainingLogic.grade(run)
	stars = int(grade.stars)
	TrainingLogic.save_stars(_lesson.id, grade.stars)
	var lessons := TrainingLogic.lessons_for(str(Session.setup.get("aircraft", AircraftDef.DEFAULT_ID)))
	var idx := lessons.find_custom(func(l): return l.id == _lesson.id)
	_hud.show_result(grade, idx >= 0 and idx + 1 < lessons.size())
	if _markers:
		_markers.clear_beacon()


func _next_lesson() -> void:
	var lessons := TrainingLogic.lessons_for(str(Session.setup.get("aircraft", AircraftDef.DEFAULT_ID)))
	var idx := lessons.find_custom(func(l): return l.id == _lesson.id)
	if idx >= 0 and idx + 1 < lessons.size():
		TrainingLogic.begin(lessons[idx + 1], Session.assist)
		get_tree().reload_current_scene()


func _coach(text: String, level: int) -> void:
	if _hud == null or not _hud.say(text, level >= 1):
		_notify(text, "", Notifications.CAUTION if level >= 1 else Notifications.INFO)
	_speak(text)


func _notify(title: String, detail: String, level: int) -> void:
	var n := get_tree().get_first_node_in_group("notifications")
	if n:
		n.post(title, detail, level, "train:" + title)


func _speak(text: String) -> void:
	var c := get_tree().get_first_node_in_group("callouts")
	if c and Session.assist != "off":
		c.speak(text)
