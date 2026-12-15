class_name SceneryInstall
extends Node
## Installs the scenery this version needs, on the first start (ui/menu/scenery_card.gd shows it): download it, or take files
## the player brought, check them, unpack them. The download goes on where it stopped, also after the game was closed
## (core/update/update_download.gd). Nothing goes online before download() is called by the player's button.
##   state: offer | downloading | paused | checking | unpacking | done | failed (no connection ...) | full | wrong (a brought file)

signal changed
signal progressed

const LIST_S := 0.5  # s between looks at the list of unpacked files

var need := {}
var state := "offer"
var error := ""
var done := 0  # bytes on disk
var total := 0
var unpacked := 0.0  # 0..1
var _dl: UpdateDownload
var _task := -1
var _timer: Timer


func _init(what := SceneryStore.need()) -> void:
	need = what
	for f in need.get("files", []):
		total += int(f.size)


func _ready() -> void:
	_timer = Timer.new()
	_timer.wait_time = LIST_S
	_timer.timeout.connect(_look)
	add_child(_timer)
	done = _on_disk()


func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


func _dir() -> String:
	return SceneryStore.root().path_join("download")


func _list() -> String:
	return SceneryStore.root().path_join("unpacked.txt")


func _on_disk() -> int:
	var n := 0
	for f in need.get("files", []):
		var p := _dir().path_join(str(f.name))
		n += int(f.size) if FileAccess.file_exists(p) else mini(UpdateDownload.size_of(p + ".part"), int(f.size))
	return n


func _set_state(s: String, why := "") -> void:
	state = s
	error = why
	changed.emit()


## Bytes that must be free now: the rest of the download (0 for a brought file) and the unpacked scenery.
func room_needed(with_download := true) -> int:
	return SceneryStore.room_needed(int(need.get("bytes", 0)), total - _on_disk() if with_download else 0)


func download() -> void:
	if state in ["downloading", "checking", "unpacking", "done"]:
		return
	if SceneryStore.room_left() < room_needed():
		_set_state("full")
		return
	_dl = UpdateDownload.new()
	_dl.progressed.connect(func(n):
		done = n
		progressed.emit())
	_dl.checking.connect(func(): _set_state("checking"))
	_dl.finished.connect(_downloaded)
	add_child(_dl)
	_set_state("downloading")
	_dl.start(need.files, _dir())


func pause() -> void:
	if state == "downloading":
		_stop()
		done = _on_disk()
		_set_state("paused")


func _stop() -> void:
	if _dl != null:
		_dl.stop()
		_dl.queue_free()
		_dl = null


func _downloaded(why: String) -> void:
	_stop()
	if why != "":
		done = _on_disk()
		_set_state("failed", why)
		return
	_unpack(need.files.map(func(f): return _dir().path_join(str(f.name))), true)


## Files the player chose: one archive, or all its parts in any order. They are only read, never moved or deleted.
func use_files(paths: Array) -> void:
	if state in ["downloading", "checking", "unpacking", "done"]:
		return
	if SceneryStore.room_left() < room_needed(false):
		_set_state("full")
		return
	_set_state("checking")
	var out := [[]]
	_task = WorkerThreadPool.add_task(func():
		out[0] = match_files(need.files, paths)
		_matched.call_deferred(out))


## The chosen files in the order of the needed ones, or [] when one is missing or not the right one (size, then SHA-256).
static func match_files(needed: Array, paths: Array) -> Array:
	var got := []
	for f in needed:
		var hit := ""
		for p in paths:
			if hit == "" and UpdateDownload.size_of(p) == int(f.size) and FileAccess.get_sha256(p) == str(f.sha256):
				hit = p
		if hit == "":
			return []
		got.append(hit)
	return got


func _matched(out: Array) -> void:
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	if (out[0] as Array).is_empty():
		_set_state("wrong")
	else:
		_unpack(out[0], false)


func _unpack(files: Array, ours: bool) -> void:
	unpacked = 0.0
	DirAccess.remove_absolute(_list())
	_set_state("unpacking")
	_timer.start()
	var out := [""]
	var list := _list()
	_task = WorkerThreadPool.add_task(func():
		out[0] = SceneryStore.unpack(files, str(need.id), list)
		_unpacked.call_deferred(out, ours))


## How far: the files unpacked so far against the number in the archive.
func _look() -> void:
	unpacked = clampf(count_lines(_list()) / maxf(float(need.get("count", 1)), 1.0), 0.0, 1.0)
	progressed.emit()


static func count_lines(path: String) -> int:
	return FileAccess.get_file_as_bytes(path).count(10) if FileAccess.file_exists(path) else 0


func _unpacked(out: Array, ours: bool) -> void:
	_timer.stop()
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	DirAccess.remove_absolute(_list())
	if out[0] != "":
		_set_state("failed", out[0])
		return
	if ours:
		SceneryStore.remove_tree(_dir())
	unpacked = 1.0
	_set_state("done")
