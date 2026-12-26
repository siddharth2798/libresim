extends RefCounted
## What decides whether, when and how much the parallel launcher runs (tests/parallel/): the queue between checkouts, the
## skip of code that already passed, the slow suites a --changed run leaves out, and one job per test for SPLIT suites.

const Plan := preload("res://tests/parallel/par_plan.gd")
const Cache := preload("res://tests/parallel/par_cache.gd")
const Learn := preload("res://tests/parallel/par_learn.gd")
const Queue := preload("res://tests/parallel/par_queue.gd")
const Passed := preload("res://tests/parallel/par_passed.gd")
const Changed := preload("res://tests/parallel/par_changed.gd")
const Slow := preload("res://tests/parallel/slow_suites.gd")
const Runner := preload("res://tests/run_tests.gd")
const E2E := "res://tests/test_flight_log_e2e.gd"

var _dir := "user://test_run_gate"


func teardown() -> void:
	if DirAccess.dir_exists_absolute(_dir):
		Cache.wipe(_dir)  # hidden files too: a .git left behind would fail the next run in the same user folder


func _run(name: String) -> RefCounted:
	var q := Queue.new()
	q.dir = _dir.path_join("queue")
	DirAccess.make_dir_recursive_absolute(q.dir)
	q.mine = name
	q.beat(0)
	return q


func test_flights_of_the_log_suite_run_side_by_side() -> String:
	var listing := [{"path": "a.gd", "test": "test_a", "nargs": 0}]
	for t in 4:
		listing.append({"path": E2E, "test": "test_%d" % t, "nargs": 0})
	var cache := Cache.empty()
	cache.suites = {"a.gd": 1000, E2E: 400000}
	cache.tests = {E2E + "::test_0": 90000}
	cache.startup_ms = 1000
	var jobs := Plan.build(listing, cache, 8).filter(func(j): return j.suites == [E2E])
	if jobs.size() != 4 or jobs.any(func(j): return j.expect.size() != 1 or not j.get("split", false) or not "--test=" + str(j.expect[0]).get_slice("::", 1) in j.args):
		return "four tests must be four jobs of one test: %s" % [jobs.map(func(j): return j.args)]
	if jobs.filter(func(j): return j.est == 91000.0).size() != 1 or jobs.filter(func(j): return j.est == 101000.0).size() != 3:
		return "a measured test uses its own time, the others a share of the suite: %s" % [jobs.map(func(j): return j.est)]
	if jobs.any(func(j): return j.peak < int(Plan.SPLIT[E2E])):
		return "the child Godot's memory is not in the budget"
	return ""


## One test's time must not be taken for the whole suite's.
func test_a_split_job_is_learnt_per_test() -> String:
	var cache := Cache.empty()
	cache.suites[E2E] = 400000
	var job := {"key": E2E + "::test_x", "split": true, "part": {}}
	Learn.fold(cache, [{"job": job, "timed_out": false, "ms": 81000, "peak": 5, "parsed": {"summary": "1/1 passed", "suite_ms": {E2E: 80000}, "results": {}}}], {})
	if cache.tests.get(E2E + "::test_x") != 80000 or cache.suites[E2E] != 400000 or cache.startup_ms != 1000:
		return "learnt %s" % [cache]
	return ""


## A missing own file falls back to the shared one only when no path is asked for.
func test_a_new_checkout_starts_from_the_shared_timings() -> String:
	var p := _dir.path_join("t.json")
	if not Cache.read(p).suites.is_empty():
		return "a missing file must read as empty"
	var c := Cache.empty()
	DirAccess.make_dir_recursive_absolute(_dir)
	var cut := FileAccess.open(p, FileAccess.WRITE)
	cut.store_string("{\"version\": 1, \"sui")
	cut.close()
	if not Cache.read(p).suites.is_empty():
		return "a file cut short must read as empty"
	c.suites["a.gd"] = 5
	c.tests["a.gd::test_a"] = 3
	Cache.write(c, p)
	var back := Cache.read(p)
	if int(back.suites.get("a.gd", 0)) != 5 or int(back.tests.get("a.gd::test_a", 0)) != 3:
		return "read back %s" % [back]
	return "" if Cache.shared() != Cache.file() and Cache.shared().get_file() == "timings.json" else "shared %s" % Cache.shared()


