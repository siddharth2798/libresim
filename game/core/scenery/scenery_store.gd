class_name SceneryStore
extends RefCounted
## Where a packaged game keeps its scenery, region by region (scenery_regions.gd). GitHub takes files up to 2 GiB, and a
## new player should not wait for a coast they may never fly, so the packages come without it:
##   <root>/data/...              the installed regions together, as the game reads them (core/paths.gd)
##   <root>/packs/<region>.json   what is installed: {region, id, bytes, files: [paths below data/]}
##   <root>/staged/<region>/      an unpacked pack on its way in, or brought by an update for the next version
## root: user://scenery, or the folder the player chose (user://scenery.cfg). An id is a hash of the content
## (tools/package/scenery_pack.py). need.json, written into every package by make_release.sh, says which packs this version
## uses: {packs: [{region, id, count: files, bytes: unpacked, files: [{name, size, sha256, url}]}]}. A source checkout has no
## need.json: it reads data/processed and has every region. Everything here blocks; the slow parts run on worker threads.

const NEED := "res://core/scenery/need.json"
const CFG := "user://scenery.cfg"
const FOLDER := "libresim-scenery"  # made inside a folder the player chooses

static var cfg_path := CFG  # tests point these at scratch
static var need_path := NEED
static var _root := ""
static var _need := {}
static var _need_of := ""
static var _infos := {}


static func need() -> Dictionary:
	if _need_of != need_path:
		_need_of = need_path
		_need = {}
		if FileAccess.file_exists(need_path):
			var d = JSON.parse_string(FileAccess.get_file_as_string(need_path))
			if d is Dictionary and d.get("packs") is Array and d.packs.all(func(p): return id_ok(str(p.get("id", ""))) and str(p.get("region", "")) in SceneryRegions.ids()):
				_need = d
	return _need


static func pack(region: String) -> Dictionary:
	for p in need().get("packs", []):
		if p.region == region:
			return p
	return {}


## Is there a pack of this region for this version? An add-on region newer than the version's published scenery (Ladakh in
## a package built before its pack went up) has none: it is "not out yet", never downloaded.
static func out(region: String) -> bool:
	return not pack(region).is_empty()


static func download_bytes(region: String) -> int:
	return (pack(region).get("files", []) as Array).reduce(func(a, f): return a + int(f.size), 0)


static func id_ok(id: String) -> bool:
	return RegEx.create_from_string("^[0-9a-f]{16}$").search(id) != null


## Does this game install regions at all? Not in a source checkout, nor with a data/ folder beside the program.
static func managed() -> bool:
	return not need().is_empty()


# ---- folders ----

static func root() -> String:
	if _root == "":
		var cf := ConfigFile.new()
		_root = str(cf.get_value("scenery", "root", "")) if cf.load(cfg_path) == OK else ""
		if _root == "":
			_root = ProjectSettings.globalize_path("user://scenery")
	return _root


## Keep the scenery in a folder inside `dir` from now on (offered while nothing is installed). False when it cannot be made.
static func choose_root(dir: String) -> bool:
	var to := dir.path_join(FOLDER)
	if DirAccess.make_dir_recursive_absolute(to) != OK:
		return false
	keep("root", to)
	_root = to
	_infos = {}
	Paths.forget()
	return true


static func keep(key: String, value: Variant) -> void:
	var cf := ConfigFile.new()
	cf.load(cfg_path)
	cf.set_value("scenery", key, value)
	cf.save(cfg_path)


static func kept(key: String, fallback: Variant) -> Variant:
	var cf := ConfigFile.new()
	return cf.get_value("scenery", key, fallback) if cf.load(cfg_path) == OK else fallback


static func forget() -> void:  # read the files again (tests)
	_root = ""
	_need_of = ""
	_infos = {}


static func data_dir() -> String:
	return root().path_join("data")


static func _list_path(region: String) -> String:
	return root().path_join("packs").path_join(region + ".json")


static func _staged(region: String) -> String:
	return root().path_join("staged").path_join(region)


static func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	return d if d is Dictionary and d.get("files") is Array else {}


# ---- what is installed ----

static func installed_id(region: String) -> String:
	return str(_info(region).id)


## {id, bytes} of an installed pack (its list has thousands of lines: read once).
static func _info(region: String) -> Dictionary:
	if not _infos.has(region):
		var d := _read(_list_path(region))
		_infos[region] = {"id": str(d.get("id", "")), "bytes": int(d.get("bytes", 0))}
	return _infos[region]


## Is this region there, in the version this game needs? Always in a source checkout.
static func has(region: String) -> bool:
	return not managed() or (installed_id(region) == str(pack(region).get("id", "-")))


static func installed() -> Array:
	return SceneryRegions.ids().filter(has)


static func lacking(regions: Array) -> Array:
	return regions.filter(func(r): return not has(str(r)))


## {region: id} of everything installed, for the updater.
static func ids() -> Dictionary:
	var out := {}
	for r in SceneryRegions.ids():
		var id := installed_id(r)
		if id != "":
			out[r] = id
	return out


