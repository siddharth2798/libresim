extends RefCounted
## One big test run at a time on this computer, whichever checkout or worktree it was started in: two runs that each size
## themselves for the whole machine take far longer than one after the other (tests/parallel/run_parallel.gd).
## Every waiting or running run keeps a ticket file in shared_dir()/queue, named by its start time, so the oldest goes
## first. Its owner rewrites it every BEAT_MS. A ticket whose process is gone, or that has not changed for STALE_MS of the
## waiting run's own time (a frozen run, or a crash on Windows), no longer holds anybody up.
## Runs that do not queue: picked suites (--suite= / --file=), TEST_JOBS of at most half the cores, TEST_QUEUE=0.

const BEAT_MS := 2000
const STALE_MS := 30000

var dir := shared_dir().path_join("queue")
var mine := ""
var _root := ""
var _beats := 0
var _next_beat := 0
var _seen := {}  # ticket -> {"text", "at"}: what it said and when that last changed


## Shared by every checkout of this user (the queue and the list of passed trees, par_passed.gd).
static func shared_dir() -> String:
	return OS.get_cache_dir().path_join("libresim-tests")


static func needed(picked: bool, override: int, cores: int) -> bool:
	return not picked and OS.get_environment("TEST_QUEUE") != "0" and (override <= 0 or override * 2 > cores)


func join(root: String, now: int) -> void:
	_root = root
	DirAccess.make_dir_recursive_absolute(dir)
	mine = "%016d_%d" % [int(Time.get_unix_time_from_system() * 1000.0), OS.get_process_id()]
	beat(now)


## Call often: rewrites the ticket when it is due.
func beat(now: int) -> void:
	if mine == "" or now < _next_beat:
		return
	_next_beat = now + BEAT_MS
	_beats += 1
	var f := FileAccess.open(dir.path_join(mine), FileAccess.WRITE)
	if f != null:
		f.store_string("%d %s" % [_beats, _root])


## The checkout of the run this one waits for, "" when it is this run's turn.
func ahead(now: int) -> String:
	var names := Array(DirAccess.get_files_at(dir)).filter(func(n): return n < mine)
	names.sort()
	var first := ""
	for n in names:  # all of them, so that several dead ones go stale together
		var text := FileAccess.get_file_as_string(dir.path_join(n))
		if not _seen.has(n) or _seen[n].text != text:
			_seen[n] = {"text": text, "at": now}
		if _gone(int(str(n).get_slice("_", 1))) or now - int(_seen[n].at) > STALE_MS:
			DirAccess.remove_absolute(dir.path_join(n))
			continue
		var where := text.substr(text.find(" ") + 1)
		if first == "":
			first = where if where != "" else "another checkout"  # "" would mean: no run ahead
	return first


func leave() -> void:
	if mine != "":
		DirAccess.remove_absolute(dir.path_join(mine))
		mine = ""


## True when the process is certainly gone (kill -0 answers 1). Where that cannot be asked, as on Windows, a dead ticket
## goes stale instead.
static func _gone(pid: int) -> bool:
	return pid <= 0 or (OS.get_name() != "Windows" and OS.execute("kill", ["-0", str(pid)], [], true) == 1)
