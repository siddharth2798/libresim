class_name UpdateDownload
extends Node
## Downloads the files of an update into a folder, one piece at a time, so it can stop and go on later (a flight, a lost
## connection, the next launch): Godot 4.7 has no resume of its own, so each piece is a Range request and is appended to
## <name>.part. A finished file must match its size and SHA-256 before it gets its real name. Writing and hashing run on a
## worker thread (rule 3). `hold` is asked before every piece: true = wait (the game never downloads during a flight).

signal progressed(done: int)  # bytes on disk, over all files
signal held(on: bool)
signal checking  # a file is complete, its SHA-256 is being read (seconds for a big one)
signal finished(error: String)  # "" = every file is there and checked

const PIECE := 16 * 1024 * 1024
const TIMEOUT := 300.0  # s for one piece: about 0.5 Mbit/s still works
const TRIES := 5  # in a row, for one piece
const HOLD_S := 1.0

var hold := Callable()
var _files: Array = []
var _dir := ""
var _i := 0
var _fails := 0
var _http: HTTPRequest
var _task := -1
var _stopped := false
var _holding := false


func start(files: Array, dir: String) -> void:
	_files = files
	_dir = dir
	DirAccess.make_dir_recursive_absolute(dir)
	_next()


## Stop now; what is on disk stays (a later start goes on from there).
func stop() -> void:
	_stopped = true
	if _http != null:
		_http.cancel_request()


func _exit_tree() -> void:
	stop()
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


func _path(f: Dictionary) -> String:
	return _dir.path_join(str(f.name))


static func size_of(path: String) -> int:
	var f := FileAccess.open(path, FileAccess.READ)
	return f.get_length() if f != null else 0


func done_bytes() -> int:
	var n := 0
	for f in _files:
		n += int(f.size) if FileAccess.file_exists(_path(f)) else mini(size_of(_path(f) + ".part"), int(f.size))
	return n


## The first and last byte of the next piece of a file with `have` of `size` bytes on disk; [] = all there.
static func piece(have: int, size: int, step := PIECE) -> Array:
	return [] if have >= size else [have, mini(have + step, size) - 1]


## Is this reply the piece asked for? 206 with exactly those bytes, or 200 when the piece is the whole file.
static func reply_ok(code: int, got: int, want: Array, size: int) -> bool:
	var n: int = want[1] - want[0] + 1
	return got == n and (code == 206 or (code == 200 and n == size))


func _next() -> void:
	if _stopped:
		return
	while _i < _files.size() and FileAccess.file_exists(_path(_files[_i])):
		_i += 1
	progressed.emit(done_bytes())
	if _i >= _files.size():
		finished.emit("")
		return
	var wait := hold.is_valid() and bool(hold.call())
	if wait != _holding:
		_holding = wait
		held.emit(wait)
	if wait:
		_later(HOLD_S)
		return
	var f: Dictionary = _files[_i]
	var part := _path(f) + ".part"
	var have := size_of(part)
	if have > int(f.size):
		DirAccess.remove_absolute(part)
		have = 0
	var want := piece(have, int(f.size))
	if want.is_empty():
		_check(f)
	else:
		_ask(f, want)


func _later(s: float) -> void:
	var t := Timer.new()
	t.one_shot = true
	t.wait_time = s
	t.timeout.connect(func():
		t.queue_free()
		_next())
	add_child(t)
	t.start()


func _ask(f: Dictionary, want: Array) -> void:
	_http = HTTPRequest.new()
	_http.use_threads = true
	_http.timeout = TIMEOUT
	_http.body_size_limit = PIECE + 65536  # a server that ignores Range cannot fill the memory
	add_child(_http)
	var h := _http
	h.request_completed.connect(func(result, code, _headers, body: PackedByteArray):
		h.queue_free()
		_http = null
		if _stopped:
			return
		if result == HTTPRequest.RESULT_SUCCESS and reply_ok(code, body.size(), want, int(f.size)):
			_fails = 0
			_work(_append.bind(_path(f) + ".part", body), _next)
		elif code == 404:
			finished.emit("The file is no longer on GitHub.")
		else:
			_retry())
	if h.request(str(f.url), ["User-Agent: libresim", "Range: bytes=%d-%d" % want]) != OK:
		h.queue_free()
		_http = null
		_retry()


func _retry() -> void:
	_fails += 1
	if _fails >= TRIES:
		finished.emit("No connection. The download goes on from here next time.")
	else:
		_later(2.0 * _fails)


## Runs `job` on a worker thread, then `after` on the main thread. A job returns "" or what went wrong.
func _work(job: Callable, after: Callable) -> void:
	var out := [""]
	_task = WorkerThreadPool.add_task(func():
		out[0] = str(job.call())
		_worked.call_deferred(out, after))


func _worked(out: Array, after: Callable) -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
	if _stopped:
		return
	if out[0] != "":
		finished.emit(out[0])
	else:
		after.call()


static func _append(part: String, body: PackedByteArray) -> String:
	var f := FileAccess.open(part, FileAccess.READ_WRITE if FileAccess.file_exists(part) else FileAccess.WRITE)
	if f == null:
		return "The download could not be saved."
	f.seek_end()
	return "" if f.store_buffer(body) else "The disk is full."


func _check(f: Dictionary) -> void:
	checking.emit()
	_work(_verify.bind(_path(f), str(f.sha256)), _next)


## <path>.part gets its real name when its SHA-256 is right, and is deleted when it is not.
static func _verify(path: String, sha: String) -> String:
	if FileAccess.get_sha256(path + ".part") != sha:
		DirAccess.remove_absolute(path + ".part")
		return DAMAGED
	return "" if DirAccess.rename_absolute(path + ".part", path) == OK else "The download could not be saved."


const DAMAGED := "The download was damaged."
