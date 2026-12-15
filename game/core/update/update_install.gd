class_name UpdateInstall
extends RefCounted
## How this copy of the game is installed, which decides how it updates (docs/USAGE.md "Updates"):
##   macos     libresim.app: replaced as a whole          tar    the extracted libresim/ folder: replaced as a whole
##   appimage  the one file: replaced                     flatpak, source, unknown: the player is told, nothing is touched
## `detect` is pure (tests pass every case on any system); `here` asks the running game.


static func here() -> Dictionary:
	var d := detect(OS.has_feature("editor"), OS.get_name(), OS.get_executable_path(), OS.get_environment("APPIMAGE"), OS.get_environment("FLATPAK_ID"))
	d.scenery = scenery_id(Paths.data("scenery.json"))
	return d


## {kind, target: the app, folder or file to replace ("" = none), moved: macOS runs a copy from a hidden folder}
static func detect(editor: bool, os: String, exe: String, appimage: String, flatpak: String) -> Dictionary:
	if editor:
		return {"kind": "source", "target": "", "moved": false}
	if os == "macOS":
		var at := exe.find(".app/Contents/MacOS/")
		if at < 0:
			return {"kind": "unknown", "target": "", "moved": false}
		# an app opened straight from Downloads runs from a random read-only path (App Translocation)
		return {"kind": "macos", "target": exe.left(at + 4), "moved": exe.contains("/AppTranslocation/")}
	if os == "Linux":
		if flatpak != "":
			return {"kind": "flatpak", "target": "", "moved": false}
		if appimage != "":
			return {"kind": "appimage", "target": appimage, "moved": false}
		return {"kind": "tar", "target": exe.get_base_dir(), "moved": false}
	return {"kind": "unknown", "target": "", "moved": false}


## Can the game replace this install? Renaming it needs write access to the folder it sits in.
static func replaceable(install: Dictionary) -> bool:
	var target := str(install.get("target", ""))
	if target == "" or bool(install.get("moved", false)):
		return false
	return _can_write(target.get_base_dir()) and (str(install.kind) == "appimage" or _can_write(target))


static func _can_write(dir: String) -> bool:
	var probe := dir.path_join(".libresim-write-test-%d" % OS.get_process_id())
	var f := FileAccess.open(probe, FileAccess.WRITE)
	if f == null:
		return false
	f.close()
	DirAccess.remove_absolute(probe)
	return true


## The id of the installed scenery (data/scenery.json, written by tools/package/scenery_id.py); "" = none or unreadable.
static func scenery_id(path: String) -> String:
	if not FileAccess.file_exists(path):
		return ""
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	return str(d.get("id", "")) if d is Dictionary else ""


static func label(kind: String) -> String:
	return {"macos": "Mac app", "tar": "Linux folder", "appimage": "Linux AppImage", "flatpak": "Flatpak", "source": "source folder (run.sh)"}.get(kind, "unknown")
