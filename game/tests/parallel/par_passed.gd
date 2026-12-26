extends RefCounted
## Skips a full run when exactly the same code and data already passed one on this computer, in any checkout: a merge
## often gives the files of the branch that was just tested (tests/parallel/run_parallel.gd). TEST_FORCE=1 runs anyway.
## fingerprint(): a hash of every file git would commit as it stands now (changed and new files too, without the
## documents no test reads), the loader films and other ignored files under game/ (override.cfg), data/processed (path,
## size, time), the Godot version, the system and TEST_SKIP_DATA. "" when git cannot tell or FREESIM_DATA
## points the game at other data: then nothing is skipped or recorded.
## The launcher takes it before and after a run and records a pass only when both agree, so a run during a rebuild
## of the data, or during an edit, proves nothing.

const Queue := preload("res://tests/parallel/par_queue.gd")
const Changed := preload("res://tests/parallel/par_changed.gd")
const Cache := preload("res://tests/parallel/par_cache.gd")
const KEEP := 50
const LOCAL := ["data", "tools/.venv"]  # links in a worktree, folders in the main checkout
const FILMS := "game/ui/loader"  # a downloaded asset: a copy in one checkout, a link in another, so compared by content


static func file() -> String:
	return Queue.shared_dir().path_join("passed.json")


## May this file differ without a new run? Only documents, and not the ones the tests read.
static func is_document(path: String) -> bool:
	return (path.begins_with("docs/") and path != "docs/LICENSING.md") or path in ["CLAUDE.md", "PLAN.md", "README.md"]


static func fingerprint(root: String, scratch: String) -> String:
	if OS.get_environment("FREESIM_DATA") != "":
		return ""
	var index := scratch.path_join("index_%d" % OS.get_process_id())
	var own := Changed.git(root, ["rev-parse", "--path-format=absolute", "--git-path", "index"])
	DirAccess.make_dir_recursive_absolute(scratch)
	if own.is_empty() or DirAccess.copy_absolute(own[0], index) != OK:
		return ""
	var old := OS.get_environment("GIT_INDEX_FILE")
	OS.set_environment("GIT_INDEX_FILE", index)  # a copy: the real index stays as the user left it
	var staged := Changed.git(root, ["add", "-A", "."], true)  # first: the next line fails on a deleted file
	var read := Changed.git(root, ["add", "--renormalize", "."], true)  # reads every file: time stamps can miss a quick edit
	var listed := Changed.git(root, ["ls-files", "-s"])
	var ignored := Changed.git(root, ["ls-files", "-o", "-i", "--exclude-standard", "game"], true)
	if old == "":
		OS.unset_environment("GIT_INDEX_FILE")
	else:
		OS.set_environment("GIT_INDEX_FILE", old)
	DirAccess.remove_absolute(index)
	if read.is_empty() or staged.is_empty() or listed.is_empty() or ignored.is_empty():
		return ""
	var lines := code_lines(listed)
	for p in ignored:
		if p != "" and not str(p).begins_with("game/.godot/") and not str(p).begins_with(FILMS):
			lines.append("%s %s" % [FileAccess.get_md5(root.path_join(p)), p])
	_walk(root, "data/processed", lines, false)
	_walk(root, FILMS, lines, true)
	lines.append_array([Engine.get_version_info().string, OS.get_name(), "skip data " + OS.get_environment("TEST_SKIP_DATA")])
	return "\n".join(lines).sha256_text()


## The lines of `git ls-files -s` ("<mode> <hash> <stage>\t<path>") that count.
static func code_lines(listed: Array) -> Array:
	return listed.filter(func(ln):
		var path := str(ln).get_slice("\t", 1)
		return not path in LOCAL and not is_document(path) and not path.begins_with(FILMS))


static func _walk(root: String, dir: String, lines: Array, content: bool) -> void:
	var full := root.path_join(dir)
	if not DirAccess.dir_exists_absolute(full):
		return
	for f in DirAccess.get_files_at(full):
		var p := full.path_join(f)
		lines.append("%s/%s %s" % [dir, f, FileAccess.get_md5(p) if content else "%d %d" % [FileAccess.get_size(p), FileAccess.get_modified_time(p)]])
	for d in DirAccess.get_directories_at(full):
		_walk(root, dir.path_join(d), lines, content)


## {"when", "where", "tests", "seconds"} of the run that passed with this fingerprint, {} when none did.
static func find(key: String, path: String = "") -> Dictionary:
	if key == "" or OS.get_environment("TEST_FORCE") == "1":
		return {}
	return _read(path).get(key, {})


static func record(key: String, entry: Dictionary, path: String = "") -> void:
	if key == "":
		return
	var all := _read(path)
	all.erase(key)
	all[key] = entry  # dictionaries keep their order: the oldest is first
	while all.size() > KEEP:
		all.erase(all.keys()[0])
	_write(all, path)


static func _write(all: Dictionary, path: String) -> void:
	var p := path if path != "" else file()
	Cache.write(all, p)


## A run of this code failed: an earlier pass (a test that fails now and then) must not skip the next one.
static func forget(key: String, path: String = "") -> void:
	var all := _read(path)
	if all.erase(key):
		_write(all, path)


static func _read(path: String) -> Dictionary:
	var p := path if path != "" else file()
	var d = JSON.parse_string(FileAccess.get_file_as_string(p)) if FileAccess.file_exists(p) else null
	return d if d is Dictionary else {}
