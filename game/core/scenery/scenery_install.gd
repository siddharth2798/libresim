class_name SceneryInstall
extends Node
## Brings scenery regions in, one after the other: download (or take files the player brought), check, unpack, move into
## place. The autoload `Scenery` is one of these, because a download goes on while screens change; it waits while a flight is
## on and carries on at the next launch (what was asked for is kept in user://scenery.cfg). Nothing goes online before a
## player's button calls get_regions(). In a source checkout it has nothing to do.
##   state: idle | downloading | paused | held (a flight is on) | checking | unpacking | failed | full | wrong (a brought file)

signal changed  # state, queue or what is installed
signal progressed  # ten times a second while something comes in
signal stepped  # the same, once for every whole percent: for what is dear to draw
signal arrived(region: String)
signal removed(region: String)

const LIST_S := 0.5  # s between looks at the list of unpacked files
const FLIGHT := "res://world/flight.tscn"

var state := "idle"
var error := ""
var queue: Array = []  # regions still to come; the first is being worked on
var done := 0  # bytes of the first region's download on disk
var speed := 0.0  # bytes/s, 0 = nothing comes in
var unpacked := 0.0  # 0..1
var _percent := -1
var _dl: UpdateDownload
var _task := -1
var _timer: Timer


func _ready() -> void:
	_timer = Timer.new()
	_timer.wait_time = LIST_S
	_timer.timeout.connect(_look)
	add_child(_timer)
	if SceneryStore.managed() and not OS.has_feature("editor"):
		SceneryStore.adopt()
		if Session.interactive() and not SceneryStore.missing():  # the first start asks again itself (ui/menu/scenery_screen.gd)
			resume()


func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


# ---- what a region is doing, for the screens ----

## "installed" | "waiting" (asked for, another one comes first) | "loading" | "unpacking" | "missing"
func status(region: String) -> String:
	if SceneryStore.has(region):
		return "installed"
	if not region in queue or state in ["failed", "full", "wrong", "idle"]:
		return "missing"
	if queue[0] != region:
		return "waiting"
	return "unpacking" if state in ["checking", "unpacking"] else "loading"


## 0..1 of a region on its way in.
func part(region: String) -> float:
	if queue.is_empty() or queue[0] != region:
		return 0.0
	return unpacked if state == "unpacking" else (1.0 if state == "checking" else done / maxf(SceneryStore.download_bytes(region), 1.0))


func busy() -> bool:
	return state in ["downloading", "held", "checking", "unpacking"]


## Bytes of these regions' downloads that are on disk already.
func on_disk(regions: Array) -> int:
	return regions.reduce(func(a, r): return a + SceneryFiles.on_disk(str(r), _dir(str(r))), 0)


func room_needed(with_download := true) -> int:
	return SceneryStore.room_needed(queue, on_disk(queue), with_download)


# ---- what the player asks for ----

## Download these regions (those that are missing), after the ones already asked for.
func get_regions(regions: Array) -> void:
	for r in SceneryStore.lacking(regions):
		if not r in queue:
			queue.append(r)
	_keep_queue()
	if busy():
		changed.emit()
	else:
		_next()


## Asked for in an earlier launch and not finished: go on. With the internet switched off since then it waits, paused.
func resume() -> void:
	var kept = SceneryStore.kept("wanted", [])
	var list: Array = (kept as Array).filter(func(r): return r in SceneryRegions.ids()) if kept is Array else []
	if Internet.blocked():
		queue = SceneryStore.lacking(list)
		_set_state("idle" if queue.is_empty() else "paused")
	else:
		get_regions(list)


## Go on with the queue after a pause, a lost connection or a full disk.
func resume_queue() -> void:
	if not busy():
		_next()


## Leave a failed, full or wrong-file state: what was asked for waits (nothing downloads) until it is asked for again.
func settle() -> void:
	if not busy():
		_set_state("idle" if queue.is_empty() else "paused")


func pause() -> void:
	if state in ["downloading", "held"]:
		_stop()
		_set_state("paused")


## Not this region after all: its download is deleted. One that is being unpacked finishes.
func cancel(region: String) -> void:
	if not region in queue or (queue[0] == region and state in ["checking", "unpacking"]):
		return
	var first: bool = queue[0] == region
	if first:
		_stop()
	queue.erase(region)
	_keep_queue()
	SceneryStore.remove_tree(_dir(region))
	if first and state != "paused":
		_next()
	else:
		_set_state(state if not queue.is_empty() else "idle")


