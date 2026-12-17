extends Node
## The real updater and the scenery regions against a stand-in GitHub: started by tools/package/test_update_flow.py, which
## serves the files, makes the fake installs and checks what is on disk afterwards. Goes on the way the player would:
##   UPDATE_DIR   scratch folder for the downloads      UPDATE_URL   address of the stand-in release folder
##   UPDATE_PEM   file with the public key              UPDATE_KIND / UPDATE_TARGET   the install to replace
##   SCENERY_ROOT / SCENERY_NEED   the scenery store, the need.json      SCENERY_REGIONS   for scenery, pause, remove: a,b
##   UPDATE_HOW   restart (Restart and update) | quit (When I quit) | check (only look)
##                | scenery (Download these regions) | pause (the same, paused and continued) | file (I have the file)
##                | remove (Remove these regions) | start (what the next start of the game does with staged regions)
##   SCENERY_FILES   for "file": the chosen files, one a line

const LIMIT_S := 60.0

var _t := 0.0
var _how := OS.get_environment("UPDATE_HOW")
var _regions := Array(OS.get_environment("SCENERY_REGIONS").split(",", false))
var _install: SceneryInstall
var _paused := false
var _steps := {}  # the different numbers the screens were told while downloading


func _ready() -> void:
	var base := OS.get_environment("UPDATE_URL")
	SceneryStore._root = OS.get_environment("SCENERY_ROOT")
	SceneryStore.need_path = OS.get_environment("SCENERY_NEED")
	SceneryStore.cfg_path = SceneryStore._root + ".cfg"
	if _how == "start":
		SceneryStore.adopt()
		print("FLOW installed %s" % ",".join(SceneryStore.installed()))
		_end(0)
		return
	if _how in ["scenery", "pause", "file", "remove"]:
		_scenery()
		return
	UpdateFeed.downloads = base
	Updates.url = base + "update.json"
	Updates.dir = OS.get_environment("UPDATE_DIR")
	Updates.pem = FileAccess.get_file_as_string(OS.get_environment("UPDATE_PEM"))
	Updates.install = {"kind": OS.get_environment("UPDATE_KIND"), "target": OS.get_environment("UPDATE_TARGET"), "moved": false}
	UserOptions._v["internet"] = Internet.ON  # in memory only
	Updates.changed.connect(_moved)
	Updates.check(true)


func _scenery() -> void:
	_install = SceneryInstall.new()
	_install.arrived.connect(func(r): print("FLOW arrived %s" % r))
	_install.changed.connect(_scenery_moved)
	_install.progressed.connect(func():
		if _install.state == "downloading":
			_steps[_install.done] = true
		if _how == "pause" and not _paused and _install.state == "downloading" and _install.done > 0:
			_paused = true
			_install.pause.call_deferred())
	add_child(_install)
	match _how:
		"file": _install.use_files(Array(OS.get_environment("SCENERY_FILES").split("\n")))
		"remove":
			for r in _regions:
				_install.remove(r)
			_end(0)
		_: _install.get_regions(_regions)


func _scenery_moved() -> void:
	print("FLOW %s %s %d %s" % [_install.state, _install.queue, _install.done, _install.error])
	match _install.state:
		"paused": _install.resume_queue.call_deferred()
		"idle": _end(0)
		"failed", "full": _end(5)
		"wrong": _end(7)


func _moved() -> void:
	print("FLOW %s %s %s" % [Updates.state, Updates.version(), Updates.error if Updates.error != "" else Updates.note])
	match Updates.state:
		"available":
			if _how == "check":
				_end(0)
			elif Updates.automatic():
				print("FLOW plan %s %d" % [Updates.plan.packs.map(func(p): return p.region), Updates.plan.bytes])
				Updates.download.call_deferred()
			else:
				_end(3)
		"idle":
			_end(0 if _how == "check" else 4)
		"failed":
			_end(5)
		"ready":
			if _how == "quit":
				if not Updates.on_quit:
					Updates.install_on_quit()
					GameQuit.quit(get_tree())
			else:
				Updates.install_now.call_deferred()


func _end(code: int) -> void:
	print("FLOW steps %d" % _steps.size())
	get_tree().quit(code)


func _process(dt: float) -> void:
	_t += dt
	if _t > LIMIT_S:
		print("FLOW time limit")
		_end(6)
