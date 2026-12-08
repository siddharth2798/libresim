extends Node
## The New pilot / Edit pilot sheet and manage mode on the start screen (ui/menu/pilot_sheet.gd, pilot_flow.gd): the Add tile, name
## validation, no Cancel for the very first pilot, the migration of the player's old files into the first pilot, manage mode and the
## delete question. The tiles themselves are in test_pilots_page.gd. The start screen runs with dry_run; the pilot list is a scratch
## store (Pilots.use_store), nothing of the player's is touched.

const ROOT := "user://_test_pilot_sheet/"

var _keep := {}
var _screen: Control


func teardown() -> void:
	if _screen != null and is_instance_valid(_screen):
		_screen.free()
	_screen = null
	Pilots.reset_store()
	if not _keep.is_empty():
		Session.setup = _keep.setup
		Session.skip_menu = _keep.skip
		Session.interactive_override = _keep.override
		Session.save_path = _keep.save
		_keep = {}
	PilotLegacy._remove(ROOT.trim_suffix("/"))


## A start screen over a scratch store holding `names` (colours in swatch order). ask: the launch asks who is flying.
func _open(names: Array = ["Asha", "Rohan", "Meera"], ask := true, files := {}) -> Control:
	_keep = {"setup": Session.setup, "skip": Session.skip_menu, "override": Session.interactive_override, "save": Session.save_path}
	PilotLegacy._remove(ROOT.trim_suffix("/"))
	var st := PilotStore.new(ROOT)
	for i in names.size():
		var id: String = st.create(names[i], PilotStore.COLORS[i][0]).id
		for f in files.get(names[i], {}):
			var fa := FileAccess.open(st.path_of(id, f), FileAccess.WRITE)
			fa.store_string(files[names[i]][f])
			fa.close()
	Pilots.use_store(st)
	Pilots.ask_override = 1 if ask else 0
	Session.skip_menu = false
	Session.interactive_override = 0
	Session.save_path = ""
	_screen = load("res://ui/menu/start_screen.tscn").instantiate()
	add_child(_screen)
	_screen.dry_run = true
	return _screen


func _page() -> PilotsPage:
	return _screen.screen("pilots")


