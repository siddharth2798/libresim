extends Node
## The Challenges page of the start screen (ui/menu/challenges_page.gd on lesson_map_page.gd): its Start challenge button, the chosen
## challenge on the bar, and starting a challenge with no help. Also the challenge HUD (training/challenge_hud.gd): nothing on
## screen while flying, and the report card with the goal, the steps and the time. Built headless (structure and behaviour).

var _was_skip := false


func _open() -> Control:
	_was_skip = Session.skip_menu
	Session.skip_menu = false
	var s: Control = load("res://ui/menu/start_screen.tscn").instantiate()
	add_child(s)
	return s


func _close(s: Control) -> void:
	s.free()
	Session.skip_menu = _was_skip
	Session.end_lesson()


func test_challenges_page_starts_a_challenge() -> String:
	var s := _open()
	s.go("challenges")
	var t: Control = s.screen("challenges")
	var err := ""
	if s._screens.keys().filter(func(k): return s._screens[k].visible) != ["challenges"]:
		err = "Challenges should show alone"
	elif not (t is LessonMapPage) or not t.primary_btn.visible or t.primary_btn.text.find("Start challenge") < 0:
		err = "Challenges is the map page with a Start challenge button, has '%s'" % t.primary_btn.text
	elif t.summary.text.find("Crosswind") < 0:
		err = "the bar should name the chosen challenge: %s" % t.summary.text
	if err == "":
		var page: Control = t.pages[0]
		var started := [false]
		for c in page.start_requested.get_connections():  # the real handler would load the flight scene
			page.start_requested.disconnect(c.callable)
		page.start_requested.connect(func(): started[0] = true)
		t.primary_btn.pressed.emit()
		if not started[0] or Session.training != "xwind_pune" or Session.mode != "challenge" or Session.assist != "off":
			err = "Start challenge should begin the crosswind challenge with no help (%s, %s, %s)" % [Session.training, Session.mode, Session.assist]
	_close(s)
	return err


## Free flight in the A320: every challenge is listed (each says which aircraft may fly it), a Cessna-only one is flown in the
## Cessna and the A320 setup comes back (the aircraft choice itself: tests/test_challenge_picker.gd).
func test_challenges_with_the_a320_chosen_in_free_flight() -> String:
	var keep: Dictionary = Session.setup.duplicate(true)
	Session.setup.aircraft = "a320"
	var s := _open()
	s.go("challenges")
	var page: Control = s.screen("challenges").pages[0]
	var err := ""
	if page._cards.size() != ChallengeCatalog.load_all().size():
		err = "all the challenges are listed, got %d" % page._cards.size()
	else:
		for c in page.start_requested.get_connections():
			page.start_requested.disconnect(c.callable)
		page.start()  # the first challenge, the Pune crosswind, is written for the A320 too: the Free-flight A320 flies it
		if Session.setup.aircraft != "a320" or Session.training != "xwind_pune":
			err = "the Pune crosswind offers the A320, which is the Free-flight aircraft (%s)" % Session.setup.aircraft
		Session.end_lesson()
		var juhu := -1
		for k in page._list.size():
			if page._list[k].id == "spot_juhu":
				juhu = k
		page._select(juhu)
		page.start()
		if err == "" and (Session.setup.aircraft != "c172" or Session.training != "spot_juhu"):
			err = "a Cessna-only challenge is flown in the Cessna (%s)" % Session.setup.aircraft
		Session.end_lesson()
		if err == "" and Session.setup.aircraft != "a320":
			err = "the Free-flight A320 comes back, got %s" % Session.setup.aircraft
	_close(s)
	Session.setup = keep
	return err


func test_challenge_marks_sit_on_the_runway_and_write_depth() -> String:
	var m := ChallengeMarks.new()
	add_child(m)
	m.setup({"marks": ["spot", "stop_line"], "mark_m": 150.0, "stop_m": 450.0},
		{"thr": Vector2(1000, 2000), "hdg": 90.0, "elev": 10.0, "length": 1000.0})
	var err := ""
	var white: Array = m.items.filter(func(it): return it[2] == "white")
	var red: Array = m.items.filter(func(it): return it[2] == "red")
	if m.items.size() != 4 or white.size() != 1 or red.size() != 1:
		err = "a spot (bar and two dark bands) and a stop line: got %d items" % m.items.size()
	elif absf(white[0][1].x - 1150.0) > 0.01 or absf(white[0][1].y - 2000.0) > 0.01 or absf(red[0][1].x - 1450.0) > 0.01:
		err = "bars at mark_m / stop_m along the runway: %s / %s" % [white[0][1], red[0][1]]
	elif absf(white[0][1].z - (10.0 + ChallengeMarks.LIFT)) > 0.01:
		err = "bars just above the runway, got z %.2f" % white[0][1].z
	else:
		for it in m.items:
			var mat: StandardMaterial3D = (it[0] as MeshInstance3D).material_override
			if mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or mat.render_priority != ChallengeMarks.PRIORITY:
				err = "marks are opaque (they write depth) with an explicit render priority"
				break
	m.free()
	return err


