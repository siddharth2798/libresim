extends Node
## The Challenges page of the start screen (ui/menu/challenges_page.gd): its own START CHALLENGE button, the chosen
## challenge on the bar, and starting a challenge with no help. Built headless (structure and behaviour).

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
	elif not t.primary_btn.visible or t.primary_btn.text.find("START CHALLENGE") < 0:
		err = "the bar needs a START CHALLENGE button, has '%s'" % t.primary_btn.text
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
			err = "START CHALLENGE should begin the crosswind challenge with no help (%s, %s, %s)" % [Session.training, Session.mode, Session.assist]
	_close(s)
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