func _key(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = true
	return e


func _id(pilot_name: String) -> String:
	for p in Pilots.store.pilots:
		if p.name == pilot_name:
			return p.id
	return ""


# ---- the sheet ------------------------------------------------------------------------------------

func test_the_add_tile_opens_the_new_pilot_sheet_with_a_cancel() -> String:
	_open()
	_page().add_btn.pressed.emit()
	var s: PilotSheet = _screen.pilot_flow.sheet
	if s == null or not _screen.modal_open():
		return "the Add tile should open the New pilot sheet over the tiles"
	if s.title_label.text != "New pilot" or not s.cancel_btn.visible or s.create_btn.text != "Create pilot" or s.delete_btn.visible:
		return "sheet buttons: %s / cancel %s / %s" % [s.title_label.text, s.cancel_btn.visible, s.create_btn.text]
	if s.swatches.size() != 8 or s.name_edit.max_length != 16 or s.hint_label.text.find("Up to 16") < 0:
		return "8 swatches, 16 characters: %d / %d" % [s.swatches.size(), s.name_edit.max_length]
	if s.selected != "coral":  # Asha blue, Rohan green, Meera amber: the first swatch nobody has is coral
		return "the first colour nobody has is chosen to begin with (got %s)" % s.selected
	s.cancel_btn.pressed.emit()
	return "" if _screen.pilot_flow.sheet == null and Pilots.count() == 3 else "Cancel closes the sheet and adds nobody"


func test_create_refuses_empty_taken_and_long_names_and_accepts_a_good_one() -> String:
	_open()
	_page().add_btn.pressed.emit()
	var s: PilotSheet = _screen.pilot_flow.sheet
	for bad in ["", "   ", "asha", "ROHAN "]:
		s.name_edit.text = bad
		s.confirm()
		if Pilots.count() != 3 or s.hint_label.text == PilotSheet.HINT:
			return "'%s' must be refused with a message (count %d, message '%s')" % [bad, Pilots.count(), s.hint_label.text]
	s.name_edit.text = "x".repeat(40)
	s.name_edit.text = s.name_edit.text.left(s.name_edit.max_length)  # the field stops typing at 16
	s.confirm()
	if Pilots.count() != 4 or Pilots.store.get_pilot(_id("x".repeat(16))).is_empty():
		return "a 16 character name is fine (count %d)" % Pilots.count()
	return ""


func test_creating_a_pilot_in_the_sheet_keeps_you_on_the_tiles_with_the_new_one_focused() -> String:
	_open()
	_page().add_btn.pressed.emit()
	var s: PilotSheet = _screen.pilot_flow.sheet
	s.name_edit.text = "Nisha"
	s.swatches[5].pressed.emit()
	s.name_edit.text_submitted.emit("Nisha")  # Enter in the field
	var id := _id("Nisha")
	if id == "" or Pilots.store.get_pilot(id).color != "pink" or _screen.pilot_flow.sheet != null:
		return "Nisha should exist in pink and the sheet should be closed: %s" % [Pilots.store.get_pilot(id)]
	if _screen.cur != "pilots" or get_viewport().gui_get_focus_owner() != _page().tiles[3]:
		return "back on the tiles with Nisha focused (screen %s)" % _screen.cur
	return ""


func test_the_very_first_pilot_has_no_cancel_and_creating_goes_to_home() -> String:
	_open([])
	var s: PilotSheet = _screen.pilot_flow.sheet
	if _screen.cur != "pilots" or s == null:
		return "no pilot yet: the New pilot sheet opens at once (screen %s)" % _screen.cur
	if s.cancel_btn.visible:
		return "there is nothing to cancel back to"
	var esc := _key(KEY_ESCAPE)
	s._input(esc)
	_screen._unhandled_key_input(esc)
	if _screen.pilot_flow.sheet != s or _screen.cur != "pilots":
		return "Esc must not close the first sheet"
	s.name_edit.text = "Asha"
	s.confirm()
	if Pilots.count() != 1 or Pilots.current().get("name") != "Asha" or _screen.cur != "home" or not Pilots.picked:
		return "creating the first pilot flies as them: Home (screen %s, %s)" % [_screen.cur, Pilots.current()]
	return ""


func test_the_first_pilot_receives_the_players_old_files() -> String:
	PilotLegacy._remove(ROOT.trim_suffix("/"))
	DirAccess.make_dir_recursive_absolute(ROOT)
	var f := FileAccess.open(ROOT + "last_flight.json", FileAccess.WRITE)
	f.store_string('{"airport":"VAPO"}')
	f.close()
	_keep = {"setup": Session.setup, "skip": Session.skip_menu, "override": Session.interactive_override, "save": Session.save_path}
	Pilots.use_store(PilotStore.new(ROOT))
	Pilots.ask_override = 1
	Session.skip_menu = false
	Session.save_path = ""
	_screen = load("res://ui/menu/start_screen.tscn").instantiate()
	add_child(_screen)
	_screen.dry_run = true
	_screen.pilot_flow.sheet.name_edit.text = "Asha"
	_screen.pilot_flow.sheet.confirm()
	return "" if str(Session.setup.airport) == "VAPO" else "the old last_flight.json becomes Asha's and is loaded (airport %s)" % Session.setup.airport


# ---- manage and delete -----------------------------------------------------------------------------

func test_m_switches_to_manage_mode_where_a_tile_edits_instead_of_flies() -> String:
	_open()
	var p := _page()
	p.tiles[0].grab_focus()
	p._unhandled_key_input(_key(KEY_M))
	if not p.managing or p.title.text != "Manage pilots" or p.add_btn.visible or p.fly_btn.text != "Done":
		return "M should switch to manage mode (managing %s, '%s')" % [p.managing, p.title.text]
	p.tiles[1].pressed.emit()
	var s: PilotSheet = _screen.pilot_flow.sheet
	if s == null or s.title_label.text != "Edit pilot" or s.name_edit.text != "Rohan" or s.create_btn.text != "Save" or Pilots.picked:
		return "a tile in manage mode opens Rohan's Edit sheet and flies nobody"
	s.name_edit.text = "Ro"
	s.swatches[3].pressed.emit()
	s.confirm()
	var r: Dictionary = Pilots.store.get_pilot(_id("Ro"))
	if r.is_empty() or r.color != "coral" or _screen.pilot_flow.sheet != null or not p.managing:
		return "Save renames and recolours and stays in manage mode: %s" % [r]
	p.fly_btn.pressed.emit()  # Done
	return "" if not p.managing and p.title.text == "Who's flying?" else "Done leaves manage mode"


func test_edit_refuses_a_name_another_pilot_has() -> String:
	_open()
	_page().set_managing(true)
	_page().tiles[1].pressed.emit()
	var s: PilotSheet = _screen.pilot_flow.sheet
	s.name_edit.text = "asha"
	s.confirm()
	return "" if Pilots.store.get_pilot(_id("Rohan")).name == "Rohan" and s.hint_label.text.contains("already") else "renaming Rohan to Asha must be refused"


func test_delete_asks_first_and_says_what_goes_with_the_pilot() -> String:
	_open(["Asha", "Rohan"], true, {"Rohan": {"challenges.json": "{}"}})
	var id := _id("Rohan")
	var folder := Pilots.store.pilot_dir(id)
	_page().set_managing(true)
	_page().tiles[1].pressed.emit()
	var s: PilotSheet = _screen.pilot_flow.sheet
	if not s.delete_btn.visible:
		return "an Edit sheet offers Delete pilot while there is another pilot"
	s.delete_btn.pressed.emit()
	var q: ConfirmCard = _screen.pilot_flow.confirm
	if q == null or Pilots.count() != 2:
		return "Delete pilot must ask first and delete nothing yet"
	var said := q.title_text + " " + q.reason
	for need in ["Rohan", "logbook", "challenge scores", "controls", "saved flights", "cannot be undone"]:
		if not said.contains(need):
			return "the question should mention '%s': %s" % [need, said]
	q.cancelled.emit()
	if Pilots.count() != 2 or _screen.pilot_flow.confirm != null:
		return "Go back deletes nobody"
	s.delete_btn.pressed.emit()
	_screen.pilot_flow.confirm.confirmed.emit()
	if Pilots.count() != 1 or DirAccess.dir_exists_absolute(folder) or _screen.pilot_flow.sheet != null:
		return "the pilot and their folder are gone (count %d)" % Pilots.count()
	return "" if _page().tiles.size() == 1 else "the tiles follow the list"


func test_the_last_pilot_cannot_be_deleted_from_the_sheet() -> String:
	_open(["Asha"])
	_page().set_managing(true)
	_page().tiles[0].pressed.emit()
	var s: PilotSheet = _screen.pilot_flow.sheet
	if s.delete_btn.visible:
		return "the only pilot has no Delete button"
	_screen.pilot_flow.ask_delete(_id("Asha"))
	return "" if _screen.pilot_flow.confirm == null and Pilots.count() == 1 else "even asking directly must not delete the last pilot"


func test_deleting_the_current_pilot_makes_another_current_and_reloads() -> String:
	_open(["Asha", "Rohan"], true, {"Asha": {"last_flight.json": '{"airport":"VABB"}'}, "Rohan": {"last_flight.json": '{"airport":"VOMM"}'}})
	_page().tiles[0].pressed.emit()  # Asha flies
	_screen.go("pilots")
	_page().set_managing(true)
	_page().tiles[0].pressed.emit()
	_screen.pilot_flow.sheet.delete_btn.pressed.emit()
	_screen.pilot_flow.confirm.confirmed.emit()
	return "" if Pilots.current().get("name") == "Rohan" and str(Session.setup.airport) == "VOMM" else "Rohan takes over with his own files (%s, %s)" % [Pilots.current().get("name"), Session.setup.airport]
