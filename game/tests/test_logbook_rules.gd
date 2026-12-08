extends Node
## What the logbook logs and the one word it gives a flight (core/logbook_tracker.gd, logbook_recorder.gd; docs/USAGE.md "Logbook"):
## Landed (a landing and the aircraft ended on the ground, or a lesson / challenge was finished), Crashed (the damage model crashed
## it), Abandoned (anything else); a session that went nowhere in under a minute is not logged; every way a flight ends writes ONE
## line (leaving, quitting, window closed, Try again / F5); a paused or replayed flight does not count; a loaded flight is not a
## landing. The recorder is driven here through Props (the tracker reads what the damage model and the FDM node publish), scratch
## folders only.

const ROOT := "user://_test_logbook_rules/"
const STEP := 0.25  # the recorder's 4 Hz

var _snap := {}
var _snapped := false
var _recs: Array[LogbookRecorder] = []
var _fdms: Array[FdmNode] = []


## The Props this test changes are put back by teardown().
func _begin() -> void:
	if not _snapped:
		_snap = Props._p.duplicate(true)
		_snapped = true


func teardown() -> void:
	for r in _recs:
		if is_instance_valid(r):
			r._done = true
			r.free()
	_recs.clear()
	for f in _fdms:
		f.free()
	_fdms.clear()
	if _snapped:
		Props._p = _snap
		_snap = {}
		_snapped = false
	PilotLegacy._remove(ROOT.trim_suffix("/"))


func _rec(name: String) -> LogbookRecorder:
	_begin()
	PilotLegacy._remove(ROOT + name)
	DirAccess.make_dir_recursive_absolute(ROOT + name)
	Props.set_v("damage/crashed", false)
	Props.set_v("damage/last_touchdown", {})
	var r := LogbookRecorder.new()
	r.logbook = Logbook.new(ROOT + name)
	add_child(r)
	_recs.append(r)
	return r


## `secs` of flight, a look every STEP: on the ground (`wow`) or `agl` m up, `gs` m/s.
func _run(r: LogbookRecorder, secs: float, wow: bool, agl := 0.0, gs := 0.0, pos := Vector3.ZERO) -> void:
	Props.set_v("fdm/wow", wow)
	Props.set_v("fdm/agl_m", agl)
	Props.set_v("fdm/groundspeed_mps", gs)
	Props.set_v("fdm/vs_mps", 0.0 if wow else -2.0)
	Props.set_v("fdm/position_enu", pos)
	for i in int(round(secs / STEP)):
		r.update(STEP)


func _touchdown(r: LogbookRecorder, sink_fpm: float, at := 100.0) -> void:
	Props.set_v("damage/last_touchdown", {"sink_fpm": sink_fpm, "n": at, "e": 5.0})
	_run(r, STEP, true, 0.0, 30.0, Vector3(at, 0, 0))


## Parked, taxi, take off, a circuit, land and stop. Returns the recorder, not finished.
func _circuit(r: LogbookRecorder, sink := 180.0) -> void:
	_run(r, 30.0, true)
	_run(r, 20.0, true, 0.0, 6.0)
	_run(r, 90.0, false, 120.0, 45.0)
	_touchdown(r, sink)
	_run(r, 20.0, true, 0.0, 4.0, Vector3(100, 0, 0))
	_run(r, 10.0, true, 0.0, 0.0, Vector3(100, 0, 0))


func _lines(r: LogbookRecorder) -> Array:
	return r.logbook.read_page(0, 50)


# ---- the three words ---------------------------------------------------------------------------------

func test_a_circuit_that_ends_on_the_ground_is_landed_with_its_numbers() -> String:
	var r := _rec("landed")
	_circuit(r)
	r.finish("left")
	var l := _lines(r)
	if l.size() != 1:
		return "one line for the flight, got %d" % l.size()
	var e: Dictionary = l[0]
	if e.o != "Landed" or e.ld != 1 or e.best != 180 or e.worst != 180:
		return "Landed, 1 landing at 180 fpm: %s" % [e]
	if absf(float(e.air) - 90.0) > 2.0 or absf(float(e.tot) - 170.0) > 3.0:
		return "90 s in the air of about 170 s: %s" % [e]
	var mode := "free" if Session.training == "" else Session.mode
	return "" if e.m == mode and e.ac == str(Session.setup.get("aircraft", AircraftDef.DEFAULT_ID)) else "mode and aircraft: %s" % [e]


