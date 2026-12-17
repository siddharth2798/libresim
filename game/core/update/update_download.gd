class_name UpdateDownload
extends Node
## Downloads the files of an update or a scenery region into a folder, one after the other, and goes on where it stopped (a
## flight, a pause, a lost connection, the next launch). A file grows as <name>.part and gets its real name when its size and
## SHA-256 are right. The network, the disk and the hash are on a thread (DownloadStream); here the screens are told how far
## it is ten times a second. `hold` is asked all the time: true = wait (the game never downloads during a flight).

signal progressed(done: int)  # bytes on disk, over all files; `rate` is up to date
signal held(on: bool)
signal checking  # a file is complete, its SHA-256 is being read (seconds for a big one)
signal finished(error: String)  # "" = every file is there and checked

const TRIES := 5  # in a row without a single byte
const HOLD_S := 1.0
const TELL_S := 0.1  # s between two looks at how far it is
const STILL_S := 0.5  # the same while nothing comes in (the speed falls)
const DAMAGED := DownloadStream.DAMAGED

var hold := Callable()
var rate := DownloadRate.new()
var stall_s := 20.0  # s without a byte: connect again
var _files: Array = []
var _dir := ""
var _i := 0
var _fails := 0
var _stream: DownloadStream
var _others := 0  # bytes on disk of the other files
var _had := 0  # bytes of this file when its stream began
var _on := false
var _holding := false
var _wait := 0.0  # s until the next try
var _since := 0.0
var _told := -1
var _told_check := false


func start(files: Array, dir: String) -> void:
	_files = files
	_dir = dir
	DirAccess.make_dir_recursive_absolute(dir)
	_on = true
	_next()


## Stop now; what is on disk stays (a later start goes on from there).
func stop() -> void:
	_on = false
	if _stream != null:
		_stream.stop()
		_stream = null


func _exit_tree() -> void:
	stop()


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


func _next() -> void:
	while _i < _files.size() and FileAccess.file_exists(_path(_files[_i])):
		_i += 1
	var all := done_bytes()
	_tell(all)
	if not _on:
		return
	if _i >= _files.size():
		_end("")
		return
	var wait := _must_hold()
	if wait != _holding:
		_holding = wait
		held.emit(wait)
	if wait:
		_wait = HOLD_S
		return
	var f: Dictionary = _files[_i]
	_had = size_of(_path(f) + ".part")
	if _had > int(f.size):
		DirAccess.remove_absolute(_path(f) + ".part")
		_had = 0
	_others = all - mini(_had, int(f.size))
	_told_check = false
	rate.reset()
	_stream = DownloadStream.new(f, _path(f), _had, stall_s)
	_stream.start()


func _must_hold() -> bool:
	return hold.is_valid() and bool(hold.call())


func _process(dt: float) -> void:
	if not _on:
		return
	if _stream == null:
		_wait -= dt
		if _wait <= 0.0:
			_next()
		return
	if not _stream.running():
		_ended()
		return
	if _stream.checking:
		if not _told_check:
			_told_check = true
			_tell(_others + _stream.done)
			checking.emit()
		return
	_since += dt
	if _since < TELL_S:
		return
	if _must_hold():
		_stream.stop()
		_stream = null
		_next()
		return
	var n := _others + _stream.done
	if n != _told or _since >= STILL_S:
		rate.add(n)
		_tell(n)


func _tell(n: int) -> void:
	_since = 0.0
	_told = n
	progressed.emit(n)


func _ended() -> void:
	if _stream.done > _had:
		_fails = 0
	var why := _stream.result()
	_stream = null
	match why:
		"": _next()
		DownloadStream.GONE: _end("The file is no longer on GitHub.")
		DownloadStream.LOST:
			_fails += 1
			if _fails >= TRIES:
				_end("No connection. The download goes on from here next time.")
				return
			_wait = 2.0 * _fails
			rate.reset()
			_tell(done_bytes())
		_: _end(why)


func _end(why: String) -> void:
	_on = false
	finished.emit(why)
