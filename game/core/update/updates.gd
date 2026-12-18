extends Node
## Autoload `Updates`: looks for a new version once a day, downloads it when the player says so and puts it in place when the
## game closes. An autoload because a download goes on while screens change. The UI is ui/menu/update_ui.gd; the rules are
## the pure scripts beside this one (update_feed, update_install, update_download, update_stage). Nothing goes online
## without the player's yes (core/internet.gd), and tests, probes and command-line flights never do (Session.interactive()).
##   state: idle | checking | available | downloading | held (a flight is on) | unpacking | ready | failed

signal changed  # state or release
signal progressed(done: int, total: int)

const DAY_S := 20 * 3600  # "once a day": 20 h, so a player who starts at the same hour every day is always checked

var dir := "user://updates"  # tests point it at a scratch folder
var pem := UpdateKey.PEM
var url := UpdateFeed.URL
var install := {}
var state := "idle"
var release := {}  # UpdateFeed.read of the newest version, {} = none newer
var plan := {}
var done := 0  # bytes of the plan on disk
var speed := 0.0  # bytes/s, 0 = nothing comes in
var error := ""
var note := ""  # what the last check found, for Options
var rolled_back := ""  # the version that did not start, told once
var on_quit := false  # "When I quit"
var _dl: UpdateDownload
var _new := ""
var _handed := false
var _task := -1


func _ready() -> void:
	add_to_group("updates")  # GameQuit calls before_quit
	install = UpdateInstall.here()
	if not Session.interactive():
		return
	_after_swap()
	if enabled() and Internet.may_check_updates():
		_show_known()
		if due(int(_kept("last_check", 0)), int(Time.get_unix_time_from_system())):
			check.call_deferred()


## Can this build look for updates at all? (It has the public half of the release key.)
func enabled() -> bool:
	return pem != ""


static func due(last: int, now: int) -> bool:
	return now - last >= DAY_S or now < last


func version() -> String:
	return str(release.get("version", ""))


func percent() -> int:
	return int(100.0 * done / maxf(float(plan.get("bytes", 0)), 1.0))


## Is there something for the home screen's pill? Not for a skipped version, unless its download was started.
func notice() -> bool:
	if rolled_back != "":
		return true
	return not release.is_empty() and (state in ["downloading", "held", "unpacking", "ready", "failed"] or version() != str(_kept("skip", "")))


func _path(name: String) -> String:
	return ProjectSettings.globalize_path(dir).path_join(name)


func _kept(key: String, fallback: Variant) -> Variant:
	var cf := ConfigFile.new()
	return cf.get_value("updates", key, fallback) if cf.load(dir.path_join("updates.cfg")) == OK else fallback


func _put(key: String, value: Variant) -> void:
	DirAccess.make_dir_recursive_absolute(_path(""))
	var cf := ConfigFile.new()
	cf.load(dir.path_join("updates.cfg"))
	cf.set_value("updates", key, value)
	cf.save(dir.path_join("updates.cfg"))


func _set_state(s: String, why := "") -> void:
	state = s
	error = why
	changed.emit()


## What swap.sh left: this version was just put in place (say so: the script is waiting for it), or it was taken out again.
func _after_swap() -> void:
	var f := _path("state")
	if not FileAccess.file_exists(f):
		return
	var words := FileAccess.get_file_as_string(f).strip_edges().split(" ", true, 2)
	if words.size() >= 2 and words[0] in ["trying", "swapped"] and words[1] == AppVersion.current():
		var out := FileAccess.open(f, FileAccess.WRITE)
		if out != null:
			out.store_string("started " + words[1])
			out.close()
		if words[0] == "swapped":  # the old copy a swap on quit kept; after "trying" the script still runs and deletes it itself
			UpdateStage.clean(install, _path(""))
		_remove(words[1])
	elif words.size() >= 2 and words[0] == "failed":
		rolled_back = words[1]
		_put("skip", words[1])
		DirAccess.remove_absolute(f)
		_remove(words[1])


func _remove(v: String) -> void:
	if not AppVersion.parse(v).is_empty():
		WorkerThreadPool.add_task(SceneryStore.remove_tree.bind(_path(v)))


## The version found earlier shows again without asking GitHub (the signature is checked again).
func _show_known() -> void:
	var text := str(_kept("list", ""))
	if text != "":
		_take(text)


