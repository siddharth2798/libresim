extends Node
## UI plan C 4.6 and 4.8: the shared confirm card (ui/confirm_card.gd; FlyConfirm and the pause screen's questions build on
## it) and the shared result-card look (ui/result_card.gd: the lesson result, the challenge report, the crash card): a
## condensed headline, and exactly one filled button (Next lesson when there is one, else Try again; Restart on a crash).

var _nodes: Array[Node] = []


func teardown() -> void:
	for n in _nodes:
		if is_instance_valid(n):
			n.free()
	_nodes.clear()


func _keep(n: Node) -> Node:
	add_child(n)
	_nodes.append(n)
	return n


func _filled(row: Array) -> Array:
	return row.filter(func(b): return ScenicTheme.is_filled(b)).map(func(b): return b.text)


## Every Button under `n`, in tree order.
func _buttons(n: Node) -> Array:
	var out := []
	if n is Button:
		out.append(n)
	for c in n.get_children():
		out.append_array(_buttons(c))
	return out


func test_confirm_card_asks_with_go_back_first() -> String:
	var c: ConfirmCard = _keep(ConfirmCard.ask("Quit libresim?", "The flight ends.", "Quit game", ScenicTheme.BAD))
	if c.title_label.text != "Quit libresim?" or c.title_label.get_theme_font("font") != ScenicTheme.condensed():
		return "the title in condensed type"
	if c.reason_label.text != "The flight ends." or c.go_back_btn.text != "Go back" or c.action_btn.text != "Quit game":
		return "reason and the two buttons"
	if _filled([c.go_back_btn, c.action_btn]) != ["Quit game"]:
		return "only the action is filled: %s" % [_filled([c.go_back_btn, c.action_btn])]
	if c.go_back_btn.focus_next != c.go_back_btn.get_path_to(c.action_btn) or c.action_btn.focus_next != c.action_btn.get_path_to(c.go_back_btn):
		return "Tab stays on the two buttons"
	var got := []
	c.cancelled.connect(func(): got.append("no"))
	c.confirmed.connect(func(): got.append("yes"))
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	c._input(esc)
	c.action_btn.pressed.emit()
	return "" if got == ["no", "yes"] else "Esc is Go back, the action confirms: %s" % [got]


func test_fly_confirm_is_the_shared_card() -> String:
	var m: FlyConfirm = _keep(FlyConfirm.make(["Over maximum takeoff weight by 10 kg"] as Array[String]))
	if not (m is ConfirmCard) or m.fly_btn != m.action_btn or m.reason_labels.size() != 1 or m.title_label.text != "Fly anyway?":
		return "FlyConfirm builds on ConfirmCard"
	return "" if _filled([m.go_back_btn, m.fly_btn]) == [m.fly_btn.text] else "Fly anyway is the filled one"


func test_result_buttons_fill_exactly_one() -> String:
	var box: VBoxContainer = _keep(VBoxContainer.new())
	var row := ResultCard.buttons(box, [["Try again", func(): pass], ["Next lesson ▶", func(): pass], ["Menu", func(): pass]], 1)
	if row.size() != 3 or _filled(row) != ["Next lesson ▶"]:
		return "one filled button, at the index asked: %s" % [_filled(row)]
	var h := ResultCard.headline("742", ResultCard.SCORE)
	box.add_child(h)
	return "" if h.get_theme_font("font") == ScenicTheme.condensed() and h.get_theme_font_size("font_size") == ResultCard.SCORE else "the score in condensed type"


func test_lesson_result_fills_next_lesson_or_try_again() -> String:
	var hud: TrainingHud = _keep(TrainingHud.new())
	hud.setup(TrainingLogic.find("takeoff"), "full")
	var grade := {"stars": 2, "items": []}
	hud.show_result(grade, true)
	var with_next := _filled(_buttons(hud._result))
	hud.show_result(grade, false)
	var last := _filled(_buttons(hud._result))
	if with_next != ["Next lesson ▶"] or last != ["Try again"]:
		return "filled: with a next lesson %s, without %s" % [with_next, last]
	var title: Label = hud._result.get_child(0).get_child(0)
	return "" if title.get_theme_font("font") == ScenicTheme.condensed() else "the headline in condensed type"


func test_crash_card_fills_restart() -> String:
	var c: CrashScreen = _keep(CrashScreen.new())
	if c.buttons.size() != 3 or _filled(c.buttons) != [c.buttons[0].text] or not c.buttons[0].text.begins_with("Restart"):
		return "the crash card: Restart filled, then Watch replay and New flight: %s" % [c.buttons.map(func(b): return b.text)]
	return ""
