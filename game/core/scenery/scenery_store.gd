class_name SceneryStore
extends RefCounted
## Where a packaged game keeps its scenery (the data/ folder: terrain, imagery, buildings, airports). GitHub takes files up
## to 2 GiB, so the packages come without it and the first start installs it (scenery_install.gd, ui/menu/scenery_screen.gd):
##   <root>/<id>/data/...      root: user://scenery, or the folder the player chose (user://scenery.cfg)
## <id> is a hash of the content (tools/package/scenery_pack.py). need.json, written into every package by
## make_release.sh, says which scenery this version uses: {id, count: files, bytes: unpacked, files: [{name, size, sha256,
## url}]}. A source checkout has no need.json and reads data/processed (core/paths.gd).

const NEED := "res://core/scenery/need.json"
const CFG := "user://scenery.cfg"
const FOLDER := "libresim-scenery"  # made inside a folder the player chooses

static var cfg_path := CFG  # tests point these two at scratch
static var need_path := NEED
static var _root := ""


static func need() -> Dictionary:
	if not FileAccess.file_exists(need_path):
		return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(need_path))
	return d if d is Dictionary and d.get("files") is Array and id_ok(str(d.get("id", ""))) else {}


static func id_ok(id: String) -> bool:
	return RegEx.create_from_string("^[0-9a-f]{16}$").search(id) != null


static func root() -> String:
	if _root == "":
		var cf := ConfigFile.new()
		_root = str(cf.get_value("scenery", "root", "")) if cf.load(cfg_path) == OK else ""
		if _root == "":
			_root = ProjectSettings.globalize_path("user://scenery")
	return _root


## Keep the scenery in a folder inside `dir` from now on. False when that folder cannot be made.
static func choose_root(dir: String) -> bool:
	var to := dir.path_join(FOLDER)
	if DirAccess.make_dir_recursive_absolute(to) != OK:
		return false
	var cf := ConfigFile.new()
	cf.set_value("scenery", "root", to)
	cf.save(cfg_path)
	_root = to
	return true


static func forget_root() -> void:  # read the file again (tests)
	_root = ""


static func folder(id: String) -> String:
	return root().path_join(id)


static func data_of(id: String) -> String:
	return folder(id).path_join("data")


static func installed(id: String) -> bool:
	return id_ok(id) and UpdateInstall.scenery_id(data_of(id).path_join("scenery.json")) == id


## Does this game have to install its scenery before anything else? Never in a source checkout, or where data/ is beside the program.
static func missing() -> bool:
	return not OS.has_feature("editor") and not FileAccess.file_exists(Paths.data("scenery.json")) and not need().is_empty()


## Bytes that must be free to unpack `unpacked` bytes with `download` still to come.
static func room_needed(unpacked: int, download: int) -> int:
	return download + int(unpacked * 1.05)


static func room_left() -> int:
	DirAccess.make_dir_recursive_absolute(root())
	var d := DirAccess.open(root())
	return d.get_space_left() if d != null else 0


## Unpacks checked archives (or the parts of one) into <root>/<id>; slow, for a worker thread. `list` gets a line per file
## (the progress). It is renamed into place at the end, so a half-unpacked scenery is never taken for a whole one.
static func unpack(files: Array, id: String, list := "") -> String:
	if not id_ok(id):
		return "The scenery could not be unpacked."
	var part := folder(id) + ".part"
	remove_tree(part)
	DirAccess.make_dir_recursive_absolute(part)
	var sh := UpdateStage.script("unpack.sh", root())
	if sh == "" or OS.execute("/bin/sh", PackedStringArray([sh, list, part] + files)) != 0:
		remove_tree(part)
		return "The scenery could not be unpacked."
	if UpdateInstall.scenery_id(part.path_join("data/scenery.json")) != id:
		remove_tree(part)
		return "The scenery is not complete."
	remove_tree(folder(id))
	return "" if DirAccess.rename_absolute(part, folder(id)) == OK else "The scenery could not be saved."


## Deletes the sceneries of other versions: called once a new version has started (core/update/updates.gd), so the version
## before it still has its own while an update may be taken back.
static func clean_others(id: String) -> void:
	if not installed(id):
		return
	for d in DirAccess.get_directories_at(root()):
		if d != id and (id_ok(d) or id_ok(d.trim_suffix(".part"))):
			remove_tree(root().path_join(d))


## Deletes a folder with everything in it. Only ever below user://updates or a scenery folder.
static func remove_tree(path: String) -> void:
	if not path.contains("/updates/") and not path.contains("scenery/"):
		return
	var d := DirAccess.open(path) if DirAccess.dir_exists_absolute(path) else null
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
