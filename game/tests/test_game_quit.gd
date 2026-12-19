extends Node
## Quitting with a session recording running (core/game_quit.gd, ui/session_recorder.gd): the recorder finishes and its
## frame read-backs come back before the engine stops. Quitting with read-backs in flight aborted the game on macOS
## ("recursive_mutex lock failed"); tests/debug_exit_leaks.tscn -- --record reproduces it in a real window.


class FakeRecorder:
	extends Node
	var finished := false

	func _ready() -> void:
		add_to_group(GameQuit.GROUP)

	func finish() -> void:
		finished = true


func test_game_quit_finishes_recorders_first() -> String:
	var r := FakeRecorder.new()
	add_child(r)
	var log := []
	GameQuit.quit(get_tree(), 3, func(code: int): log.append([code, r.finished]))
	r.free()
	if log != [[3, true]]:
		return "quit runs once, after the recorder finished, with its exit code: %s" % [log]
	var none := []
	GameQuit.quit(get_tree(), 0, func(code: int): none.append(code))
	return "" if none == [0] else "nothing to wait for: quit at once (%s)" % [none]


## Godot's shutdown never ends while low-priority jobs are queued, and a few workers leave most of 64 in the queue.
func test_quitting_lets_the_queued_jobs_run_out() -> String:
	if not get_tree().root.tree_exiting.is_connected(GameQuit._last):
		return "every way out must go through GameQuit.guard"
	var ids := []
	for i in 64:
		ids.append(WorkerThreadPool.add_task(OS.delay_msec.bind(5)))
	var early := GameQuit.drain(0)
	var done := GameQuit.drain(60000)
	var left := ids.filter(func(id): return not WorkerThreadPool.is_task_completed(id)).size()
	for id in ids:
		WorkerThreadPool.wait_for_task_completion(id)
	if early or not done:
		return "drain says whether the queue ran out in time (at once %s, later %s)" % [early, done]
	# the last ones may still be running: they have left the queue
	return "" if left <= OS.get_processor_count() else "%d of 64 jobs are still queued" % left


func test_recorder_waits_for_readbacks() -> String:
	if not SessionRecorder.should_wait(2, 0) or not SessionRecorder.should_wait(1, SessionRecorder.FINISH_FRAMES - 1):
		return "read-backs out: keep waiting"
	if SessionRecorder.should_wait(0, 0) or SessionRecorder.should_wait(5, SessionRecorder.FINISH_FRAMES):
		return "none out, or out of patience: stop waiting"
	var rec := SessionRecorder.new()
	add_child(rec)
	var err := "" if rec.is_in_group(GameQuit.GROUP) else "the recorder joins GameQuit's group"
	var done := [false]
	var run := func():
		await rec.finish()
		done[0] = true
	run.call()  # nothing pending, not recording: finish() returns at once
	if err.is_empty() and not done[0]:
		err = "finish() with nothing pending must not wait"
	rec.free()
	return err


func test_quit_paths_use_game_quit() -> String:
	for p in ["res://ui/pause_menu.gd", "res://ui/menu/start_screen.gd", "res://core/renderer_restart.gd"]:
		var src := FileAccess.get_file_as_string(p)
		if src.contains("tree().quit(") or src.contains("tree.quit("):
			return "%s quits directly; use GameQuit.quit so a recording finishes first" % p
		if not src.contains("GameQuit.quit("):
			return "%s should quit through GameQuit.quit" % p
	return ""


## The A320 probes take --record: each finishes the recording before it quits (tests/probe_quit.gd). Before: quit() at once,
## and Godot aborted on exit two runs in three.
func test_recording_probes_finish_the_recording_first() -> String:
	for p in ["res://tests/probe_a320_ils.gd", "res://tests/probe_a320_landing.gd"]:
		var src := FileAccess.get_file_as_string(p)
		var q := src.rfind("get_tree().quit(")
		if q < 0 or src.rfind("await ProbeQuit.after_recording(") < 0 or src.rfind("await ProbeQuit.after_recording(") > q:
			return "%s: its last quit() must come after await ProbeQuit.after_recording()" % p
	return ""


## A recording that wanted an MP4 but has no working ffmpeg says it stays MKV, and why.
func test_recorder_says_when_no_mp4_is_made() -> String:
	var no_ffmpeg := SessionRecorder.saved_text("/r/a.mkv", true, false)
	var mp4 := SessionRecorder.saved_text("/r/a.mkv", true, true)
	var off := SessionRecorder.saved_text("/r/a.mkv", false, false)
	if not no_ffmpeg.contains("kept as MKV") or not no_ffmpeg.contains("ffmpeg") or not mp4.contains("a.mp4") or off != "saved /r/a.mkv":
		return "texts: %s | %s | %s" % [no_ffmpeg, mp4, off]
	return ""
