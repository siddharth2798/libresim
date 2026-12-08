class_name LeaderboardOverlay
extends SheetFrame
## The leaderboard page over the challenge result card ("Full leaderboard", training/challenge_hud.gd): the same page as on the start
## screen (leaderboard_page.gd) in a sheet over the flight, with this challenge and aircraft chosen. Back (or Esc) closes it and the
## card is there again: nothing is loaded and the flight is not left. `closed` is emitted when it goes.

signal closed


## Open the page over `parent` (a full-screen Control of the flight's UI) on `challenge_id` flown in `aircraft`.
static func open(parent: Control, challenge_id: String, aircraft: String) -> LeaderboardOverlay:
	var o := LeaderboardOverlay.new()
	o.name = "LeaderboardOverlay"
	o.theme = MenuTheme.make()  # the flight's UI has no menu theme of its own
	o.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	o.title.text = "Leaderboard"
	o.prompt.text = "Scores of the pilots on this computer. Every attempt flies the same wind and gusts."
	o.back_btn.text = "◀  Back"
	var veil := ColorRect.new()  # the card behind must not show through the sheet's light dim
	veil.color = Color(0.02, 0.03, 0.05, 0.9)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	o.add_child(veil)
	o.move_child(veil, 0)
	var page := LeaderboardPage.new()
	page.challenge_id = challenge_id
	page.aircraft = aircraft
	o.add_page(page)
	o.back_pressed.connect(o.close)
	parent.add_child(o)
	return o


func close() -> void:
	closed.emit()
	queue_free()


func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_ESCAPE and is_visible_in_tree():
		close()
		get_viewport().set_input_as_handled()
