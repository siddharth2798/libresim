class_name PilotFlow
extends Node
## The start screen's pilot flow (start_screen.gd owns one): which screen a launch opens on, picking a pilot, the New pilot / Edit
## pilot sheet over the tiles, and the "Delete <name>?" question. It talks to the Pilots autoload (core/pilots.gd) and to the
## "pilots" page it builds (ui/menu/pilots_page.gd); the host only shows screens (`go`, `screen`).
##   Launch: no pilot yet -> the tiles page with the New pilot sheet over it (no Cancel); pilots and none picked this launch ->
##   the tiles page; otherwise (tests, probes, command-line flights, coming back from a flight) -> home.

var host: Control  # start_screen.gd
var sheet: PilotSheet  # the open New / Edit pilot sheet, or null
var confirm: ConfirmCard  # the open "Delete?" question, or null


## A flow for `host` (a child of it).
static func attach(host_: Control) -> PilotFlow:
	var f := PilotFlow.new()
	f.host = host_
	host_.add_child(f)
	return f


## The first screen of this start screen.
func start() -> void:
	if not Pilots.pick_required():
		host.go("home")
		return
	host.go("pilots")
	if Pilots.count() == 0:
		open_sheet(PilotSheet.first_pilot())


## A question or sheet is open: nothing behind it may react (start_screen.modal_open).
func busy() -> bool:
	return sheet != null or confirm != null


func make_page() -> PilotsPage:
	var p := PilotsPage.new()
	p.picked.connect(pick)
	p.add_requested.connect(func(): open_sheet(PilotSheet.new_pilot()))
	p.edit_requested.connect(func(id: String): open_sheet(PilotSheet.edit_pilot(id)))
	p.back_requested.connect(func():
		if Pilots.picked:  # chosen this launch: Esc goes back to where you were
			host.go("home"))
	return p


## Fly as this pilot: their files are read (the screens built for the previous pilot are dropped), home opens.
func pick(id: String) -> void:
	if Pilots.switch_to(id):
		host.go("home")


func open_sheet(s: PilotSheet) -> void:
	if sheet != null or confirm != null:
		s.free()
		return
	sheet = s
	s.done.connect(_on_done.bind(s))
	s.cancelled.connect(close_sheet)
	s.delete_requested.connect(ask_delete)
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
