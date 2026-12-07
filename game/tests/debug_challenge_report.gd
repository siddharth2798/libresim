extends Node
## Debug: screenshots of the challenge report card (training/challenge_hud.gd) in a window, for the success, not-completed and
## crash endings, over a plain backdrop. Needs a display; writes nothing but the PNGs and reads no save.
##   godot --audio-driver Dummy --path game res://tests/debug_challenge_report.tscn -- --out=<dir> [--scale=1.0,2.0] [--challenge=ID]
## --scale: UI scale factors (content_scale_factor, as Options > Display sets it); the window size is whatever the window has.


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
		for kind in ["ok", "incomplete", "crash"]:
			var hud := ChallengeHud.new()
			add_child(hud)
			hud.setup(ch, "off")
			var run := TrainingLogic.new_run(ch)
			run.step = 1
			run.t = 187.0
			match kind:
				"ok":
					var items := []
					for g in ch.grades:
						items.append({"label": g.label, "value": 12.0, "unit": g.get("unit", ""), "frac": 0.8})
					hud.show_score({"total": 812, "stars": 3, "items": items, "best": 812, "new_best": true, "time": 187.0})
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
	get_tree().quit()
