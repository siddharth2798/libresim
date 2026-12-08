class_name FlightLog
extends RefCounted
## The files of one flight log (docs/USAGE.md "Flight log"), named <stem>.<kind> in one folder (user://flightlogs):
##   .csv            the samples (flight_log_sampler.gd): a header line, a "# units:" line, then numeric rows
##   .events.jsonl   one compact JSON object per line {"t", "type", ...} (flight_logger.gd emit)
##   .header.json    setup, resolved challenge values, graphics, version, column legend (flight_log_header.gd)
##   .summary.json / .summary.md   the digest, written when the flight ends (flight_log_digest.gd); never compressed
##   .log.gz         at the end of the flight the csv, events and header are gzipped into this one file (sections "#file <name>") and removed
## plus latest.summary.md and latest.stem (the newest digest and the name of the newest flight).
## Cost: the main thread only appends floats (rows) and small dictionaries (events) to in-memory buffers. Every FLUSH_S seconds, or
## when FLUSH_BYTES are waiting, the buffers are swapped out and a WorkerThreadPool task formats and writes them to the files kept
## open; while that task still runs the buffers keep growing up to BUF_CAP_BYTES, then the OLDEST rows are dropped (dropped_rows,
## never events). A flight stops writing rows at MAX_FILE_BYTES (only the heartbeat goes on; over_cap()).
## Retention: the newest KEEP flights and MAX_BYTES in all (rotate()). No log is started with under MIN_FREE_BYTES free.
## Pure file handling: it reads nothing from the game.

const DIR := "user://flightlogs"
const KEEP := 10
const MAX_BYTES := 5 * 1024 * 1024
const MAX_FILE_BYTES := 2 * 1024 * 1024
const MIN_FREE_BYTES := 100 * 1024 * 1024
const BUF_CAP_BYTES := 256 * 1024
const FLUSH_S := 10.0
const FLUSH_BYTES := 64 * 1024
const KINDS := ["csv", "events.jsonl", "header.json", "log.gz", "summary.json", "summary.md"]
const PLAIN := ["header.json", "csv", "events.jsonl"]  # the order of the sections in the .log.gz

var dir := ""
var stem := ""
var flushes := 0  # write tasks started (tests count them)
var writer_thread := -1  # id of the thread that ran the last write task
var bytes := 0  # csv and events written so far
var dropped_rows := 0
var rows := PackedFloat32Array()  # row after row, FlightLogSampler.COLS.size() floats each
var events: Array = []  # dictionaries, formatted by the write task
var _prev := PackedStringArray()  # the last row's cells (the write task's blank-if-unchanged compare)
var _chain_broken := false
var _csv_f: FileAccess
var _ev_f: FileAccess
var _since := 0.0
var _task := -1
var _gz_task := -1


## Folder and stem name of a flight: 2026-12-08_1432_a320_xwind_pune (date, time, aircraft, challenge / lesson id or "free").
static func stem_for(dt: Dictionary, aircraft: String, id: String) -> String:
	var parts := ["%04d-%02d-%02d_%02d%02d" % [dt.year, dt.month, dt.day, dt.hour, dt.minute], aircraft, id if id != "" else "free"]
	return "_".join(parts.map(func(p): return _clean(str(p))))


static func _clean(s: String) -> String:
	var out := ""
	for ch in s.to_lower():
		out += ch if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9") or ch == "_" or ch == "-" else "-"
	return out


## Enough room on the disk holding `folder` (DirAccess.get_space_left; true when the platform cannot say).
static func has_space(folder: String, need := MIN_FREE_BYTES) -> bool:
	var d := DirAccess.open(folder if DirAccess.dir_exists_absolute(folder) else folder.get_base_dir())
	if d == null:
		return true
	var free := d.get_space_left()
	return free <= 0 or free >= need  # 0 = unknown


## Make the folder, write the two header lines of the csv and keep the csv and events open; a stem that exists gets -2, -3 ...
func open(folder: String, wanted_stem: String, csv_head: String) -> bool:
	if DirAccess.make_dir_recursive_absolute(folder) != OK and not DirAccess.dir_exists_absolute(folder):
		return false
	dir = folder
	stem = wanted_stem
	var n := 2
	while FileAccess.file_exists(path("csv")) or FileAccess.file_exists(path("log.gz")):
		stem = "%s-%d" % [wanted_stem, n]
		n += 1
	_csv_f = FileAccess.open(path("csv"), FileAccess.WRITE)
	_ev_f = FileAccess.open(path("events.jsonl"), FileAccess.WRITE)
	if _csv_f == null or _ev_f == null:
		return false
	_csv_f.store_string(csv_head)
	_csv_f.flush()
	return true


func path(kind: String) -> String:
	return dir.path_join(stem + "." + kind)


func is_open() -> bool:
	return _csv_f != null


## True once this flight's files are at MAX_FILE_BYTES: only heartbeat rows and events go on.
func over_cap() -> bool:
	return bytes >= MAX_FILE_BYTES


## Append one row (`cols` floats).
func add_row(vals: PackedFloat32Array) -> void:
	rows.append_array(vals)
	if rows.size() * 4 > BUF_CAP_BYTES:  # the worker is behind: drop the oldest quarter of the rows
		var n := vals.size()
		@warning_ignore("integer_division")
		var drop := rows.size() / n / 4
		dropped_rows += drop
		_chain_broken = true
		rows = rows.slice(drop * n)


func add_event(d: Dictionary) -> void:
	events.append(d)


