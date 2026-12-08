class_name PilotLegacy
extends RefCounted
## File work of PilotStore: copy what the game kept in the user folder before there were pilots into the first pilot's
## folder (copy, never move: the originals stay), and delete a pilot's folder tree.


## Copy the legacy files and folders (PilotStore.LEGACY_FILES / LEGACY_DIRS) from `src` into `dst`; returns the file count.
## A file that is already in `dst` is kept.
static func copy_into(src: String, dst: String) -> int:
	var n := 0
	DirAccess.make_dir_recursive_absolute(dst)
	for f in PilotStore.LEGACY_FILES:
		n += _copy_file(src.path_join(f), dst.path_join(f))
	for d in PilotStore.LEGACY_DIRS:
		n += _copy_tree(src.path_join(d), dst.path_join(d))
	return n


static func _copy_file(from: String, to: String) -> int:
	if not FileAccess.file_exists(from) or FileAccess.file_exists(to):
		return 0
	return 1 if DirAccess.copy_absolute(from, to) == OK else 0


static func _copy_tree(from: String, to: String) -> int:
	var d := DirAccess.open(from)
	if d == null:
		return 0
	DirAccess.make_dir_recursive_absolute(to)
	var n := 0
	for f in d.get_files():
		n += _copy_file(from.path_join(f), to.path_join(f))
	for sub in d.get_directories():
		n += _copy_tree(from.path_join(sub), to.path_join(sub))
	return n


## Delete `dir` with everything in it. Refuses a folder that is not inside a "pilots" folder, so a wrong id can never reach
## the rest of the user folder.
static func remove_tree(dir: String) -> void:
	if dir.get_base_dir().get_file() == "pilots":
		_remove(dir)


static func _remove(dir: String) -> void:
	var d := DirAccess.open(dir)
	if d == null:
		return
	for f in d.get_files():
		DirAccess.remove_absolute(dir.path_join(f))
	for sub in d.get_directories():
		_remove(dir.path_join(sub))
	DirAccess.remove_absolute(dir)