## Must this game install its first region before anything else?
static func missing() -> bool:
	return not OS.has_feature("editor") and managed() and not has(SceneryRegions.starter())


static func used_bytes() -> int:
	return SceneryRegions.ids().reduce(func(a, r): return a + int(_info(r).bytes), 0)


static func room_left() -> int:
	DirAccess.make_dir_recursive_absolute(root())
	var d := DirAccess.open(root())
	return d.get_space_left() if d != null else 0


## Bytes that must be free to install these regions, `have` of their downloads being there already.
static func room_needed(regions: Array, have := 0, with_download := true) -> int:
	var unpacked: int = regions.reduce(func(a, r): return a + int(pack(str(r)).get("bytes", 0)), 0)
	var archives: int = regions.reduce(func(a, r): return a + download_bytes(str(r)), 0)
	return int(unpacked * 1.05) + (maxi(archives - have, 0) if with_download else 0)


# ---- in and out ----

## Unpacks checked archives (or the parts of one) of `region` beside the installed scenery. "" or what went wrong. `list`
## gets a line per file (the progress).
static func stage(files: Array, region: String, id: String, list := "") -> String:
	if not id_ok(id) or not region in SceneryRegions.ids():
		return "The scenery could not be unpacked."
	var to := _staged(region)
	remove_tree(to)
	DirAccess.make_dir_recursive_absolute(to)
	var sh := UpdateStage.script("unpack.sh", root())
	if sh == "" or OS.execute("/bin/sh", PackedStringArray([sh, list, to] + files)) != 0:
		remove_tree(to)
		return "The scenery could not be unpacked."
	if str(_read(to.path_join("packs/%s.json" % region)).get("id", "")) != id:
		remove_tree(to)
		return "The scenery is not complete."
	return ""


## Moves a staged pack into place: files it replaces go, files the old pack had and this one has not go too. The region
## counts as not installed until the last file is in, and an interrupted move is finished at the next start (adopt).
static func merge(region: String) -> String:
	var from := _staged(region)
	var new := _read(from.path_join("packs/%s.json" % region))
	if new.is_empty():
		return "The scenery is not complete."
	var old := _read(_list_path(region))
	DirAccess.remove_absolute(_list_path(region))
	_infos = {}
	var wanted := {}
	var made := {}
	if not new.files.all(rel_ok):
		return "The scenery is not complete."
	for rel in new.files:
		wanted[rel] = true
		var src := from.path_join("data").path_join(rel)
		var dst := data_dir().path_join(rel)
		if not made.has(dst.get_base_dir()):
			made[dst.get_base_dir()] = true
			DirAccess.make_dir_recursive_absolute(dst.get_base_dir())
		if not FileAccess.file_exists(src):
			if FileAccess.file_exists(dst):  # moved before an interruption
				continue
			return "The scenery is not complete."
		if DirAccess.rename_absolute(src, dst) != OK:
			return "The scenery could not be saved."
	wanted.merge(_others(region))
	for rel in old.get("files", []):
		if not wanted.has(rel) and rel_ok(rel):
			DirAccess.remove_absolute(data_dir().path_join(str(rel)))
	DirAccess.make_dir_recursive_absolute(root().path_join("packs"))
	if DirAccess.rename_absolute(from.path_join("packs/%s.json" % region), _list_path(region)) != OK:
		return "The scenery could not be saved."
	_infos = {}
	remove_tree(from)
	return ""


## {path: true} of every file the other installed packs name. A later version may move a file to another pack (0.5.0 cut the
## packs by state): the pack that lost it must not delete it from the one that has it now.
static func _others(region: String) -> Dictionary:
	var out := {}
	for r in SceneryRegions.ids():
		if r != region:
			for rel in _read(_list_path(r)).get("files", []):
				out[rel] = true
	return out


## Staged packs of the version now running go in: an update brought them, or a move was interrupted. Others are deleted.
static func adopt() -> void:
	if not managed() or not DirAccess.dir_exists_absolute(root().path_join("staged")):
		return
	for region in DirAccess.get_directories_at(root().path_join("staged")):
		var id := str(_read(_staged(region).path_join("packs/%s.json" % region)).get("id", ""))
		if id != "" and id == str(pack(region).get("id", "")):
			merge(region)
		else:
			remove_tree(_staged(region))


static func remove(region: String) -> void:
	var d := _read(_list_path(region))
	DirAccess.remove_absolute(_list_path(region))
	_infos = {}
	var keep_ := _others(region)
	for rel in d.get("files", []):
		if rel_ok(rel) and not keep_.has(rel):
			DirAccess.remove_absolute(data_dir().path_join(str(rel)))


## A path a pack list may name: below data/, written with "/", never absolute and never climbing out of it.
static func rel_ok(rel: Variant) -> bool:
	if not rel is String or rel == "" or rel.begins_with("/") or rel.contains("\\") or rel.contains(":"):
		return false
	return not rel.split("/").has("..")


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
