extends Node
## E2E start-screen test (no command-line flight options, so the start screen behaves
## as for a player). Configured by environment variables:
##   E2E_OUT=/tmp/e2e/run1  E2E_PHASE=1|2
## Phase 1: the home screen shows alone, Free flight opens the map with four tabs (every setup page renders,
## number keys open the tabs, Esc goes back home), Training / Saved flights / Controls /
## Options open with a Back button, then a VAPO / Overcast / 07:30 setup is chosen and FLY
## pressed; e2e_menu_watch.gd checks the flight. Phase 2 (a new process): the start screen
## remembers that setup and the last choice (Training).

const SETUP := {"airport": "VAPO", "runway": "28", "start": "runway", "time_h": 7.5, "record": false}

var _s: Control
var checks: Array = []
var shots: Array = []
var out := ""


func check(name: String, ok: bool, detail := "") -> void:
	checks.append({"name": name, "ok": ok, "detail": detail})
	print("E2E %s %s: %s" % ["PASS" if ok else "FAIL", name, detail])


func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var p := out.path_join("shots/menu_%s.png" % name)
	get_viewport().get_texture().get_image().save_png(p)
	shots.append({"name": name, "path": p})


static func write(dir: String, tag: String, checks_: Array, shots_: Array) -> void:
	DirAccess.make_dir_recursive_absolute(dir.path_join("results"))
	var f := FileAccess.open(dir.path_join("results/%s.json" % tag), FileAccess.WRITE)
	f.store_string(JSON.stringify({"tag": tag, "scenario": tag, "checks": checks_, "shots": shots_, "metrics": {}}, "  "))
	f.close()


func _ready() -> void:
	out = OS.get_environment("E2E_OUT")
	if out == "":
		out = "/tmp/e2e"
	DirAccess.make_dir_recursive_absolute(out.path_join("shots"))
	var pilots := PilotStore.new("user://_e2e_pilots/")  # a scratch pilot: the player's own pilots and their files stay untouched
	if pilots.count() == 0:
		pilots.create("E2E", "blue")
	Pilots.use_store(pilots)
	Pilots.ask_override = 0  # no "Who's flying?" here: tests/test_pilots_page.gd covers it
	Updates.pem = ""  # no internet question over the menu and no look at GitHub: tests/test_update_ui.gd covers them
	Session.reload_for_pilot()
	_s = load("res://ui/menu/start_screen.tscn").instantiate()
	add_child(_s)
	await get_tree().create_timer(1.0).timeout
	if OS.get_environment("E2E_PHASE") == "2":
		await _phase2()
	else:
		await _phase1()


func _only_visible(id: String) -> bool:
	for k in _s._screens:
		if _s._screens[k].visible != (k == id):
			return false
	return true


func _press_key(code: Key, keep_focus := false) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = true
	if not keep_focus:
		get_viewport().gui_release_focus()
	Input.parse_input_event(e)
	await get_tree().process_frame
	var up := e.duplicate()  # buttons press on key release
	up.pressed = false
	Input.parse_input_event(up)
	await get_tree().process_frame
	await get_tree().process_frame


## The setup as the Fly bar says it (UI plan C: the sentence replaced the footer chips).
func _chips_text(flow: Control) -> String:
	return flow.fly_bar.sentence.get_parsed_text()


func _inside(c: Control) -> bool:
	return c.is_visible_in_tree() and get_viewport().get_visible_rect().encloses(c.get_global_rect())


