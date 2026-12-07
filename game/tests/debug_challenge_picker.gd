extends Node
## Debug: screenshots of the Challenges page's aircraft choice (ui/menu/challenges_page.gd, challenge_aircraft_row.gd) in a window,
## at one or more UI scales: a fake challenge written for the Cessna and the A320 on a 1,196 m runway (the A320 greyed with its
## reason), the same on a 4,000 m runway with the Free-flight A320 lit, and the real Aamby Valley challenge (one candidate: badge
## and the "why not" line). Needs a display; reads and writes no save (tests/test_challenge_fit.gd makes the fakes).
##   godot --audio-driver Dummy --path game res://tests/debug_challenge_picker.tscn -- --out=<dir> [--scale=1.0,2.0] [--size=1280x720]
## --scale: UI scale factors (content_scale_factor, as Options > Display sets it). Add --rendering-method mobile | forward_plus
## before the `--` to pick the renderer (Low runs Mobile, High and up Forward+). Prints the layout audit of each shot.

const Fit := preload("res://tests/test_challenge_fit.gd")
const Audit := preload("res://tests/ui_audit.gd")

var _out := "/tmp"
var _findings := 0
var _real: Array = []


func _ready() -> void:
	var scales := PackedStringArray(["1.0"])
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		match kv[0]:
			"out": _out = kv[1]
			"scale": scales = kv[1].split(",")
			"size": get_window().size = Vector2i(int(kv[1].get_slice("x", 0)), int(kv[1].get_slice("x", 1)))
	DirAccess.make_dir_recursive_absolute(_out)
	get_window().always_on_top = true
	Session.skip_menu = false
	Session.interactive_override = 0
	Session.save_path = "user://_picker_last_flight.json"
	ChallengeScore.save_path = "user://_picker_bests.json"
	TrainingLogic.save_path = "user://_picker_training.json"
	if get_window().size_changed.is_connected(UiScale.apply):
		get_window().size_changed.disconnect(UiScale.apply)  # keep the factor set here
	_real = SetupChecks.runways()  # parsed once, put back for the real challenge
	for s in scales:
		get_window().content_scale_factor = float(s)
		UiScale.factor = float(s)
		await get_tree().process_frame
		await _shot("short_%s" % s, 1196.0, "c172", false)
		await _shot("long_a320_%s" % s, 4000.0, "a320", false)
		await _shot("single_%s" % s, 4000.0, "c172", true)
	SetupChecks._runways = _real
	print("PICKER DONE findings=%d" % _findings)
	get_tree().quit()


## One page shot: the fake two-aircraft challenge on a `length` m runway (or the real Aamby Valley one when `real`).
func _shot(name: String, length: float, free_aircraft: String, real: bool) -> void:
	Session.setup = Session.DEFAULT.duplicate(true)
	Session.setup.aircraft = free_aircraft
	var fake := Fit.fake("ZZZZ", ["c172", "a320"])
	SetupChecks._runways = _real
	if not real:  # the real challenge reads the real runways.json
		SetupChecks._runways = Fit.rw("ZZZZ", length, 45.0, 10.0)
		ChallengeCatalog.load_all().append(fake)
	var screen: Control = load("res://ui/menu/start_screen.tscn").instantiate()
	add_child(screen)
	screen.go("challenges")
	var page: Control = screen.screen("challenges").pages[0]
	var idx: int = page._list.size() - 1
	if real:
		idx = page._list.find_custom(func(c): return c.id == "strip_aamby")
	page._cards[idx].button_pressed = true
	page._select(idx)
	await get_tree().create_timer(0.5).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_out.path_join("picker_%s.png" % name))
	var found := Audit.audit(screen, get_viewport().get_visible_rect())
	_findings += found.size()
	print("PICKER %s: window %s factor %.2f, %d findings" % [name, get_window().size, get_window().content_scale_factor, found.size()])
	for line in found:
		print("   ", line)
	screen.free()
	ChallengeCatalog.load_all().erase(fake)
	Session.end_lesson()