func test_challenges_page_lists_every_challenge_with_its_goal() -> String:
	var s := _open()
	s.go("challenges")
	var page: Control = s.screen("challenges").pages[0]
	var err := ""
	if page._cards.size() != ChallengeCatalog.load_all().size():
		err = "one card per challenge, got %d" % page._cards.size()
	else:
		page._select(2)
		if page._goal.text != str(ChallengeCatalog.load_all()[2].goal) or page._scored.get_child_count() != ChallengeCatalog.load_all()[2].grades.size():
			err = "the right side should show the chosen challenge's goal and scored items"
	_close(s)
	return err


## Every Label that is on screen under `n` (a hidden node hides what is under it).
func _shown_texts(n: Node) -> Array:
	var out := []
	if n is CanvasItem and not (n as CanvasItem).visible:
		return out
	if n is Label and (n as Label).text != "":
		out.append((n as Label).text)
	for c in n.get_children():
		out.append_array(_shown_texts(c))
	return out


func _buttons_under(n: Node) -> int:
	var k := 1 if n is Button else 0
	for c in n.get_children():
		k += _buttons_under(c)
	return k


func _hud(ch: Dictionary) -> ChallengeHud:
	var hud := ChallengeHud.new()
	add_child(hud)
	hud.setup(ch, "off")
	return hud


func test_challenge_flight_shows_no_clock_and_no_step_card() -> String:
	var ch := ChallengeCatalog.find("spot_juhu")
	var hud := _hud(ch)
	hud.show_step(0)
	hud.show_step(1)
	hud.reset()
	var err := ""
	if hud.has_method("set_time"):
		err = "a challenge has no clock any more"
	elif not _shown_texts(hud).is_empty():
		err = "nothing of the HUD may be on screen while flying a challenge: %s" % [_shown_texts(hud)]
	hud.free()
	return err


func test_challenge_result_card_names_the_challenge_time_and_best_on_success() -> String:
	var ch := ChallengeCatalog.find("spot_juhu")
	var hud := _hud(ch)
	var run := TrainingLogic.new_run(ch)
	run.t = 187.0
	var sc := ChallengeScore.score(run)
	sc.merge({"best": 640, "new_best": true, "attempts": 1})
	hud.show_score(sc)
	var texts := _shown_texts(hud)
	var err := ""
	if not hud._result is ChallengeCard:
		err = "a finished challenge ends on the result card (ChallengeCard)"
	elif not "CHALLENGE COMPLETE" in texts or not str(ch.title) in texts:
		err = "the card says CHALLENGE COMPLETE and the challenge: %s" % [texts]
	elif not texts.any(func(t): return str(t).contains("3:07 flown")):
		err = "the card says the time flown (3:07): %s" % [texts]
	elif not texts.any(func(t): return str(t).begins_with("New personal best")):
		err = "a new best says so: %s" % [texts]
	elif _buttons_under(hud._result) != 3:
		err = "Try again, Full leaderboard and Menu"
	hud.free()
	return err


func test_challenge_report_marks_what_was_not_done_when_a_run_ends() -> String:
	var ch := ChallengeCatalog.find("spot_juhu")
	var hud := _hud(ch)
	var run := TrainingLogic.new_run(ch)
	run.step = 1  # the first step done, the second is where it ended
	var info := TrainingLogic.abort(run, "Touched down short of the threshold during step {n}.", "Hold the path.")
	info["time"] = 95.0
	hud.show_incomplete(info)
	var texts := _shown_texts(hud)
	var err := ""
	var want := ["NOT COMPLETED", "No score", "✓  " + str(ch.steps[0].title), "✗  " + str(ch.steps[1].title) + "   (not completed)",
		"○  " + str(ch.steps[2].title) + "   (not reached)", "1:35 flown", "Touched down short of the threshold during step 2."]
	for w in want:
		if err == "" and not w in texts:
			err = "'%s' missing from the not-completed report: %s" % [w, texts]
	if err == "" and _buttons_under(hud._result) != 2:
		err = "the not-completed card has Try again and Menu"
	hud.reset()  # F5: the report goes, the lesson card stays hidden
	if err == "" and (hud._result != null or hud._card.visible):
		err = "reset() must drop the report and keep the step card hidden"
	hud.free()
	return err