func remove(region: String) -> void:
	if region == SceneryRegions.starter() or not SceneryStore.managed() or region in queue:
		return
	SceneryStore.remove(region)
	removed.emit(region)
	changed.emit()


## Files the player chose: the archives of one or more regions, or all parts of one, in any order. Only read, never moved.
func use_files(paths: Array) -> void:
	if busy():
		return
	_set_state("checking")
	var out := [{}]
	_task = WorkerThreadPool.add_task(func():
		out[0] = SceneryFiles.match_files(paths)
		_matched.call_deferred(out))


# ---- the work ----

func _dir(region: String) -> String:
	return SceneryStore.root().path_join("download").path_join(region)


func _list() -> String:
	return SceneryStore.root().path_join("unpacked.txt")


func _keep_queue() -> void:
	if Session.interactive():
		SceneryStore.keep("wanted", queue)


func _set_state(s: String, why := "") -> void:
	state = s
	error = why
	changed.emit()


func in_flight() -> bool:
	var s := get_tree().current_scene
	return s != null and s.scene_file_path == FLIGHT


func _next() -> void:
	queue = SceneryStore.lacking(queue)
	if queue.is_empty():
		_set_state("idle")
		return
	if SceneryStore.room_left() < room_needed():
		_set_state("full")
		return
	done = on_disk([queue[0]])
	_dl = UpdateDownload.new()
	_dl.hold = in_flight
	_dl.progressed.connect(func(n):
		done = n
		speed = _dl.rate.per_s()
		_tell())
	_dl.held.connect(func(on): _set_state("held" if on else "downloading"))
	_dl.checking.connect(func(): _set_state("checking"))
	_dl.finished.connect(_downloaded)
	add_child(_dl)
	_set_state("downloading")
	_dl.start(SceneryStore.pack(queue[0]).files, _dir(queue[0]))


func _tell() -> void:
	progressed.emit()
	var p := int(100.0 * part(queue[0])) if not queue.is_empty() else -1
	if p != _percent:
		_percent = p
		stepped.emit()


func _stop() -> void:
	speed = 0.0
	if _dl != null:
		_dl.stop()
		_dl.queue_free()
		_dl = null
	if not queue.is_empty():
		done = on_disk([queue[0]])


func _downloaded(why: String) -> void:
	_stop()
	if why != "":
		_set_state("failed", why)
		return
	var r: String = queue[0]
	_unpack(r, SceneryStore.pack(r).files.map(func(f): return _dir(r).path_join(str(f.name))), {})


func _matched(out: Array) -> void:
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	var found: Dictionary = out[0]
	if found.is_empty():
		_set_state("wrong")
		return
	var first: String = found.keys()[0]
	if SceneryStore.room_left() < SceneryStore.room_needed(found.keys(), 0, false):
		_set_state("full")
		return
	for r in found:
		queue.erase(r)
	queue.push_front(first)
	_unpack(first, found[first], found)


## `brought`: {region: files} the player brought; the next of them follows, then the rest of the queue.
func _unpack(region: String, files: Array, brought: Dictionary) -> void:
	unpacked = 0.0
	DirAccess.remove_absolute(_list())
	_set_state("unpacking")
	_timer.start()
	var out := [""]
	var list := _list()
	var id := str(SceneryStore.pack(region).id)
	_task = WorkerThreadPool.add_task(func():
		var why := SceneryStore.stage(files, region, id, list)
		out[0] = why if why != "" else SceneryStore.merge(region)
		_unpacked.call_deferred(out, region, brought))


## How far: the files unpacked so far against the number in the archive.
func _look() -> void:
	if not queue.is_empty():
		unpacked = clampf(SceneryFiles.count_lines(_list()) / maxf(float(SceneryStore.pack(queue[0]).get("count", 1)), 1.0), 0.0, 1.0)
		_tell()


func _unpacked(out: Array, region: String, brought: Dictionary) -> void:
	_timer.stop()
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	DirAccess.remove_absolute(_list())
	if out[0] != "":
		_set_state("failed", out[0])
		return
	SceneryStore.remove_tree(_dir(region))
	queue.erase(region)
	_keep_queue()
	state = "idle"
	arrived.emit(region)
	brought.erase(region)
	if not brought.is_empty():
		var next: String = brought.keys()[0]
		queue.erase(next)
		queue.push_front(next)
		_unpack(next, brought[next], brought)
	else:
		_next()
