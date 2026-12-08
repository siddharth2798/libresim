extends Node
## Debug: screenshots of the pilot logbook (needs a display): the pilot tiles with their totals, Home with the Logbook link, the
## Logbook sheet over 40, 3 and 0 flights (first and last page), and the pilot edit sheet with its Logbook button. A scratch pilot
## list under user://_debug_logbook/; the player's pilots are never touched.
##   FREESIM_SIZE=1280x720   window size in pixels (the system scale is taken as 1)
##   FREESIM_UISCALE=200%    Auto | 100% | 125% | 150% | 200%
##   FREESIM_SHOTS=<dir>, FREESIM_TAG=<prefix>   where / how the files are named (<tag>logbook_<name>.png)

const ROOT := "user://_debug_logbook/"


func _ready() -> void:
	get_tree().create_timer(90.0).timeout.connect(get_tree().quit)
	var size := OS.get_environment("FREESIM_SIZE")
	if size.contains("x"):
		get_window().size = Vector2i(int(size.get_slice("x", 0)), int(size.get_slice("x", 1)))
	Session.skip_menu = false
	Session.interactive_override = 0
	Session.save_path = "user://_debug_logbook_last_flight.json"
	var choice := OS.get_environment("FREESIM_UISCALE")
	if choice != "":
		if get_window().size_changed.is_connected(UiScale.apply):
			get_window().size_changed.disconnect(UiScale.apply)
		UserOptions.set_v("ui_scale", choice)  # in memory only
		await get_tree().process_frame
		var f := UiScale.factor_for(Vector2(get_window().size), choice, 1.0)
		get_window().content_scale_factor = f
		UiScale.factor = f
		UiScale.changed.emit(f)
	PilotLegacy._remove(ROOT.trim_suffix("/"))
	var st := PilotStore.new(ROOT)
	for i in 3:
		st.create(["Asha", "Rohan", "Meera"][i], PilotStore.COLORS[[0, 2, 1][i]][0])
	Pilots.use_store(st)  # before _fill: the logbooks go into the scratch list's folders
	_fill(st.pilots[0].id, 40)
	_fill(st.pilots[1].id, 3)
	Pilots.ask_override = 1
	await get_tree().process_frame
	var s: Control = load("res://ui/menu/start_screen.tscn").instantiate()
	add_child(s)
	s.dry_run = true
	print("LOGBOOK window=%s ui_units=%s" % [get_window().size, get_viewport().get_visible_rect().size])
	await _wait(1.0)
	await _shot("tiles")
	s.pilot_flow.pick(st.pilots[0].id)
	await _wait(0.8)
	await _shot("home")
	for who in [[0, "40"], [1, "3"], [2, "0"]]:
		s.pilot_flow.open_logbook(st.pilots[who[0]].id)
		await _wait(0.8)
		await _shot("book_" + who[1])
		if who[0] == 0:
			var pg: LogbookPage = s.screen("logbook").pages[0]
			pg.go_to(1)
			await _wait(0.4)
			await _shot("book_40_page2")
			for k in 3:
				pg.go_to(1)
			await _wait(0.4)
			await _shot("book_40_last")
	s.go("pilots")
	s.screen("pilots").set_managing(true, true)
	s.pilot_flow.open_sheet(PilotSheet.edit_pilot(st.pilots[0].id))
	await _wait(0.6)
	await _shot("edit")
	PilotLegacy._remove(ROOT.trim_suffix("/"))
	DirAccess.remove_absolute(Session.save_path)
	get_tree().quit()


## `n` flights of every kind for the pilot folder `id`.
func _fill(id: String, n: int) -> void:
	var lb := Logbook.for_pilot(id)
	var ports := ["VAJJ", "VAPO", "VAAH", "VABB", "VOCI", "VAOZ"]
	for i in n:
		var o: String = ["Landed", "Landed", "Landed", "Crashed", "Abandoned"][i % 5]
		var e := {"d": "2026-%02d-%02dT%02d:%02d" % [1 + i % 12, 1 + i % 28, 8 + i % 12, (i * 7) % 60], "ac": "a320" if i % 4 == 3 else "c172",
			"from": ports[i % 6], "to": ports[(i + 1) % 6] if o == "Landed" else "", "air": 900 + i * 97, "tot": 1500 + i * 111, "ld": 1 + i % 3 if o == "Landed" else 0,
			"o": o, "m": "free"}
		if e.ld > 0:
			e.best = 90 + i * 3
			e.worst = 200 + i * 5
		if i % 6 == 2:
			e.m = "challenge"
			e.id = "xwind_pune"
			e.sc = 600 + i * 7
			e.st = 2
		elif i % 6 == 4:
			e.m = "lesson"
			e.id = "landing"
			e.st = 3
		lb.append(e)


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout


func _shot(kind: String) -> void:
	await RenderingServer.frame_post_draw
	var out := OS.get_environment("FREESIM_SHOTS")
	if out == "":
		out = OS.get_user_data_dir()
	get_viewport().get_texture().get_image().save_png(out.path_join("%slogbook_%s.png" % [OS.get_environment("FREESIM_TAG"), kind]))
