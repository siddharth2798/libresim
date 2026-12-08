extends Node
## Debug: screenshots of "Who's flying?" (needs a display): the tiles, manage mode, the New pilot sheet, the Edit sheet, the delete
## question and Home with the pilot chip. A scratch pilot list under user://_debug_pilots/; the player's pilots are never touched.
##   FREESIM_SIZE=1280x720   window size in pixels (the system scale is taken as 1)
##   FREESIM_UISCALE=200%    Auto | 100% | 125% | 150% | 200%
##   PILOTS=4                how many pilots (0 shows the first-launch sheet)
##   FREESIM_SHOTS=<dir>, FREESIM_TAG=<prefix>   where / how the files are named (<tag>pilots_<name>.png)

const ROOT := "user://_debug_pilots/"


func _ready() -> void:
	get_tree().create_timer(60.0).timeout.connect(get_tree().quit)
	var size := OS.get_environment("FREESIM_SIZE")
	if size.contains("x"):
		get_window().size = Vector2i(int(size.get_slice("x", 0)), int(size.get_slice("x", 1)))
	Session.skip_menu = false
	Session.interactive_override = 0
	Session.save_path = "user://_debug_pilots_last_flight.json"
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
	var names := ["Asha", "Rohan", "Meera", "Capt. Kiran", "Nisha"]
	for i in int(OS.get_environment("PILOTS") if OS.get_environment("PILOTS") != "" else "4"):
		st.create(names[i], PilotStore.COLORS[[0, 2, 1, 5, 4][i]][0])
	if st.count() > 1:
		st.mark_flown(st.pilots[0].id)
	Pilots.use_store(st)
	Pilots.ask_override = 1
	await get_tree().process_frame
	var s: Control = load("res://ui/menu/start_screen.tscn").instantiate()
	add_child(s)
	s.dry_run = true
	var vr := get_viewport().get_visible_rect()
	print("PILOTS window=%s ui_units=%s factor=%.2f" % [get_window().size, vr.size, get_window().content_scale_factor])
	await _wait(1.2)
	print("PILOTS screen=%s count=%d" % [s.cur, st.count()])
	await _shot("tiles")
	if st.count() > 0:
		s.screen("pilots").set_managing(true, true)
		await _wait(0.5)
		await _shot("manage")
		s.screen("pilots").set_managing(false, true)
		if st.can_add():
			s.screen("pilots").add_btn.pressed.emit()
			await _wait(0.6)
			s.pilot_flow.sheet.name_edit.text = "Nisha"
			s.pilot_flow.sheet.swatches[4].pressed.emit()
			await _wait(0.3)
			await _shot("new")
			s.pilot_flow.sheet.name_edit.text = "asha"
			s.pilot_flow.sheet.confirm()
			await _wait(0.3)
			await _shot("new_error")
			s.pilot_flow.sheet.cancel_btn.pressed.emit()
			await _wait(0.3)
		s.screen("pilots").set_managing(true, true)
		s.screen("pilots").tiles[1].pressed.emit()
		await _wait(0.6)
		await _shot("edit")
		s.pilot_flow.sheet.delete_btn.pressed.emit()
		await _wait(0.6)
		await _shot("delete")
		s.pilot_flow.confirm.cancelled.emit()
		s.pilot_flow.sheet.cancelled.emit()
		s.screen("pilots").set_managing(false)
		s.pilot_flow.pick(st.pilots[0].id)
		await _wait(0.8)
		await _shot("home")
	else:
		await _shot("first_sheet")
	PilotLegacy._remove(ROOT.trim_suffix("/"))
	DirAccess.remove_absolute(Session.save_path)
	get_tree().quit()


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout


func _shot(kind: String) -> void:
	await RenderingServer.frame_post_draw
	var out := OS.get_environment("FREESIM_SHOTS")
	if out == "":
		out = OS.get_user_data_dir()
	get_viewport().get_texture().get_image().save_png(out.path_join("%spilots_%s.png" % [OS.get_environment("FREESIM_TAG"), kind]))
