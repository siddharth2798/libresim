class_name GameQuit
extends RefCounted
## Every way out of the game goes through quit(): Quit on the pause and start screens, the renderer restart, and the
## window's close button / Cmd+Q while a session recording runs (ui/session_recorder.gd takes those over then). A
## recording still running is stopped first and its frame read-backs are let finish.
## Why: the recorder reads each frame back with RenderingDevice.texture_get_data_async, whose callback is a GDScript
## lambda. Quitting with read-backs in flight let the rendering device call them during engine shutdown, after
## GDScript's own mutex was gone, and the game aborted ("recursive_mutex lock failed: Invalid argument", macOS,
## 2026-11-25: one quit in three with recording on).

const GROUP := "session_recorder"  # nodes with a finish() coroutine that must end before the engine stops
const PATIENCE_MS := 3000  # for what still runs when everything is saved and gone


## Once, at start (core/session.gd): what must end after the last node has gone and before the engine shuts down, whatever
## way the game quits (the window's close button and a plain quit() too).
static func guard(tree: SceneTree) -> void:
	tree.root.tree_exiting.connect(GameQuit._last)


## While shaders compile (ShaderWarm) the process ends itself once the queued jobs are done: the engine's shutdown waits for
## the driver, which cannot be called off, and the window stood there for up to 25 s. The same when the jobs do not run out
## in PATIENCE_MS. Nothing is lost: every node has gone, with its files closed. A headless run (tests, CI) waits longer, for
## its exit code.
static func _last() -> void:
	var compiling := ShaderWarm.busy()
	var drained := drain(PATIENCE_MS if DisplayServer.get_name() != "headless" else 60000)
	if not ends_itself(compiling, drained):
		return
	if OS.is_restart_on_exit_set():  # the engine would do this at the end of its shutdown
		OS.create_instance(OS.get_restart_on_exit_arguments())
	OS.kill(OS.get_process_id())


static func ends_itself(compiling: bool, drained: bool) -> bool:
	return compiling or not drained


## Let the queued background jobs run out. Godot 4.7.2 waits for ever in its shutdown when low-priority WorkerThreadPool
## jobs (the default of add_task) are still queued: every worker sleeps and nobody takes them (godotengine/godot#126038).
## Jobs are taken in order, so when one added now is done, none before it is queued. False when that takes longer than `ms`.
static func drain(ms: int) -> bool:
	var t := Time.get_ticks_msec()
	var last := WorkerThreadPool.add_task(GameQuit._nothing, false, "quit: the queue is empty")
	while not WorkerThreadPool.is_task_completed(last):
		if Time.get_ticks_msec() - t > ms:
			return false
		RenderingServer.force_sync()  # a job may be waiting for the main thread to take its rendering calls
		OS.delay_msec(1)
	WorkerThreadPool.wait_for_task_completion(last)
	return true


static func _nothing() -> void:
	pass


## Stop every recorder in the tree, wait for them, then quit (or call `quitter` instead: tests).
static func quit(tree: SceneTree, code := 0, quitter := Callable()) -> void:
	for l in tree.get_nodes_in_group("flight_log"):  # the flight log ends with its digest (core/flight_logger.gd)
		l.finish("quit", true)
	for b in tree.get_nodes_in_group("logbook"):  # the pilot's logbook gets its line for the flight (core/logbook_recorder.gd)
		b.finish("quit")
	for u in tree.get_nodes_in_group("updates"):  # "When I quit": the downloaded version goes in once this process ends
		u.before_quit()
	for r in tree.get_nodes_in_group(GROUP):
		if is_instance_valid(r) and r.has_method("finish"):
			await r.finish()
	if quitter.is_valid():
		quitter.call(code)
	else:
		tree.quit(code)
