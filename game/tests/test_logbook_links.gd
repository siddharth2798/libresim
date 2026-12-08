extends Node
## How the Logbook is reached (ui/menu/pilot_flow.gd): the Logbook link beside the pilot chip on Home, the Logbook button of the pilot's
## edit sheet, Back returning to where it was opened, the pilot tiles' totals line and the Delete question naming the logbook.
## The start screen runs with dry_run over a scratch pilot list under user://_test_logbook_links_pilots/; nothing of the player's is touched.

const PILOTS := "user://_test_logbook_links_pilots/"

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
	PilotLegacy._remove(PILOTS.trim_suffix("/"))


func _key(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = true
	return e


func _open(names: Array = ["Asha", "Rohan"], files := {}) -> Control:
	_keep = {"setup": Session.setup, "skip": Session.skip_menu, "override": Session.interactive_override, "save": Session.save_path}
	PilotLegacy._remove(PILOTS.trim_suffix("/"))
	var st := PilotStore.new(PILOTS)
	for i in names.size():
		var id: String = st.create(names[i], PilotStore.COLORS[i][0]).id
		for f in files.get(names[i], {}):
			FileAccess.open(st.path_of(id, f), FileAccess.WRITE).store_string(files[names[i]][f])
	Pilots.use_store(st)
	Pilots.ask_override = 0
	Session.skip_menu = false
	Session.interactive_override = 0
	Session.save_path = ""
	_screen = load("res://ui/menu/start_screen.tscn").instantiate()
	add_child(_screen)
	_screen.dry_run = true
	return _screen


func _id(pilot_name: String) -> String:
	for p in Pilots.store.pilots:
		if p.name == pilot_name:
			return p.id
	return ""


func test_the_logbook_link_sits_beside_the_pilot_chip_on_home_only() -> String:
	_open()
	var bar = _screen.top_bar
	if not bar.logbook_btn.visible or bar.logbook_btn.text != "Logbook" or not bar.pilot_chip.visible:
		return "Home shows the pilot chip and the Logbook link"
	if not bar.logbook_btn in _screen.screen("home").outer or bar.ring.find(bar.logbook_btn) != bar.ring.find(bar.pilot_chip) + 1:
		return "the link is part of Home's Tab ring, right after the chip"
	_screen.go("saves")
	return "" if not bar.logbook_btn.visible else "the link belongs to Home, like the chip"


func test_the_logbook_link_opens_the_logbook_and_back_returns_home() -> String:
	_open()
	_screen.top_bar.logbook_btn.pressed.emit()
	if _screen.cur != "logbook":
		return "the link opens the logbook (cur=%s)" % _screen.cur
	var sheet: SheetFrame = _screen.screen("logbook")
	var page: LogbookPage = sheet.pages[0]
	if sheet.title.text != "Logbook" or page._who.text != Pilots.current().name:
		return "the sheet is the current pilot's (%s)" % page._who.text
	_screen._unhandled_key_input(_key(KEY_ESCAPE))
	return "" if _screen.cur == "home" else "Esc is Back (cur=%s)" % _screen.cur


func test_the_pilot_edit_sheet_opens_that_pilots_logbook_and_back_returns_to_the_tiles() -> String:
	_open(["Asha", "Rohan"], {"Rohan": {"logbook_totals.json": JSON.stringify(LogbookTotals.empty())}})
	_screen.go("pilots")
	var rohan := _id("Rohan")
	var flow: PilotFlow = _screen.pilot_flow
	flow.open_sheet(PilotSheet.edit_pilot(rohan))
	var sheet := flow.sheet
	if sheet.logbook_btn == null or not sheet.logbook_btn.visible:
		return "the edit sheet has a Logbook button"
	sheet.logbook_btn.pressed.emit()
	if flow.sheet != null or _screen.cur != "logbook" or flow.logbook_pilot != rohan:
		return "the button closes the sheet and opens Rohan's logbook (cur=%s)" % _screen.cur
	var page: LogbookPage = _screen.screen("logbook").pages[0]
	if page._who.text != "Rohan":
		return "the header names the pilot whose logbook it is: '%s'" % page._who.text
	_screen.screen("logbook").back_pressed.emit()
	if _screen.cur != "pilots":
		return "Back returns to where it was opened (cur=%s)" % _screen.cur
	var np := PilotSheet.new_pilot()
	flow.open_sheet(np)
	var ok := np.logbook_btn != null and not np.logbook_btn.visible
	flow.close_sheet()
	return "" if ok else "a new pilot has no logbook to open"


func test_the_tiles_show_each_pilots_hours_and_landings() -> String:
	var t := LogbookTotals.empty()
	t.n = 94
	t.air = int(38.2 * 3600.0)
	t.ld = 94
	_open(["Asha", "Rohan"], {"Asha": {"logbook_totals.json": JSON.stringify(t)}})
	_screen.go("pilots")
	var tiles: Array = _screen.screen("pilots").tiles
	if tiles[0].sub_label.text != "38.2 h · 94 landings" or tiles[1].sub_label.text != "New pilot":
		return "tiles: '%s' / '%s'" % [tiles[0].sub_label.text, tiles[1].sub_label.text]
	if not tiles[0].tooltip_text.contains("38.2 h"):
		return "the tooltip carries the whole line for a trimmed tile: '%s'" % tiles[0].tooltip_text
	return ""


func test_the_delete_question_says_the_logbook_goes_too() -> String:
	var src := FileAccess.get_file_as_string("res://ui/menu/pilot_flow.gd")
	return "" if src.contains("Their logbook,") else "the Delete pilot question must name the logbook"