func test_the_oldest_run_goes_first() -> String:
	var pid := OS.get_process_id()
	var first := _run("0000000000000001_%d" % pid)
	var second := _run("0000000000000002_%d" % pid)
	first._root = "/one"
	first.beat(Queue.BEAT_MS)
	if first.ahead(0) != "" or second.ahead(0) != "/one":
		return "first waits for '%s', second for '%s'" % [first.ahead(0), second.ahead(0)]
	first.leave()
	return "" if second.ahead(1000) == "" else "still waiting after the first one left"


func test_a_dead_or_frozen_run_holds_nobody_up() -> String:
	var frozen := _run("0000000000000001_%d" % OS.get_process_id())
	var next := _run("0000000000000002_%d" % OS.get_process_id())
	if next.ahead(0) == "" or next.ahead(Queue.STALE_MS) == "":
		return "a run that was just seen must be waited for"
	frozen.beat(Queue.STALE_MS)
	if next.ahead(Queue.STALE_MS + 1) == "" or next.ahead(Queue.STALE_MS * 2) == "":
		return "a sign of life must start the count again"
	if next.ahead(Queue.STALE_MS * 2 + 2) != "":
		return "a frozen run is waited for longer than STALE_MS"
	_run("0000000000000000_%d" % OS.get_process_id())
	_run("0000000000000001_%d" % OS.get_process_id())
	if next.ahead(100) == "" or next.ahead(Queue.STALE_MS + 101) != "":
		return "two dead runs must go stale together, not one after the other"
	if OS.get_name() != "Windows":
		_run("0000000000000001_99999999")
		if next.ahead(0) != "":
			return "a run whose process is gone is waited for"
	return ""


func test_only_big_runs_queue() -> String:
	var old := OS.get_environment("TEST_QUEUE")
	OS.set_environment("TEST_QUEUE", "")
	var got := [Queue.needed(false, 0, 10), Queue.needed(false, 8, 10), Queue.needed(false, 5, 10), Queue.needed(true, 0, 10)]
	OS.set_environment("TEST_QUEUE", "0")
	got.append(Queue.needed(false, 0, 10))
	OS.set_environment("TEST_QUEUE", old)
	return "" if got == [true, true, false, false, false] else "full, 8 jobs, 5 jobs, picked, TEST_QUEUE=0: %s" % [got]


func test_a_pass_is_found_by_its_own_fingerprint_only() -> String:
	var old := OS.get_environment("TEST_FORCE")
	var p := _dir.path_join("passed.json")
	OS.set_environment("TEST_FORCE", "")
	Passed.record("k1", {"tests": 7}, p)
	Passed.record("", {"tests": 8}, p)
	var err := ""
	if int(Passed.find("k1", p).get("tests", 0)) != 7 or not Passed.find("k2", p).is_empty() or not Passed.find("", p).is_empty():
		err = "found %s / %s / %s" % [Passed.find("k1", p), Passed.find("k2", p), Passed.find("", p)]
	OS.set_environment("TEST_FORCE", "1")
	if err == "" and not Passed.find("k1", p).is_empty():
		err = "TEST_FORCE=1 must run again"
	OS.set_environment("TEST_FORCE", "")
	Passed.record("bad", {"tests": 1}, p)
	Passed.forget("bad", p)
	if err == "" and (not Passed.find("bad", p).is_empty() or Passed.find("k1", p).is_empty()):
		err = "a failed run must take back its own earlier pass, and only that"
	OS.set_environment("TEST_FORCE", old)
	for i in Passed.KEEP:
		Passed.record("n%d" % i, {}, p)
	var left := Passed._read(p)
	if err == "" and (left.size() != Passed.KEEP or left.has("k1")):
		err = "%d kept, the oldest must go first" % left.size()
	return err


