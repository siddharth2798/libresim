extends Node
## Debug: screenshots of the Challenges page tiles (best, stars, rank chip) and of the leaderboard page (best per pilot, every
## attempt, an empty challenge) in the real start screen, in a window. Needs a display. The pilots and scores are a scratch list under
## user://_test_leaderboard/ (removed at the end); the player's own pilots and scores are never read or written.
##   godot --audio-driver Dummy --path game res://tests/debug_leaderboard.tscn -- --out=<dir> [--scale=1.0,2.0]
## --scale: UI scale factors (content_scale_factor, as Options > Display sets it); the window size is whatever the window has.

const F := preload("res://tests/leaderboard_fixture.gd")
const J := "spot_juhu"

var _out := "/tmp"


func _ready() -> void:
	var scales := PackedStringArray(["1.0"])
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		match kv[0]:
			"out": _out = kv[1]
			"scale": scales = kv[1].split(",")
	DirAccess.make_dir_recursive_absolute(_out)
	Session.skip_menu = false
	Session.interactive_override = 0
	var hist := [[520, "2026-11-28 17:30"], [610, "2026-11-30 18:02"], [749, "2026-12-01 09:40"], [701, "2026-12-02 10:10"]]
	var st := F.store("debug_board", [
		["Asha", "blue", {J: F.entry(749, "2026-12-01", 4, hist), "xwind_pune": F.entry(830, "2026-12-04", 1)}],
		["Kiran", "green", {J: F.entry(790, "2026-12-03", 5, [[790, "2026-12-03 08:00"]])}],
		["Meera", "amber", {J: F.entry(702, "2026-12-02", 1, [[702, "2026-12-02 12:00"]])}],
		["Dev", "violet", {}]])
	Pilots.use_store(st)
	st.switch_to(F.id_of(st, "Asha"))
	Pilots.picked = true
	if get_window().size_changed.is_connected(UiScale.apply):
		get_window().size_changed.disconnect(UiScale.apply)  # keep the factor set here
	for s in scales:
		get_window().content_scale_factor = float(s)
		UiScale.factor = float(s)
		await get_tree().process_frame
		var screen: Control = load("res://ui/menu/start_screen.tscn").instantiate()
		add_child(screen)
		screen.go("challenges")
		var page: Control = screen.screen("challenges").pages[0]
		await _shot("tiles_%s" % s)
		page.open_leaderboard()
		await get_tree().create_timer(0.6).timeout
		var lb := screen.find_children("*", "LeaderboardPage", true, false)[0] as LeaderboardPage
		lb.select(J)
		await _shot("board_best_%s" % s)
		lb.select_view("all")
		await _shot("board_all_%s" % s)
		lb.select("short_konkan")
		await _shot("board_empty_%s" % s)
		screen.free()
	Pilots.reset_store()
	F.cleanup()
	print("LEADERBOARD SHOTS DONE")
	get_tree().quit()


func _shot(name: String) -> void:
	await get_tree().create_timer(0.5).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_out.path_join("%s.png" % name))
