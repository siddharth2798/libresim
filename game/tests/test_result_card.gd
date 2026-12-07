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


## Dialogs option B "Badge header" (chosen 2026-12-08): a badge with the dialog's icon on top, the title and sentence
## centred, full-width buttons stacked with the action on top and Go back (Esc) under it; up and down walk the buttons.
func test_confirm_card_is_the_badge_layout() -> String:
	var c: ConfirmCard = _keep(ConfirmCard.ask("Restart the flight?", "You go back to where this flight started.", "Restart", ScenicTheme.WARN, [], "restart"))
	var col := c.title_label.get_parent()
	var badge := col.get_child(0) as DialogIcon
	if badge == null or badge.kind != "restart" or badge.tone != ScenicTheme.WARN:
		return "the badge first, with the dialog's icon and tone"
	if c.title_label.horizontal_alignment != HORIZONTAL_ALIGNMENT_CENTER or c.reason_label.horizontal_alignment != HORIZONTAL_ALIGNMENT_CENTER:
		return "title and sentence centred"
	if c.action_btn.get_index() > c.go_back_btn.get_index() or c.action_btn.get_parent() != col:
		return "the buttons stacked in the card's column, the action on top"
	var hint := c.go_back_btn.get_child(0) as Label if c.go_back_btn.get_child_count() > 0 else null
	if hint == null or hint.text != "Esc":
		return "Go back shows its Esc hint"
	if c.action_btn.focus_neighbor_bottom != c.action_btn.get_path_to(c.go_back_btn):
		return "down from the action reaches Go back"
	var ring := c.action_btn.get_theme_stylebox("focus") as StyleBoxFlat
	var quiet := c.go_back_btn.get_theme_stylebox("normal") as StyleBoxFlat
	if ring.border_color != Color.WHITE or quiet.border_color.s > 0.01:
		return "a white ring on the filled action; Go back has a plain hairline, not an accent border"
	var odd: DialogIcon = _keep(DialogIcon.new("nope"))
	return "" if "pad" in DialogIcon.KINDS and odd.kind == "warn" else "unknown icons fall back to the warning"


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
	var title: Label = (hud._result as ResultBand).title_label
	return "" if title.get_theme_font("font") == ScenicTheme.condensed() else "the headline in condensed type"


## Results option C ("Lower third", chosen 2026-12-08): the outcome sits in a band along the bottom with the flight visible
## above it; three columns when the window is wide, stacked (the middle scrolling) when it is narrow.
func test_result_band_sits_at_the_bottom_and_stacks_when_narrow() -> String:
	var band := ResultBand.new(ScenicTheme.OK)
	_keep(band)
	band.size = Vector2(1280, 720)
	band.eyebrow("Lesson complete")
	band.headline("Takeoff")
	band.middle.add_child(ResultBand.tile("Rotation", "56 kt", "good", ScenicTheme.OK))
	band.set_actions([["Next lesson ▶", func(): pass], ["Try again", func(): pass], ["Menu", func(): pass, "link"]], 0)
	band.layout_for(Vector2(1280, 720))
	if band.body.vertical or band._pad.anchor_top != 1.0 or band._pad.grow_vertical != Control.GROW_DIRECTION_BEGIN or band._line.position.y != 717.0:
		return "wide: three columns held to the bottom edge, growing upward; the colour line on the bottom edge (%s)" % [band._line.position]
	if band.mouse_filter != Control.MOUSE_FILTER_IGNORE or band._shade.position.y > 720.0 * (1.0 - ResultBand.SHADE_MIN) + 0.5:
		return "the flight above stays visible and clickable through; the shade covers at least the lower %d %%" % roundi(ResultBand.SHADE_MIN * 100.0)
	if _filled(band.buttons) != ["Next lesson ▶"] or band.buttons[2].flat != true:
		return "one filled button, Menu as a link"
	band.layout_for(Vector2(640, 360))
	if not band.body.vertical or band.scroll.vertical_scroll_mode != ScrollContainer.SCROLL_MODE_AUTO:
		return "narrow: the columns stack and the middle scrolls"
	return "" if band.is_processing() == false else "nothing runs per frame"


func test_crash_card_fills_restart() -> String:
	var c: CrashScreen = _keep(CrashScreen.new())
	if c.buttons.size() != 3 or _filled(c.buttons) != [c.buttons[0].text] or not c.buttons[0].text.begins_with("Restart"):
		return "the crash card: Restart filled, then Watch replay and New flight: %s" % [c.buttons.map(func(b): return b.text)]
	return ""
