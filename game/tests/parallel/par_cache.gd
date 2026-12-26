extends RefCounted
## The launcher's timings cache: <repo>/.cache/tests/timings.json (gitignored, this computer only). It holds what
## the last runs measured so the next run can start the longest jobs first and size the memory budget:
##   suites:     suite path -> ms the suite took in its worker (its load, every test but the parted ones)
##   parted:     "<suite path>::<test>" -> ms of all its parts together
##   tests:      "<suite path>::<test>" -> ms of one test of a suite that runs as one job per test (par_plan.gd SPLIT)
##   peaks:      suite path or parted key -> peak resident bytes of a worker that ran it (alone: the measured peak;
##               in a batch: the lowest batch peak seen, an upper bound)
##   startup_ms: what starting one worker costs (Godot, autoloads, the runner) beyond its suites
## A checkout without its own file (a new worktree) starts from shared(), the last run of any checkout: without timings
## every suite runs in its own process, which took 230 s for the quick suites alone.
## A new value is averaged with the old one; a missing file or entry just means the defaults (par_plan.gd).

const VERSION := 1


static func shared() -> String:
	return OS.get_cache_dir().path_join("libresim-tests/timings.json")


static func dir() -> String:
	return ProjectSettings.globalize_path("res://").path_join("../.cache/tests").simplify_path()


static func file() -> String:
	return dir().path_join("timings.json")


static func empty() -> Dictionary:
	return {"version": VERSION, "suites": {}, "parted": {}, "tests": {}, "peaks": {}, "startup_ms": 0}


static func read(path: String = "") -> Dictionary:
	var d = _load(path if path != "" else file())
	if d == null and path == "":
		d = _load(shared())
	if d == null:
		return empty()
	for k in ["suites", "parted", "tests", "peaks"]:
		if not d.get(k) is Dictionary:
			d[k] = {}
	return d


## The file's table, or null when it is missing, cut short or of another version.
static func _load(p: String) -> Variant:
	var json := JSON.new()
	if not FileAccess.file_exists(p) or json.parse(FileAccess.get_file_as_string(p)) != OK:
		return null
	return json.data if json.data is Dictionary and int(json.data.get("version", 0)) == VERSION else null


## Through a second file, so that a run stopped halfway leaves the old one whole.
static func write(d: Dictionary, path: String = "") -> void:
	var p := path if path != "" else file()
	DirAccess.make_dir_recursive_absolute(p.get_base_dir())
	var part := "%s.%d" % [p, OS.get_process_id()]
	var f := FileAccess.open(part, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(d, " ", false))
		f.close()
		DirAccess.rename_absolute(part, p)


## Folds one measurement into the cache entry: the mean of the old and the new value (the new one when none).
static func blend(table: Dictionary, key: String, value: int) -> void:
	var old := int(table.get(key, 0))
	table[key] = value if old <= 0 else (old + value) / 2


## A higher peak counts at once, a lower one halves the gap: memory matters more when it is underrated.
static func blend_peak(table: Dictionary, key: String, value: int) -> void:
	var old := int(table.get(key, 0))
	table[key] = value if old <= 0 else maxi(value, (old + value) / 2)


## Deletes a folder and everything in it (the launcher's own homes and logs under .cache/tests only).
static func wipe(p: String) -> void:
	var d := DirAccess.open(p)
	if d == null:
		return
	d.include_hidden = true
	for f in d.get_files():
		d.remove(f)
	for sub in d.get_directories():
		wipe(p.path_join(sub))
	DirAccess.remove_absolute(p)
