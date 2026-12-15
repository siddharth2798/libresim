extends Node
## The real updater against a stand-in GitHub: started by tools/package/test_update_flow.py, which serves the files, makes
## the fake installs and checks what is on disk afterwards. Checks, downloads, unpacks, then quits the way the player would:
##   UPDATE_DIR   scratch folder for the downloads      UPDATE_URL   address of the stand-in release folder
##   UPDATE_PEM   file with the public key              UPDATE_KIND / UPDATE_TARGET   the install to replace
##   UPDATE_HOW   restart (Restart and update) | quit (When I quit) | check (only look)

const LIMIT_S := 60.0

var _t := 0.0


func _ready() -> void:
	var base := OS.get_environment("UPDATE_URL")
	UpdateFeed.downloads = base
	Updates.url = base + "update.json"
	Updates.dir = OS.get_environment("UPDATE_DIR")
	Updates.pem = FileAccess.get_file_as_string(OS.get_environment("UPDATE_PEM"))
	var target := OS.get_environment("UPDATE_TARGET")
	var kind := OS.get_environment("UPDATE_KIND")
	var data: String = {"macos": "Contents/Resources/data", "tar": "data"}.get(kind, "")
	Updates.install = {"kind": kind, "target": target, "moved": false, "scenery": UpdateInstall.scenery_id(target.path_join(data).path_join("scenery.json"))}
	UserOptions._v["internet"] = Internet.ON  # in memory only
	Updates.changed.connect(_moved)
	Updates.check(true)


func _moved() -> void:
	print("FLOW %s %s %s" % [Updates.state, Updates.version(), Updates.error if Updates.error != "" else Updates.note])
	var how := OS.get_environment("UPDATE_HOW")
	match Updates.state:
		"available":
			if how == "check":
				_end(0)
			elif Updates.automatic():
				print("FLOW plan %s %d" % [Updates.plan.scenery, Updates.plan.bytes])
				Updates.download.call_deferred()
			else:
				_end(3)
		"idle":
			_end(0 if how == "check" else 4)
		"failed":
			_end(5)
		"ready":
			if how == "quit":
				if not Updates.on_quit:
					Updates.install_on_quit()
					GameQuit.quit(get_tree())
			else:
				Updates.install_now.call_deferred()


func _end(code: int) -> void:
	get_tree().quit(code)


func _process(dt: float) -> void:
	_t += dt
	if _t > LIMIT_S:
		print("FLOW time limit")
		_end(6)