## Feed the logger time; starts a write task when FLUSH_S has passed or FLUSH_BYTES wait.
func tick(dt: float) -> void:
	_since += dt
	if _since >= FLUSH_S or pending_bytes() >= FLUSH_BYTES:
		flush()


## Rough size of what waits in the buffers once written as text.
func pending_bytes() -> int:
	return rows.size() * 20 + events.size() * 110


## Hand the buffers to a write task (one at a time; if the last one still runs they keep growing).
func flush() -> void:
	if not _reap(false) or (rows.is_empty() and events.is_empty()):
		return
	_since = 0.0
	var r := rows
	var e := events
	rows = PackedFloat32Array()
	events = []
	flushes += 1
	_task = WorkerThreadPool.add_task(_write_job.bind(r, e), false, "flight log write")


## True when no write task is running (a finished one is collected).
func _reap(wait: bool) -> bool:
	if _task >= 0:
		if not wait and not WorkerThreadPool.is_task_completed(_task):
			return false
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
	return true


func _write_job(r: PackedFloat32Array, e: Array) -> void:  # runs on a worker thread
	writer_thread = OS.get_thread_caller_id()
	if _csv_f != null and not r.is_empty():
		if _chain_broken:  # rows were dropped: the next one is written in full
			_chain_broken = false
			_prev.clear()
		var text := FlightLogSampler.csv_text(r, _prev)
		bytes += text.length()
		_csv_f.store_string(text)
		_csv_f.flush()
	if _ev_f != null and not e.is_empty():
		var lines := PackedStringArray()
		for d in e:
			lines.append(JSON.stringify(d, "", false))  # compact, keys in the order they were added (t and type first)
		var text := "\n".join(lines) + "\n"
		bytes += text.length()
		_ev_f.store_string(text)
		_ev_f.flush()


## A small file written at once (the header, the digest).
func write_text(kind: String, text: String) -> void:
	var f := FileAccess.open(path(kind), FileAccess.WRITE)
	if f:
		f.store_string(text)


## End of the flight: the last write (waited for), the files closed, the digest copied to latest.*, and the csv, events and header
## gzipped into <stem>.log.gz by a low-priority task (`wait` it: the game is quitting). Buffers are freed.
func close(summary_md := "", wait := false) -> void:
	_reap(true)
	flush()
	_reap(true)
	_csv_f = null
	_ev_f = null
	rows = PackedFloat32Array()
	events = []
	if summary_md != "":
		_put(dir.path_join("latest.summary.md"), summary_md)
		_put(dir.path_join("latest.stem"), stem + "\n")
	_gz_task = WorkerThreadPool.add_task(compress.bind(dir, stem), false, "flight log gzip")
	if wait:
		WorkerThreadPool.wait_for_task_completion(_gz_task)
		_gz_task = -1


## Wait for the gzip task (tests; the game never needs to).
func wait() -> void:
	_reap(true)
	if _gz_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_gz_task)
		_gz_task = -1


static func _put(p: String, text: String) -> void:
	var f := FileAccess.open(p, FileAccess.WRITE)
	if f:
		f.store_string(text)


## The flight's files as one gzip (standard gzip: Python's gzip module reads it), written under a temporary name and moved in place;
## the plain files go only after that worked. The text is "#file <kind>" followed by that file, for each of PLAIN.
static func compress(folder: String, stem_name: String) -> void:
	var text := ""
	for k in PLAIN:
		var p := folder.path_join(stem_name + "." + k)
		if FileAccess.file_exists(p):
			text += "#file %s\n%s\n" % [k, FileAccess.get_file_as_string(p).strip_edges(false, true)]
	var gz := text.to_utf8_buffer().compress(FileAccess.COMPRESSION_GZIP)
	var out := folder.path_join(stem_name + ".log.gz")
	var f := FileAccess.open(out + ".tmp", FileAccess.WRITE)
	if f == null:
		return
	f.store_buffer(gz)
	f.close()
	if DirAccess.rename_absolute(out + ".tmp", out) != OK:
		return
	for k in PLAIN:
		DirAccess.remove_absolute(folder.path_join(stem_name + "." + k))
	rotate(folder, KEEP, MAX_BYTES, stem_name)


## Flights (stems) in `folder`, oldest first (the stem starts with the date and time).
static func stems(folder: String) -> PackedStringArray:
	var set := {}
	for f in DirAccess.get_files_at(folder):
		if f.begins_with("latest."):
			continue
		for k in KINDS:
			if f.ends_with("." + k):
				set[f.trim_suffix("." + k)] = true
	var out := PackedStringArray(set.keys())
	out.sort()
	return out


static func bytes_of(folder: String, stem_name: String) -> int:
	var n := 0
	for k in KINDS:
		var p := folder.path_join(stem_name + "." + k)
		if FileAccess.file_exists(p):
			var f := FileAccess.open(p, FileAccess.READ)
			n += f.get_length() if f else 0
	return n


## Keep the newest `keep` flights (`current` always) and at most `max_bytes` in all: delete the oldest others. Returns the stems deleted.
static func rotate(folder: String, keep := KEEP, max_bytes := MAX_BYTES, current := "") -> PackedStringArray:
	var all := stems(folder)
	var gone := PackedStringArray()
	var total := 0
	var size := {}
	for s in all:
		size[s] = bytes_of(folder, s)
		total += size[s]
	var live := all.size()
	for s in all:  # oldest first
		if s == current:
			continue
		if live > keep or total > max_bytes:
			for k in KINDS:
				DirAccess.remove_absolute(folder.path_join(s + "." + k))
			total -= size[s]
			live -= 1
			gone.append(s)
	return gone
