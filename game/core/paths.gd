class_name Paths
## Locations of processed data. During development the data lives next to the project (libresim/data/processed). A packaged
## game keeps its scenery in the player's data folder, installed on the first start (core/scenery/scenery_store.gd); a
## data/ folder beside the program wins, for hand-made builds.

static var _packaged := ""  # the packaged game's data folder, once it is there


static func data_dir() -> String:
	var env := OS.get_environment("FREESIM_DATA")  # custom installs
	if env != "":
		return env
	if OS.has_feature("editor"):
		return ProjectSettings.globalize_path("res://").path_join("../data/processed").simplify_path()
	if _packaged != "":
		return _packaged
	var beside := docs_dir().path_join("data")
	var found := beside if DirAccess.dir_exists_absolute(beside) else SceneryStore.data_of(str(SceneryStore.need().get("id", "none")))
	if FileAccess.file_exists(found.path_join("scenery.json")):
		_packaged = found
	return found


## Folder holding CREDITS.md / LICENSE in a release (repo root during development).
static func docs_dir() -> String:
	if OS.has_feature("editor"):
		return ProjectSettings.globalize_path("res://").path_join("..").simplify_path()
	var exe_dir := OS.get_executable_path().get_base_dir()
	if OS.has_feature("macos"):
		return exe_dir.path_join("../Resources").simplify_path()
	return exe_dir


static func data(rel: String) -> String:
	return data_dir().path_join(rel)


static func load_json(rel: String) -> Variant:
	var f := FileAccess.open(data(rel), FileAccess.READ)
	if f == null:
		push_error("missing data file: " + data(rel))
		return null
	return JSON.parse_string(f.get_as_text())


static func load_res_json(path: String) -> Variant:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("missing file: " + path)
		return null
	return JSON.parse_string(f.get_as_text())
