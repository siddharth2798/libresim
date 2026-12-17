class_name RendererRestart
extends RefCounted
## Switching between the Mobile and Forward+ renderers needs a new process: Godot picks the rendering method once, at
## start. After the player confirms (ui/menu/restart_prompt.gd), restart() relaunches libresim with the same command line
## (OS.set_restart_on_exit, every platform), so override.cfg's renderer takes effect. A running flight is saved first
## (user://saves/<RESUME>.json) and resumed straight after the restart (start_screen.gd reads RESUME_ARG); that save is
## deleted once it has been loaded (Situation.load_pending).

const RESUME := "_renderer_restart"
const RESUME_ARG := "--resume-flight="
const FLIGHT := "res://world/flight.tscn"
const MATCHED_ARG := "--renderer-matched"  # this start is the relaunch for the preset's renderer: never a second one


## Save the flight if there is one, then quit and come back with the same arguments (minus an old renderer override).
static func restart(tree: SceneTree) -> void:
	var resume := ""
	var scene := tree.current_scene
	if scene != null and scene.scene_file_path == FLIGHT and Situation.why_not_save(scene) == "":
		if Situation.save(scene, RESUME) == "":
			resume = SituationStore.file_name(RESUME)
	OS.set_restart_on_exit(true, arguments(OS.get_cmdline_args(), OS.get_cmdline_user_args(), resume))
	GameQuit.quit(tree)  # a running recording finishes first


## A copy of the game with no saved renderer (a new install: override.cfg lives beside the executable, the preset in the
## player's folder) starts on the project's default. Start again at once on the preset's, before anything is loaded: a
## flight on the wrong one is slower, and its shaders would be compiled for nothing.
static func match_now(tree: SceneTree) -> void:
	var user := OS.get_cmdline_user_args()
	if not may_match(OS.get_cmdline_args(), user):
		return
	user.append(MATCHED_ARG)
	OS.set_restart_on_exit(true, arguments(OS.get_cmdline_args(), user, resume_file(user)))
	GameQuit.quit(tree)


## Not twice (the saved file may not be read, or not be writable), and not against --rendering-method (pure, tested).
static func may_match(engine: PackedStringArray, user: PackedStringArray) -> bool:
	if user.has(MATCHED_ARG):
		return false
	for a in engine:
		if a.begins_with("--rendering-method"):
			return false
	return true


## The relaunch command line: engine arguments without --rendering-method (it would override override.cfg), the user
## arguments without an old resume, plus the resume of this flight when there is one (pure, tested).
static func arguments(engine: PackedStringArray, user: PackedStringArray, resume: String) -> PackedStringArray:
	var out := PackedStringArray()
	var skip := false
	for a in engine:
		if skip:
			skip = false
			continue
		if a == "--rendering-method":
			skip = true
			continue
		if a.begins_with("--rendering-method="):
			continue
		out.append(a)
	var mine := PackedStringArray()
	for a in user:
		if not a.begins_with(RESUME_ARG):
			mine.append(a)
	if resume != "":
		mine.append(RESUME_ARG + resume)
	if not mine.is_empty():
		out.append("--")
		out.append_array(mine)
	return out


## The save to resume after a restart ("" when this start is not one).
static func resume_file(user: PackedStringArray) -> String:
	for a in user:
		if a.begins_with(RESUME_ARG):
			return a.substr(RESUME_ARG.length())
	return ""


## Started again with a flight to carry on: put its setup into the Session and queue its load (Situation.pending_load).
## False when this start is not one, or the save is gone.
static func resume_into_session(user: PackedStringArray) -> bool:
	var file := resume_file(user)
	var d := SituationStore.read(file) if file != "" else {}
	if d.is_empty():
		return false
	var setup: Dictionary = Session.DEFAULT.duplicate(true)
	setup.merge(d.get("setup", {}), true)
	Session.setup = setup
	Situation.pending_load = file
	return true
