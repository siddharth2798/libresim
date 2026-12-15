class_name PilotFlow
extends Node
## The start screen's pilot flow (start_screen.gd owns one): which screen a launch opens on, picking a pilot, the New pilot / Edit
## pilot sheet over the tiles, and the "Delete <name>?" question. It talks to the Pilots autoload (core/pilots.gd) and to the
## "pilots" page it builds (ui/menu/pilots_page.gd); the host only shows screens (`go`, `screen`).
##   Launch: no pilot yet -> the opening story (welcome_flow.gd), then the tiles page with the New pilot sheet over it (no Cancel); pilots and none picked this launch ->
##   the tiles page; otherwise (tests, probes, command-line flights, coming back from a flight) -> home.

var host: Control  # start_screen.gd
var sheet: PilotSheet  # the open New / Edit pilot sheet, or null
var confirm: ConfirmCard  # the open "Delete?" question, or null
var logbook_pilot := ""  # whose logbook the Logbook sheet shows ("" = the current pilot)
var logbook_back := "home"  # where its Back goes
var leaderboard_back := "challenges"  # where the Leaderboard sheet's Back goes
var welcome: WelcomeFlow  # the opening story and the tour of the start screen (a new player, once)
var _board_start := ["", ""]  # challenge id and aircraft the next Leaderboard sheet opens on


## A flow for `host` (a child of it).
static func attach(host_: Control) -> PilotFlow:
	var f := PilotFlow.new()
	f.host = host_
	host_.add_child(f)
	f.welcome = WelcomeFlow.attach(host_)
	host_.top_bar.logbook_pressed.connect(f.open_logbook.bind(""))  # the Logbook link of the home screen
	return f


## The first screen of this start screen.
func start() -> void:
	if not Pilots.pick_required():
		host.go("home")
		return
	host.go("pilots")
	if Pilots.count() == 0:
		welcome.first_launch(func(): open_sheet(PilotSheet.first_pilot()))


## A question or sheet is open: nothing behind it may react (start_screen.modal_open).
func busy() -> bool:
	return sheet != null or confirm != null or welcome.busy()


## The screen `id` of this flow: "pilots" (the tiles), "logbook" (a pilot's logbook sheet, see open_logbook) or "leaderboard" (every
## pilot's challenge scores, see open_leaderboard).
func make_page(id := "pilots") -> Control:
	if id == "logbook":
		return _logbook_sheet()
	if id == "leaderboard":
		return _leaderboard_sheet()
	var p := PilotsPage.new()
	p.picked.connect(pick)
	p.add_requested.connect(func(): open_sheet(PilotSheet.new_pilot()))
	p.edit_requested.connect(func(id: String): open_sheet(PilotSheet.edit_pilot(id)))
	p.back_requested.connect(func():
		if Pilots.picked:  # chosen this launch: Esc goes back to where you were
			host.go("home"))
	return p


## The Logbook sheet of pilot `id` ("" = the current pilot), built afresh; Back (and Esc) return to the screen it was opened from.
func open_logbook(id: String) -> void:
	if busy() or host.modal_open():
		return
	var back: String = host.cur if host.cur != "logbook" else logbook_back
	logbook_back = back
	logbook_pilot = id
	var old = host.screen("logbook")
	if old != null:
		host._screens.erase("logbook")
		old.free()
	host.go("logbook")


func _logbook_sheet() -> SheetFrame:
	var sh := SheetFrame.new("Logbook", "Every flight of this pilot, newest first. Kept on this computer; nothing is sent anywhere.")
	var page := SheetFrame.make_page("res://ui/menu/logbook_page.gd")
	page.set("pilot_id", logbook_pilot)
	sh.add_page(page)
	sh.back_pressed.connect(func(): host.go(logbook_back))
	return sh


## The Leaderboard sheet (leaderboard_page.gd), built afresh on `challenge_id` ("" = the first) in `aircraft` ("" = the Free-flight
## aircraft); Back (and Esc) return to the screen it was opened from.
func open_leaderboard(challenge_id := "", aircraft := "") -> void:
	if busy() or host.modal_open():
		return
	leaderboard_back = host.cur if host.cur != "leaderboard" else leaderboard_back
	_board_start = [challenge_id, aircraft]
	var old = host.screen("leaderboard")
	if old != null:
		host._screens.erase("leaderboard")
		old.free()
	host.go("leaderboard")


func _leaderboard_sheet() -> SheetFrame:
	var sh := SheetFrame.new("Leaderboard", "Scores of the pilots on this computer. Every attempt flies the same wind and gusts.")
	var page := LeaderboardPage.new()
	page.challenge_id = _board_start[0]
	page.aircraft = _board_start[1]
	sh.add_page(page)
	sh.back_btn.text = "◀  Back"
	sh.back_pressed.connect(func(): host.go(leaderboard_back))
	return sh


## Fly as this pilot: their files are read (the screens built for the previous pilot are dropped), home opens.
func pick(id: String) -> void:
	if Pilots.switch_to(id):
		host.go("home")
		welcome.pilot_chosen()


func open_sheet(s: PilotSheet) -> void:
	if sheet != null or confirm != null:
		s.free()
		return
	sheet = s
	s.done.connect(_on_done.bind(s))
	s.cancelled.connect(close_sheet)
	s.delete_requested.connect(ask_delete)
	s.logbook_requested.connect(func(id: String):
		close_sheet()
		open_logbook(id))
	host.add_child(s)


func close_sheet() -> void:
	if sheet != null:
		sheet.queue_free()
		sheet = null
	var page: PilotsPage = host.screen("pilots")
	if page != null and page.is_visible_in_tree():
		page.focus_pilot(Pilots.current_id() if page._sel == "" else page._sel)


func _on_done(id: String, s: PilotSheet) -> void:
	var first := not s.can_cancel  # the very first pilot: nothing to go back to, fly as them
	close_sheet()
	if first:
		pick(id)
		return
	var page: PilotsPage = host.screen("pilots")
	if page != null:
		page.focus_pilot(id)


func ask_delete(id: String) -> void:
	var p := Pilots.store.get_pilot(id)
	if p.is_empty() or Pilots.count() <= 1 or confirm != null:
		return
	confirm = ConfirmCard.ask("Delete %s?" % p.name, "Their logbook, challenge scores, lesson progress, controls and saved flights are deleted from this computer. This cannot be undone.",
		"Delete pilot", ScenicTheme.BAD, [], "trash")
	confirm.name = "PilotDeleteConfirm"
	confirm.cancelled.connect(_close_confirm)
	confirm.confirmed.connect(_delete.bind(id))
	host.add_child(confirm)


func _delete(id: String) -> void:
	_close_confirm()
	Pilots.delete(id)
	close_sheet()


func _close_confirm() -> void:
	if confirm != null:
		confirm.queue_free()
		confirm = null
