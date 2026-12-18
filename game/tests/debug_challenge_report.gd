extends Node
## Debug: screenshots of the challenge result card (training/challenge_card.gd, shown by training/challenge_hud.gd) in a window,
## for its four endings (new best, landed not a best, not completed, crashed), over a plain backdrop. Needs a display. The pilots
## and scores are a scratch list under user://_test_leaderboard/ (removed at the end); the player's own are never read or written.
##   godot --audio-driver Dummy --path game res://tests/debug_challenge_report.tscn -- --out=<dir> [--scale=1.0,2.0] [--challenge=ID] [--open]
## --open: the "Why this score?" dropdown of the two scored cards is open.
## --scale: UI scale factors (content_scale_factor, as Options > Display sets it); the window size is whatever the window has.

const F := preload("res://tests/leaderboard_fixture.gd")


func _ready() -> void:
	var out := "/tmp"
	var scales := PackedStringArray(["1.0"])
	var id := "spot_juhu"
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		match kv[0]:
			"out": out = kv[1]
			"scale": scales = kv[1].split(",")
			"challenge": id = kv[1]
	DirAccess.make_dir_recursive_absolute(out)
	var st := F.store("debug_report", [
		["Asha", "blue", {id: F.entry(749, "2026-12-01", 2, [[600, "2026-11-30 18:02"], [749, "2026-12-01 09:40"]])}],
		["Kiran", "green", {id: F.entry(790, "2026-12-03", 5)}],
		["Meera", "amber", {id: F.entry(702, "2026-12-02", 1)}],
		["Dev", "violet", {id: F.entry(410, "2026-12-05", 3)}]])
	Pilots.use_store(st)
	st.switch_to(F.id_of(st, "Asha"))
	var back := ColorRect.new()
	back.color = Color(0.35, 0.5, 0.65)
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	var ch := ChallengeCatalog.find(id)
	if get_window().size_changed.is_connected(UiScale.apply):
		get_window().size_changed.disconnect(UiScale.apply)  # keep the factor set here
	for s in scales:
		get_window().content_scale_factor = float(s)
		await get_tree().process_frame
		for kind in ["best", "landed", "incomplete", "crash"]:
			var hud := ChallengeHud.new()
			add_child(hud)
			hud.setup(ch, "off")
			var run := TrainingLogic.new_run(ch)
			run.step = 1
			run.t = 187.0
			match kind:
				"best", "landed":
					hud.show_score(_score(ch, kind == "best"))
					if "--open" in OS.get_cmdline_user_args():  # the "Why this score?" dropdown open (it is closed otherwise)
						(hud._result as ChallengeCard).why.set_open(true)
				"incomplete":
					var info := TrainingLogic.abort(run, "Touched down short of the threshold during step {n}, {step}.", str(ch.get("crash_tip", "Hold the glide path.")))
					info["time"] = 95.0
					hud.show_incomplete(info)
				"crash":
					var info := TrainingLogic.abort(run, "You crashed during step {n}, {step}.", str(ch.get("crash_tip", "")))
					info["time"] = 95.0
					hud.show_ended(info)
			for _i in 6:
				await get_tree().process_frame
			var vp := get_viewport().get_visible_rect().size
			get_viewport().get_texture().get_image().save_png("%s/report_%s_%s.png" % [out, kind, s])
			print("REPORT %s scale %s viewport %s card %s" % [kind, s, vp, hud._result.get_combined_minimum_size() if hud._result else "-"])
			hud.free()
	Pilots.reset_store()
	F.cleanup()
	get_tree().quit()


## A flown challenge as ChallengeHud.show_score() gets it: Asha's run, a new best (812 over her 749) or a landing below it (640).
func _score(ch: Dictionary, best: bool) -> Dictionary:
	var items := []
	var fracs := [0.95, 0.8, 0.55, 1.0]
	for i in (ch.grades as Array).size():
		var g: Dictionary = ch.grades[i]
		items.append({"label": g.label, "value": 12.0, "unit": g.get("unit", ""), "frac": fracs[i % fracs.size()], "good": g.get("good", [])})
	var h := [[600, "2026-11-30 18:02"], [749, "2026-12-01 09:40"], [660, "2026-12-02 10:10"]]
	h.append([812, "2026-12-08 11:00"] if best else [640, "2026-12-08 11:00"])
	var bests := {str(ch.id): F.entry(812 if best else 749, "2026-12-08", 4, h)}
	var cuts := [] if best else [{"reason": "Not stable by 500 ft: sinking faster than 1,000 ft a minute. This is a go-around.", "tip": "Sink no faster than 700 ft a minute on final.", "severity": "moderate", "points": 113},
		{"reason": "You left the runway during the roll-out.", "tip": "Keep straight with the rudder pedals.", "severity": "major", "points": 192}]
	return {"total": 812 if best else 640, "stars": 3 if best else 2, "items": items, "best": 812 if best else 749, "new_best": best,
		"prev_best": 749, "attempts": 4, "bests": bests, "time": 187.0, "same_weather": true, "deductions": cuts, "go_arounds": 0 if best else 1}