## Ask GitHub now. `by_hand`: the Check now button, which also brings back a skipped version.
func check(by_hand := false) -> void:
	if not enabled() or not Internet.allowed() or not state in ["idle", "available", "failed"]:
		return
	if by_hand:
		_put("skip", "")
	_set_state("checking")
	var h := HTTPRequest.new()
	h.timeout = UpdateFeed.CHECK_S
	h.body_size_limit = UpdateFeed.MAX_BYTES
	add_child(h)
	h.request_completed.connect(func(result, code, _headers, body: PackedByteArray):
		h.queue_free()
		_checked(result, code, body.get_string_from_utf8()))
	if h.request(url, ["User-Agent: libresim"]) != OK:  # no version, no id: GitHub sees an address and a time
		h.queue_free()
		_checked(-1, 0, "")


## `result`: HTTPRequest's, -1 when the request did not start. A failure keeps what was found before and says why.
func _checked(result: int, code: int, text: String) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or (code != 200 and code != 404):
		note = UpdateFeed.check_failure(result, code)
		print("Update check: ", note)
		_set_state("idle" if release.is_empty() else "available")
		return
	_put("last_check", int(Time.get_unix_time_from_system()))
	if code == 404:  # no game release yet
		_put("list", "")
		release = {}
		note = "Up to date."
		_set_state("idle")
		return
	_put("list", text)
	_take(text)


func _take(text: String) -> void:
	var d := UpdateFeed.read(text, pem)
	release = {}
	plan = {}
	if d.has("error"):
		note = d.error
	elif AppVersion.newer(str(d.version), AppVersion.current()):
		release = d
		plan = _plan()
		note = "Version %s is out." % d.version
	else:
		note = "Up to date."
	_set_state("idle" if release.is_empty() else "available")


## What to download for the release: the program, and the installed regions that changed (tests give `install.scenery`).
func _plan() -> Dictionary:
	return UpdateFeed.plan(release, str(install.kind), install.scenery if install.has("scenery") else SceneryStore.ids())


func skip() -> void:
	_put("skip", version())
	changed.emit()


## Can the game do it by itself here, or does the player have to?
func automatic() -> bool:
	return not plan.is_empty() and UpdateInstall.replaceable(install)


func download() -> void:
	if not state in ["available", "failed"] or not Internet.allowed() or not automatic():
		return
	plan = _plan()  # a region may have come in since the check
	var to := _path(version())
	DirAccess.make_dir_recursive_absolute(to)
	var d := DirAccess.open(to)
	if d != null and d.get_space_left() < UpdateStage.room_needed(int(plan.bytes)):
		_set_state("failed", "Not enough disk space: the update needs %s free." % UpdateFeed.size_text(UpdateStage.room_needed(int(plan.bytes))))
		return
	_dl = UpdateDownload.new()
	_dl.hold = in_flight
	_dl.progressed.connect(func(n):
		done = n
		speed = _dl.rate.per_s()
		progressed.emit(n, int(plan.bytes)))
	_dl.held.connect(func(on): _set_state("held" if on else "downloading"))
	_dl.finished.connect(_downloaded)
	add_child(_dl)
	_set_state("downloading")
	_dl.start(plan.files, to)


func in_flight() -> bool:
	return SceneGate.flying(get_tree())


func cancel() -> void:
	if _dl == null:
		return
	_end_download()
	_remove(version())
	_set_state("available")


## The player switched the internet off: stop, keep what is there.
func internet_changed() -> void:
	if not Internet.allowed() and _dl != null:
		_end_download()
		_set_state("available")


func _end_download() -> void:
	if _dl != null:
		_dl.stop()
		_dl.queue_free()
		_dl = null


func _downloaded(why: String) -> void:
	_end_download()
	if why != "":
		_set_state("failed", why)
		return
	_set_state("unpacking")
	var out := [{}]
	_task = WorkerThreadPool.add_task(func():
		out[0] = UpdateStage.unpack(plan, str(install.kind), _path(version()))
		_unpacked.call_deferred(out))


func _unpacked(out: Array) -> void:
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	if out[0].has("error"):
		_remove(version())
		_set_state("failed", out[0].error)
		return
	_new = str(out[0].new)
	_set_state("ready")


## Restart and update. False when the swap could not be started (nothing has changed).
func install_now() -> bool:
	if state != "ready" or not _hand_over(true):
		return false
	GameQuit.quit(get_tree())
	return true


func install_on_quit() -> void:
	on_quit = state == "ready"
	changed.emit()


## Every way out of the game (core/game_quit.gd, and the window's close button below).
func before_quit() -> void:
	if on_quit:
		_hand_over(false)


func _hand_over(reopen: bool) -> bool:
	if _handed:
		return true
	_handed = UpdateStage.hand_over(install, _new, _path(""), _path("state"), version(), reopen)
	if not _handed:
		_set_state("failed", "The update could not be started.")
	return _handed


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		before_quit()


func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