func _phase1() -> void:
	var home: Control = _s.screen("home")
	check("home_first", _s.cur == "home" and _only_visible("home") and home._words.size() == 3, "screens built: %s" % [_s._screens.keys()])
	check("home_fits", home._words.all(func(c): return _inside(c)) and home._links.all(func(b): return _inside(b)), "words %s" % [home._words.map(func(c): return c.get_global_rect())])
	await shot("home")
	home._words[0].grab_focus()  # keyboard: Down / Up move between the words, Enter confirms
	await _press_key(KEY_DOWN, true)
	var down_ok: bool = get_viewport().gui_get_focus_owner() == home._words[1]
	await _press_key(KEY_UP, true)
	check("home_arrow_keys", down_ok and get_viewport().gui_get_focus_owner() == home._words[0], str(get_viewport().gui_get_focus_owner()))
	await _press_key(KEY_2)
	check("home_key_2_focuses_training", get_viewport().gui_get_focus_owner() == home._words[1], str(get_viewport().gui_get_focus_owner()))
	await _press_key(KEY_1)
	await _press_key(KEY_ENTER, true)
	check("home_enter_confirms", _s.cur == "flight", _s.cur)
	_s.go("home")
	home._words[0].pressed.emit()  # click Free flight
	await get_tree().process_frame
	var flow: Control = _s.screen("flight")
	check("free_flight_path", _s.cur == "flight" and _only_visible("flight") and flow != null and flow.panel.cur == "where", "cur %s" % _s.cur)
	check("choice_remembered", UserOptions.get_v("start_mode") == "flight", str(UserOptions.get_v("start_mode")))
	for i in FlowValues.KEYS.size():  # every setup page: its tab, the Paint sheet, the route editing
		var key: String = FlowValues.KEYS[i]
		flow.show_page(key)
		await get_tree().create_timer(0.8).timeout
		var pg: Control = flow.pages[key]
		check("page %d %s" % [i + 1, key], pg.is_visible_in_tree() and pg.get_child_count() > 0 and pg.size.y > 50.0,
			"children %d, size %s" % [pg.get_child_count(), pg.size])
		check("page %d Fly fits" % (i + 1), key == "livery" or _inside(flow.fly_btn), "fly %s" % flow.fly_btn.get_global_rect())  # the Paint sheet covers it
		await shot("page_%d" % (i + 1))
		if key in ["livery", "route"]:
			flow.go_back()
	for i in [2, 3, 0]:  # number keys open a tab
		await _press_key(KEY_1 + i)
		check("key %d opens tab %d" % [i + 1, i + 1], flow.panel.cur == flow.panel.TABS[i][0], "at %s" % flow.panel.cur)
	await _press_key(KEY_ESCAPE)  # Back from the setup returns to the home screen
	check("esc_back_home", _s.cur == "home" and _only_visible("home"), _s.cur)
	home._words[1].pressed.emit()  # click Training
	await get_tree().create_timer(0.8).timeout
	var tr: Control = _s.screen("training")
	check("training_path", _s.cur == "training" and _only_visible("training") and tr.primary_btn.text.contains("Start lesson"), _s.cur)
	check("start_lesson_visible", _inside(tr.primary_btn) and _inside(tr.back_btn), "start %s" % tr.primary_btn.get_global_rect())
	check("training_choice_remembered", UserOptions.get_v("start_mode") == "training", str(UserOptions.get_v("start_mode")))
	await shot("training")
	tr.back_btn.pressed.emit()
	for id in ["saves", "controls", "options"]:
		_s.go(id)
		await get_tree().create_timer(0.8).timeout
		var fr: Control = _s.screen(id)
		check("page %s" % id, _only_visible(id) and fr.pages[0].size.y > 50.0 and _inside(fr.back_btn), "size %s" % fr.pages[0].size)
		await shot(id)
	_s.go("home")
	Session.setup.merge(SETUP, true)
	Session.apply_weather_preset("Overcast")
	flow.refresh_chrome()  # the Fly bar's sentence carries the setup
	var summary := _chips_text(flow)
	check("summary_updates", summary.contains("VAPO") and summary.contains("overcast") and summary.contains("07:30"), summary)
	UserOptions.set_v("start_mode", "training")  # phase 2 checks that the home screen focuses it
	write(out, "menu_phase1", checks, shots)
	var w := Node.new()
	w.set_script(load("res://tests/e2e/e2e_menu_watch.gd"))
	w.set("out", out)
	get_tree().root.add_child(w)
	_s._fly()


func _phase2() -> void:
	var s: Dictionary = Session.setup
	check("remembers_airport", s.airport == "VAPO" and str(s.runway) == "28", "airport %s runway %s" % [s.airport, s.runway])
	check("remembers_weather", s.weather == "Overcast" and absf(float(s.cloud_cover) - 0.95) < 0.01, "weather %s cover %s" % [s.weather, s.cloud_cover])
	check("remembers_time", absf(float(s.time_h) - 7.5) < 0.01, "time_h %s" % s.time_h)
	var home: Control = _s.screen("home")
	check("home_focuses_last_choice", get_viewport().gui_get_focus_owner() == home._words[1], str(get_viewport().gui_get_focus_owner()))
	await shot("home_remembered")
	_s.go("flight")
	await get_tree().create_timer(0.5).timeout
	check("summary_shows_it", _chips_text(_s.screen("flight")).contains("VAPO"), _chips_text(_s.screen("flight")))
	await shot("remembered")
	UserOptions.set_v("start_mode", "flight")  # back to the default (tools/e2e.sh also restores options.cfg)
	write(out, "menu_phase2", checks, shots)
	get_tree().quit()