func test_challenge_crash_report_carries_the_same_and_leaves_the_buttons_to_the_crash_card() -> String:
	var ch := ChallengeCatalog.find("spot_juhu")
	var hud := _hud(ch)
	var run := TrainingLogic.new_run(ch)
	var info := TrainingLogic.abort(run, "You crashed during step {n}, {step}.", "")
	info["time"] = 12.0
	hud.show_ended(info)
	var texts := _shown_texts(hud)
	var err := ""
	for w in [str(ch.goal), "CRASHED", "No score", "✗  " + str(ch.steps[0].title) + "   (not completed)", "0:12 flown", "You crashed during step 1, Final."]:
		if err == "" and not w in texts:
			err = "'%s' missing from the crash report: %s" % [w, texts]
	if err == "" and _buttons_under(hud._result) != 0:
		err = "the crash card owns the buttons"
	elif err == "" and (hud._result.position.x > 100.0 or not is_instance_valid(hud._wrap)):
		err = "the crash report sits at the left, clear of the centred crash card"
	hud.reset()
	if err == "" and hud._result != null:
		err = "reset() must drop the crash report"
	hud.free()
	return err


func test_challenge_report_fits_every_ui_scale() -> String:
	# A 1920 x 1080 window at UI scale 100 / 125 / 150 / 200 % is 1920 / 1536 / 1280 / 960 wide in UI units; a 1280 x 720 one half that at 200 %.
	var wide := [1920.0, 1536.0, 1280.0, 960.0]
	for w in wide:
		if not ChallengeHud.is_wide(w):
			return "%d units are enough for two columns" % w
	if ChallengeHud.is_wide(640.0) or ChallengeHud.is_wide(800.0):
		return "a narrow window must use one column"
	if absf(ChallengeHud.scroll_height(300.0, 1080.0) - 300.0) > 0.01:
		return "a card that fits is not scrolled"
	if absf(ChallengeHud.scroll_height(900.0, 360.0) - 190.0) > 0.01:
		return "on a 360 unit window the middle gets what the title and buttons leave (190)"
	if ChallengeHud.scroll_height(900.0, 100.0) < 120.0:
		return "the middle never shrinks under 120 units"
	var ch := ChallengeCatalog.find("spot_juhu")
	var err := ""
	for ws in [Vector2(1920, 1080), Vector2(640, 360)]:
		var hud := ChallengeHud.new()
		hud.window_units = ws
		add_child(hud)
		hud.setup(ch, "off")
		hud.show_score({"total": 700, "stars": 2, "items": [], "time": 60.0, "new_best": true})
		var body: BoxContainer = (hud._result as ChallengeCard).body
		if body.vertical == ChallengeHud.is_wide(ws.x):
			err = "%s: two columns exactly when wide" % ws
		hud.free()
	return err


func test_challenge_score_and_clock_carry_the_time() -> String:
	var run := TrainingLogic.new_run(ChallengeCatalog.find("spot_juhu"))
	run.t = 61.4
	if absf(float(ChallengeScore.score(run).time) - 61.4) > 0.001:
		return "ChallengeScore.score() should carry the time flown"
	if ChallengeReport.clock(187.0) != "3:07" or ChallengeReport.clock(59.9) != "0:59" or ChallengeReport.clock(600.0) != "10:00":
		return "clock format m:ss"
	return ""


func test_challenge_start_shows_the_goal_once_as_a_toast() -> String:
	var others: Array = []  # a stack another suite left in the group would take the toast (show_intro uses the first one)
	for o in get_tree().get_nodes_in_group("notifications"):
		others.append(o)
		o.remove_from_group("notifications")
	var n := Notifications.new()
	add_child(n)
	var hud := _hud(ChallengeCatalog.find("spot_juhu"))
	var err := ""
	if n.has(ChallengeHud.INTRO_KEY):
		err = "no goal toast before the flight starts"
	hud.show_intro()
	if err == "" and not n.has(ChallengeHud.INTRO_KEY):
		err = "the goal should show as a toast when the flight starts"
	hud.show_intro()  # F5 inside its lifetime: the same card, not a second one
	if err == "" and n._cards.size() != 1:
		err = "one goal toast, got %d" % n._cards.size()
	if err == "" and not _shown_texts(hud).is_empty():
		err = "the toast is not part of the HUD"
	hud.free()
	n.free()
	for o in others:
		if is_instance_valid(o):
			o.add_to_group("notifications")
	return err
