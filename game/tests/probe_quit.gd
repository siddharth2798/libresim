class_name ProbeQuit
extends RefCounted
## How a probe quits: a session recording (--record) is finished first, its frame read-backs let come back, as GameQuit does
## for the game (core/game_quit.gd). Not GameQuit.quit itself: that also ends the flight log and the logbook, the player's
## files. Before: the probes called quit() straight away and Godot aborted on exit with a recording ("recursive_mutex lock
## failed"), two runs in three.


static func after_recording(tree: SceneTree) -> void:
	for r in tree.get_nodes_in_group(GameQuit.GROUP):
		if is_instance_valid(r) and r.has_method("finish"):
			await r.finish()
