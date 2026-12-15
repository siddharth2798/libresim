class_name UpdateStage
extends RefCounted
## From checked downloads to a version that can take the installed one's place: unpack it beside the downloads, then hand
## over to core/update/swap.sh, which waits for the game to close and swaps (both macOS and Linux). `unpack` is slow: it
## runs on a worker thread (core/update/updates.gd). Both scripts are copied out of the .pck first.

const DIR := "res://core/update/"
const SCENERY_IN := {"macos": "Contents/Resources", "tar": ""}
const PROGRAM := {"macos": "Contents/MacOS/libresim", "tar": "libresim.sh"}


## Copies a script of this folder to `dir`; its path, or "" when that failed.
static func script(name: String, dir: String) -> String:
	var text := FileAccess.get_file_as_string(DIR + name)
	var path := dir.path_join(name)
	var f := FileAccess.open(path, FileAccess.WRITE)
	if text == "" or f == null:
		return ""
	f.store_string(text)
	return path


## Room needed for a download of `bytes`: the files, what they unpack to, and a margin.
static func room_needed(bytes: int) -> int:
	return bytes * 3


## Unpacks the plan's files (all in `dir`). {"new": <path of the new app, folder or file>} or {"error"}.
static func unpack(plan: Dictionary, kind: String, dir: String) -> Dictionary:
	var program := dir.path_join(str(plan.files[0].name))
	if kind == "appimage":
		FileAccess.set_unix_permissions(program, 0x1ED)  # rwxr-xr-x
		return {"new": program}
	var sh := script("unpack.sh", dir)
	var out := dir.path_join("stage")
	if sh == "" or not _run(sh, [out, program]):
		return {"error": "The update could not be unpacked."}
	var new := out.path_join("libresim.app" if kind == "macos" else "libresim")
	if not FileAccess.file_exists(new.path_join(PROGRAM[kind])):
		return {"error": "The update is not complete."}
	if plan.scenery == "new":
		var parts := []
		for i in range(1, plan.files.size()):
			parts.append(dir.path_join(str(plan.files[i].name)))
		if not _run(sh, [new.path_join(SCENERY_IN[kind])] + parts):
			return {"error": "The scenery could not be unpacked."}
	return {"new": new}


static func _run(sh: String, args: Array) -> bool:
	return OS.execute("/bin/sh", PackedStringArray([sh] + args)) == 0


## The arguments of swap.sh (pure, tested).
static func swap_args(sh: String, pid: int, install: Dictionary, new: String, scenery: String, state: String, version: String, reopen: bool) -> PackedStringArray:
	return PackedStringArray([sh, "swap", str(pid), str(install.kind), str(install.target), new, scenery, state, version, "open" if reopen else "leave"])


## Starts the swap; it waits for this process to end. False when it could not start.
static func hand_over(install: Dictionary, new: String, scenery: String, dir: String, state: String, version: String, reopen: bool) -> bool:
	var sh := script("swap.sh", dir)
	if sh == "":
		return false
	return OS.create_process("/bin/sh", swap_args(sh, OS.get_process_id(), install, new, scenery, state, version, reopen)) > 0


## Deletes the old copy a swap on quit left beside the install.
static func clean(install: Dictionary, dir: String) -> void:
	var sh := script("swap.sh", dir)
	if sh != "" and str(install.target) != "":
		OS.create_process("/bin/sh", PackedStringArray([sh, "clean", str(install.target)]))


## Deletes a folder of this updater with everything in it. Only ever called on folders below user://updates.
static func remove_tree(path: String) -> void:
	if not path.contains("/updates/"):
		return
	var d := DirAccess.open(path)
	if d == null:
		return
	d.include_hidden = true
	for f in d.get_files():
		d.remove(f)
	for sub in d.get_directories():
		if d.is_link(sub):
			d.remove(sub)
		else:
			remove_tree(path.path_join(sub))
	DirAccess.remove_absolute(path)
