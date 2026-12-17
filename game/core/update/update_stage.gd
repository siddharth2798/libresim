class_name UpdateStage
extends RefCounted
## From checked downloads to a version that can take the installed one's place: unpack it beside the downloads, then hand
## over to core/update/swap.sh, which waits for the game to close and swaps (both macOS and Linux). `unpack` is slow: it
## runs on a worker thread (core/update/updates.gd). Both scripts are copied out of the .pck first. Scenery packs that
## changed are unpacked beside the ones in use (SceneryStore.stage); the new version moves them in when it starts (adopt), so
## a version that is taken back still has its own.

const DIR := "res://core/update/"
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
	for p in plan.packs:
		var why := SceneryStore.stage(p.files.map(func(f): return dir.path_join(str(f.name))), str(p.region), str(p.id))
		if why != "":
			return {"error": why}
	var program := dir.path_join(str(plan.files[0].name))
	if kind == "appimage":
		FileAccess.set_unix_permissions(program, 0x1ED)  # rwxr-xr-x
		return {"new": program}
	var sh := script("unpack.sh", dir)
	var out := dir.path_join("stage")
	if sh == "" or OS.execute("/bin/sh", PackedStringArray([sh, "", out, program])) != 0:
		return {"error": "The update could not be unpacked."}
	var new := out.path_join("libresim.app" if kind == "macos" else "libresim")
	if not FileAccess.file_exists(new.path_join(PROGRAM[kind])):
		return {"error": "The update is not complete."}
	return {"new": new}


## The arguments of swap.sh (pure, tested).
static func swap_args(sh: String, pid: int, install: Dictionary, new: String, state: String, version: String, reopen: bool) -> PackedStringArray:
	return PackedStringArray([sh, "swap", str(pid), str(install.kind), str(install.target), new, state, version, "open" if reopen else "leave"])


## Starts the swap; it waits for this process to end. False when it could not start.
static func hand_over(install: Dictionary, new: String, dir: String, state: String, version: String, reopen: bool) -> bool:
	var sh := script("swap.sh", dir)
	if sh == "":
		return false
	return OS.create_process("/bin/sh", swap_args(sh, OS.get_process_id(), install, new, state, version, reopen)) > 0


## Deletes the old copy a swap on quit left beside the install.
static func clean(install: Dictionary, dir: String) -> void:
	var sh := script("swap.sh", dir)
	if sh != "" and str(install.target) != "":
		OS.create_process("/bin/sh", PackedStringArray([sh, "clean", str(install.target)]))