func test_only_documents_no_test_reads_are_outside_the_fingerprint() -> String:
	var ln := func(p): return "100644 abc 0\t" + p
	var kept := Passed.code_lines(["game/core/props.gd", "docs/USAGE.md", "docs/LICENSING.md", "CREDITS.md", "CLAUDE.md", "data",
		"tools/.venv", "tools/road_raster.py", "game/aircraft/c172/sounds/SOURCES.md"].map(ln))
	var want := ["game/core/props.gd", "docs/LICENSING.md", "CREDITS.md", "tools/road_raster.py", "game/aircraft/c172/sounds/SOURCES.md"].map(ln)
	return "" if kept == want else "kept %s" % [kept]


## A real repository: every edit, a new file, a deletion and the data change the fingerprint; a document does not, and
## the user's own index is left alone.
func test_the_fingerprint_follows_code_and_data() -> String:
	Changed.forget_hook()  # first: with a hook's GIT_DIR the commits below would land on the user's branch
	var root := ProjectSettings.globalize_path(_dir.path_join("repo"))
	var put := func(p, text):
		DirAccess.make_dir_recursive_absolute(root.path_join(p).get_base_dir())
		var f := FileAccess.open(root.path_join(p), FileAccess.WRITE)
		f.store_string(text)
		f.close()
	put.call("game/a.gd", "1")
	put.call("game/b.gd", "1")
	put.call("docs/x.md", "1")
	put.call("data/processed/t/h.bin", "1")
	put.call(".gitignore", "data/\n")
	if Changed.git(root, ["init", "-q"], true).is_empty() or not DirAccess.dir_exists_absolute(root.path_join(".git")):
		return "no repository of its own"
	for args in [["add", "-A"], ["-c", "user.name=t", "-c", "user.email=t@t", "commit", "-qm", "x"]]:
		if Changed.git(root, args, true).is_empty():
			return "git %s failed" % [args]
	var fp := func(): return Passed.fingerprint(root, root.path_join("data/tmp"))
	var last: String = fp.call()
	if last == "" or last != fp.call():
		return "no stable fingerprint: '%s'" % last
	put.call("docs/x.md", "2")
	if fp.call() != last:
		return "a document changed it"
	var steps := {"an edit": func(): put.call("game/a.gd", "2"), "a new file": func(): put.call("game/c.gd", "1"),
		"a deletion": func(): DirAccess.remove_absolute(root.path_join("game/b.gd")), "the data": func(): put.call("data/processed/t/h.bin", "22")}
	for what in steps:
		steps[what].call()
		var now: String = fp.call()
		if now == last or now == "":
			return "%s did not change it" % what
		last = now
	OS.set_environment("FREESIM_DATA", "/elsewhere")
	var other: String = fp.call()
	OS.unset_environment("FREESIM_DATA")
	if other != "":
		return "a run on other data must not count for data/processed"
	if Changed.git(root, ["diff", "--cached", "--name-only"], true) != [""]:
		return "the user's index was changed"
	var files = Changed.files(root, "HEAD")
	files.sort()
	if files != ["docs/x.md", "game/a.gd", "game/b.gd", "game/c.gd"]:
		return "changed files %s" % [files]
	if Changed.git(root, ["mv", ".gitignore", "ignore.txt"], true).is_empty() or not ".gitignore" in Changed.files(root, "HEAD"):
		return "a renamed file must count with its old name too"
	return "" if Changed.files(root, "no-such-branch") == null else "an unknown base must not read as no change"


func test_a_hook_cannot_point_the_tests_at_the_users_repository() -> String:
	OS.set_environment("GIT_DIR", "/nowhere/.git")
	OS.set_environment("GIT_INDEX_FILE", "/nowhere/index")
	Changed.forget_hook()
	return "" if not OS.has_environment("GIT_DIR") and not OS.has_environment("GIT_INDEX_FILE") else "still set"