func test_a_crash_is_crashed_and_a_crash_on_touchdown_is_not_a_landing() -> String:
	var r := _rec("crash")
	_run(r, 20.0, true, 0.0, 6.0)
	_run(r, 40.0, false, 100.0, 45.0)
	Props.set_v("damage/crashed", true)
	Props.set_v("damage/last_touchdown", {"sink_fpm": 1400.0, "n": 50.0, "e": 5.0})
	_run(r, STEP, true, 0.0, 30.0)
	_run(r, 120.0, true, 0.0, 0.0)  # the crash screen: the clock stops
	r.finish("left")
	var e: Dictionary = _lines(r)[0]
	if e.o != "Crashed" or e.ld != 0 or e.has("best"):
		return "the crash is the touchdown, not a landing: %s" % [e]
	return "" if e.tot < 70 else "the clock stops at the crash (tot %s)" % e.tot


func test_left_in_the_air_or_never_landed_is_abandoned() -> String:
	var r := _rec("air")
	_run(r, 20.0, true, 0.0, 6.0)
	_run(r, 60.0, false, 150.0, 45.0)
	r.finish("quit")
	var e: Dictionary = _lines(r)[0]
	if e.o != "Abandoned" or e.ld != 0 or e.to != "":
		return "still airborne at the end: Abandoned, no destination: %s" % [e]
	var r2 := _rec("taxi")  # taxied about and stopped: went somewhere, never landed
	_run(r2, 40.0, true, 0.0, 6.0)
	r2.finish("left")
	var e2: Dictionary = _lines(r2)[0]
	return "" if e2.o == "Abandoned" and e2.air == 0 else "taxiing only: Abandoned with no air time: %s" % [e2]


func test_a_landing_followed_by_another_take_off_is_abandoned_if_it_ends_airborne() -> String:
	var r := _rec("touch_go")
	_circuit(r)
	_run(r, 15.0, true, 0.0, 40.0, Vector3(100, 0, 0))
	_run(r, 40.0, false, 80.0, 45.0, Vector3(100, 0, 0))
	r.finish("quit")
	var e: Dictionary = _lines(r)[0]
	return "" if e.o == "Abandoned" and e.ld == 1 else "one landing, ended in the air: Abandoned: %s" % [e]


func test_a_finished_lesson_or_challenge_is_landed_unless_it_crashed() -> String:
	var tr := LogbookTracker.new()
	tr.total_s = 300.0
	tr.air_s = 240.0
	if tr.outcome(true) != "Landed" or tr.outcome(false) != "Abandoned":
		return "a finished lesson that never landed (takeoff, cruise) is Landed; unfinished and airborne is Abandoned"
	tr.crashed = true
	return "" if tr.outcome(true) == "Crashed" else "a crash is Crashed even if the lesson was 'complete'"


# ---- what counts as a landing ---------------------------------------------------------------------

func test_a_hop_a_bounce_and_a_spawn_are_not_landings() -> String:
	var r := _rec("hop")
	_run(r, 20.0, true, 0.0, 30.0)
	_run(r, 3.0, false, 4.0, 35.0)  # a short hop (a bounce): under 5 s and under 15 m
	_touchdown(r, 90.0)
	_run(r, 10.0, true, 0.0, 20.0)
	_run(r, 30.0, false, 10.0, 40.0)  # long enough but never 15 m up
	_touchdown(r, 90.0, 200.0)
	r.finish("left")
	var e: Dictionary = _lines(r)[0]
	return "" if e.ld == 0 and not e.has("best") else "no landing was made: %s" % [e]


func test_a_loaded_flight_is_not_a_landing() -> String:
	var r := _rec("loaded")
	_run(r, 90.0, false, 100.0, 45.0, Vector3(0, 0, 0))
	_run(r, 10.0, true, 0.0, 0.0, Vector3(5000, 0, 0))  # a saved flight loaded on the ground, 5 km away
	r.finish("left")
	var e: Dictionary = _lines(r)[0]
	return "" if e.ld == 0 else "a jump of 5 km is a load, not a touchdown: %s" % [e]