func test_slow_suites_run_when_a_changed_file_can_affect_them() -> String:
	var every := Slow.SUITES.size()
	var left := func(files): return Changed.untouched(files)
	if left.call([]).size() != every or left.call(["docs/USAGE.md", "game/ui/menu/home.gd", "game/tests/run_tests.gd"]).has(E2E):
		return "nothing changed leaves all slow suites out, a menu file brings the whole flights back"
	for p in ["game/fdm/fdm.gd", "game/core/props.gd", "game/systems/electrical.gd", "game/project.godot"]:
		if not left.call([p]).is_empty():
			return "%s must bring every slow suite back, not without %s" % [p, left.call([p])]
	var c208: Array = left.call(["game/aircraft/c208/aero.json"])
	if c208.has("res://tests/test_c208_stalls.gd") or not c208.has("res://tests/test_autoland_wind.gd"):
		return "the Caravan's data affects the Caravan's suites only: left out %s" % [c208]
	var paint: Array = left.call(["game/aircraft/common/livery.gd"])
	if paint.has(E2E) or not paint.has("res://tests/test_fdm_cards.gd"):
		return "paint affects the suites with the whole flight scene only: left out %s" % [paint]
	for look in ["game/aircraft/common/livery.gd", "game/aircraft/a320/models/exterior.glb"]:
		if left.call([look]).has("res://tests/test_tyre_contact.gd"):
			return "test_tyre_contact builds the models: %s" % look
	var jet: Array = left.call(["game/systems/autoflight_land.gd"])
	if jet.has("res://tests/test_autoland_wind.gd") or not jet.has("res://tests/test_c208_stalls.gd"):
		return "the A320's autopilot does not fly the Caravan: left out %s" % [jet]
	for shared in ["game/systems/autoflight_inputs.gd", "game/instruments/adirs.gd", "game/world/height_grid.gd"]:
		if left.call([shared]).has("res://tests/test_c208_autopilot_nav.gd"):
			return "the Caravan's autopilot uses %s too" % shared
	var own: Array = left.call(["game/tests/test_autoland_wind.gd"])
	if own.has("res://tests/test_autoland_wind.gd") or own.size() != every - 1:
		return "a changed suite must run itself: left out %d of %d" % [own.size(), every]
	return ""


func test_the_slow_list_names_real_suites() -> String:
	var gone := (Slow.SUITES.keys() + Plan.SPLIT.keys()).filter(func(s): return not s in Runner.SUITES)
	return "" if gone.is_empty() else "not suites of run_tests.gd: %s" % [gone]


## Every script a slow suite names (by path or class), and every one its rigs name, must bring that suite back.
func test_the_slow_list_covers_what_the_suites_use() -> String:
	var classes := {}
	for c in ProjectSettings.get_global_class_list():
		classes[str(c["class"])] = str(c.path)
	var bad := {}
	for suite in Slow.SUITES:
		var seen := {suite: true}
		var todo := [suite]
		while not todo.is_empty():
			for p in _names(todo.pop_back(), classes):
				if seen.has(p):
					continue
				seen[p] = true
				if p.ends_with("/aircraft_model.gd") and not Changed.affects("game/aircraft/c172/models/exterior.glb", suite):
					bad["%s builds models but does not list them" % suite.get_file()] = true
				if not Changed.affects(p.replace("res://", "game/"), suite):
					bad["%s does not list %s" % [suite.get_file(), p.trim_prefix("res://")]] = true
				if p.begins_with("res://tests/"):
					todo.append(p)
	return "" if bad.is_empty() else "%d: %s" % [bad.size(), "; ".join(bad.keys())]


func _names(path: String, classes: Dictionary) -> Array:
	var out := []
	var code := ""
	for ln in FileAccess.get_file_as_string(path).split("\n"):
		code += ln.get_slice("#", 0) + "\n"
	for m in RegEx.create_from_string("res://[\\w/.-]+\\.(gd|tscn|json|gdshader|gdshaderinc|glb)").search_all(code):
		out.append(m.get_string())
	for m in RegEx.create_from_string("\\b[A-Z]\\w+\\b").search_all(code):
		if classes.has(m.get_string()):
			out.append(classes[m.get_string()])
	return out.filter(func(p): return ResourceLoader.exists(p) or FileAccess.file_exists(p))