func test_two_landings_keep_the_softest_and_the_hardest() -> String:
	var r := _rec("two")
	_circuit(r, 300.0)
	_run(r, 15.0, true, 0.0, 40.0, Vector3(100, 0, 0))
	_run(r, 60.0, false, 100.0, 45.0, Vector3(100, 0, 0))
	_touchdown(r, 90.0, 400.0)
	_run(r, 20.0, true, 0.0, 0.0, Vector3(400, 0, 0))
	r.finish("left")
	var e: Dictionary = _lines(r)[0]
	return "" if e.ld == 2 and e.best == 90 and e.worst == 300 and e.o == "Landed" else "two landings 90 and 300 fpm: %s" % [e]


# ---- not logged, never twice -----------------------------------------------------------------------

func test_opening_and_quitting_is_not_logged() -> String:
	var r := _rec("tiny")
	_run(r, 40.0, true)  # parked for 40 s
	r.finish("quit")
	if r.written != 0 or not _lines(r).is_empty() or FileAccess.file_exists(r.logbook.log_path()):
		return "a session under a minute that never moved or left the ground is not logged"
	var r2 := _rec("minute")
	_run(r2, 70.0, true)  # but a minute parked is a session
	r2.finish("quit")
	return "" if r2.written == 1 else "parked for over a minute is logged (Abandoned)"


func test_one_flight_is_one_line_however_many_ways_it_ends() -> String:
	var r := _rec("once")
	_circuit(r)
	r.finish("quit")
	r.finish("window closed")
	r.restart()
	r.commit()
	_recs.erase(r)
	r.free()  # _exit_tree finishes as well
	var lb := Logbook.new(ROOT + "once")
	return "" if lb.read_page(0, 10).size() == 1 and lb.totals().n == 1 else "left, quit and window closed are one ending: %d lines" % lb.read_page(0, 10).size()


func test_try_again_logs_the_attempt_and_makes_no_phantom_lines() -> String:
	var r := _rec("again")
	_circuit(r)
	r.restart()  # F5 after the first attempt
	if r.written != 1:
		return "the attempt that was flying is logged when it is restarted"
	r.restart()  # F5 again at once: nothing happened in between
	r.restart()
	r.finish("left")
	if r.written != 1:
		return "restarting a session where nothing happened adds no line (%d lines)" % r.written
	var r2 := _rec("again2")
	_run(r2, 70.0, false, 150.0, 45.0)
	r2.restart()
	_circuit(r2)
	r2.finish("left")
	var l := _lines(r2)
	return "" if l.size() == 2 and l[0].o == "Landed" and l[1].o == "Abandoned" else "two attempts, two lines, newest first: %s" % [l.map(func(e): return e.o)]


func test_pause_and_replay_do_not_count() -> String:
	var r := _rec("paused")
	var f := FdmNode.new()
	_fdms.append(f)
	r.fdm_node = f
	_run(r, 70.0, false, 150.0, 45.0)
	var before := r.tracker.total_s
	f.paused = true
	_run(r, 300.0, false, 150.0, 45.0)
	f.paused = false
	f.replaying = true
	_run(r, 300.0, false, 150.0, 45.0)
	f.replaying = false
	return "" if r.tracker.total_s == before and absf(before - 70.0) < 1.0 else "paused and replayed time is not flight time: %s then %s" % [before, r.tracker.total_s]


func test_quitting_through_game_quit_logs_the_flight_first() -> String:
	var r := _rec("quit")
	_circuit(r)
	var codes := []
	GameQuit.quit(get_tree(), 0, func(c: int): codes.append(c))
	return "" if codes == [0] and r.written == 1 and r.logbook.totals().n == 1 else "GameQuit finishes the logbook before it quits (%s, %d lines)" % [codes, r.written]


func test_a_run_that_must_not_write_files_leaves_the_pilots_logbook_alone() -> String:
	_begin()
	Props.set_v("damage/crashed", false)
	var path := Pilots.path("logbook.jsonl")
	var before := FileAccess.get_file_as_bytes(path).size()
	var r := LogbookRecorder.new()  # no logbook given: the current pilot's, written only in an interactive run (a test is not)
	add_child(r)
	_recs.append(r)
	_circuit(r)
	r.finish("left")
	return "" if r.written == 0 and FileAccess.get_file_as_bytes(path).size() == before else "a test run must not write the player's logbook"
