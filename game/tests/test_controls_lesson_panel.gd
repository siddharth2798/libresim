extends "res://tests/controls_lesson_stage.gd"
## What the controls lesson puts on screen (stage: controls_lesson_stage.gd): few words, one thing at a time; what the control is
## for once it is done, the chain only behind Why?, the list folded into its pill, the device found or chosen and its words, the
## drag hint, and room for the aircraft at every window size.

const WORDS := 24  # on screen while practising with the keyboard, the most


## The words the player can read now, key caps and marks left out.
func _words() -> PackedStringArray:
	var out := PackedStringArray()
	for n in _l.ui.find_children("*", "", true, false):
		if (n is Label or n is Button) and (n as Control).is_visible_in_tree():
			for w in str(n.text).split(" ", false):
				if w.length() > 1 and w != w.to_upper():
					out.append(w)
	return out


func _hold_nose() -> void:
	_quiet()
	_press("pitch", -1.0, 2.2)
	_release()
	_press("pitch", 1.0, 2.2)
	_release()


func test_few_words_while_practising_and_no_line_said_twice() -> String:
	_start()
	_quiet()
	_press("pitch", 1.0, 1.0)
	var w := _words()
	if w.size() > WORDS:
		return "%d words while practising, at most %d: %s" % [w.size(), WORDS, " ".join(w)]
	if _l.ui.tags_shown().keys() != ["part"] or _l.ui.card.shows_use() or _l.ui.card.why_open() or _l.ui.pad.visible or _l.ui.list.unfolded():
		return "only the part is named, no chain, no picture of keys, the list folded: %s" % _l.ui.tags_shown()
	return ""


func test_done_says_what_it_is_for_and_why_opens_the_chain() -> String:
	_start()
	_hold_nose()
	var card := _l.ui.card
	if not card.shows_use() or card._keys.visible or card.demo_btn.visible or not card.why_btn.visible or card._use.text != "Nose up slows you down.\nNose down speeds you up.":
		return "both ways held: one line of use and Why? in place of the keys"
	if _words().size() > WORDS:
		return "%d words when done: %s" % [_words().size(), " ".join(_words())]
	card.why_btn.pressed.emit()
	_press("pitch", 1.0, 1.0)
	var chain: Array = card.links.map(func(p): return p.get_child(0).text)
	if not card.why_open() or chain[1] != "Yoke comes towards you" or card._lit != 5:
		return "Why? opens the chain, which follows the pilot: %s, %d lit" % [chain, card._lit]
	if not _l.ui.tags_shown().has("force") or not _l.ui.tags_shown().has("level"):
		return "with Why? open the push and the level line are named: %s" % _l.ui.tags_shown()
	_release()
	card.why_btn.pressed.emit()
	if card.why_open():
		return "Why? again closes it"
	card.why_btn.pressed.emit()
	card.next_btn.pressed.emit()
	if _l.cur != "bank" or card.why_open() or card.shows_use() or not card._keys.visible:
		return "the next control begins with its keys, Why? closed"
	_l.learn("nose")
	return "" if card._keys.visible and not card.shows_use() and card.ready_to_go and card.why_btn.visible else "a done control picked again can be practised, with Next still lit"


func test_the_bar_is_anchored_to_the_bottom_centre() -> String:
	_start()
	var c := _l.ui.card
	if c.anchor_left != 0.5 or c.anchor_right != 0.5 or c.anchor_top != 1.0 or c.anchor_bottom != 1.0 or c.grow_horizontal != Control.GROW_DIRECTION_BOTH:
		return "anchored to the bottom centre, growing both ways"
	if c.offset_left != 0.0 or c.offset_right != 0.0 or c.offset_top != c.offset_bottom or c.offset_bottom != -ControlLessonUi.BOTTOM:
		return "no old place left in its offsets: %s %s %s %s" % [c.offset_left, c.offset_right, c.offset_top, c.offset_bottom]
	return ""


func test_the_propeller_is_coloured_without_its_see_through_disc() -> String:
	_start()
	_l.learn("power", true)
	var parts := _l.picture.model.pivot_meshes("prop")
	var disc := parts.filter(func(m): return m.name.begins_with("prop_disc"))
	if disc.size() != 1 or not disc[0].material_override is ShaderMaterial:
		return "the disc keeps its own material (%d discs)" % disc.size()
	if not parts.any(func(m): return m.material_override == _l.picture.fx._hot):
		return "the blades are coloured"
	_l.learn("nose", true)
	return "" if disc[0].material_override is ShaderMaterial else "and still has it after the next control"


func test_the_mouse_on_a_chip_that_disappears_lets_go() -> String:
	_start()
	_quiet()
	_l.checks.mark_tried("nose", 1)
	var chip: HoldChip = _l.ui.card.buttons[-1]
	chip.toggle_mode = true  # stands for a pressed mouse, which headless has none of
	chip.button_pressed = true
	_l.ui.card.held.emit(-1, true)
	_run(2.2)
	if not _l.checks.is_tried("nose") or _l.ui.card._keys.visible:
		return "the mouse held 2 s on the last chip: done, the chips go"
	_run(1.5)
	return "" if _l.hand.push == 0 and absf(_l.held.att.y) < 2.0 else "and the control springs back: push %d, nose %.1f" % [_l.hand.push, _l.held.att.y]


func test_the_list_unfolds_from_its_pill_and_folds_on_a_pick() -> String:
	_start()
	var list := _l.ui.list
	if list.unfolded() or list.count.text != "1 of 7":
		return "folded, and it says which one: '%s'" % list.count.text
	list.head.pressed.emit()
	if not list.unfolded() or list.rows.size() != 7 or not list.finish_btn.is_visible_in_tree() or not list.change.is_visible_in_tree():
		return "a click shows the seven rows, the device and Finish lesson"
	list.rows["flaps"][0].pressed.emit()
	if list.unfolded() or _l.cur != "flaps" or list.count.text != "5 of 7":
		return "a pick folds it and goes there: %s '%s'" % [_l.cur, list.count.text]
	list.head.pressed.emit()
	list.finish_btn.pressed.emit()
	return "" if _l.mode == "result" and not list.unfolded() else "Finish lesson in the list ends it"


func test_the_device_is_found_and_the_pilots_choice_wins() -> String:
	_start()
	_l.ui.place(Vector2(1280, 720))
	if _l.device.kind != "keyboard" or _l.ui.notice.visible or _l.ui.pad.visible or _l.ui.card.buttons[1].say_text() != "Nose up":
		return "no pad: the keys, and no picture"
	CaptainDetect.pads_provider = func(): return [{"id": 0, "name": "Xbox Wireless Controller", "guid": "x"}]
	_l.pads_changed()
	if _l.device.kind != "joystick" or not _l.ui.notice.visible or _l.ui.notice.text.text != "Joystick found. The lesson now shows its moves." or not _l.ui.pad.visible:
		return "a pad plugged in: joystick, its picture, and it says so"
	if _l.ui.card.buttons[1].say_text() != "Pull the stick back" or _l.ui.card.buttons[1].key_text() != "STICK" or _l.ui.list.tag.text != "found automatically":
		return "the stick's words: '%s'" % _l.ui.card.buttons[1].say_text()
	if _l.ui.card.links[0].get_child(0).text != "Pull the stick back":
		return "the chain begins with the stick, not a key: '%s'" % _l.ui.card.links[0].get_child(0).text
	_run(6.2)
	if _l.ui.notice.visible or not _l.ui.banner.visible:
		return "the notice goes after 6 s, the drag hint comes back"
	_l.learn("power", true)
	if not _l.ui.card.buttons[1].stays:
		return "a throttle is moved and left, not held"
	_l.ui.notice.use_keys.emit()
	if _l.device.kind != "keyboard" or _l.device.auto or _l.ui.list.tag.text != "your choice" or _l.ui.card.buttons[1].say_text() != "More power" or _l.ui.pad.visible:
		return "Use keyboard instead: the keys, your choice"
	var table := InputBindings.defaults()
	InputProfiles.apply_to(table, InputProfiles.CAPTAIN_PACK)
	InputBindings.save_to(table, BINDINGS)
	CaptainDetect.bindings_path = BINDINGS
	CaptainDetect.pads_provider = func(): return [{"id": 0, "name": "TCA Sidestick X Copilot", "guid": "s"}, {"id": 1, "name": "TCA Q-Eng 1&2", "guid": "q"}]
	_l.pads_changed()
	if _l.device.kind != "keyboard" or _l.ui.notice.visible:
		return "the pilot's choice stays when a pad comes"
	_l.ui.list.choose.emit("auto")
	_l.learn("brakes", true)
	if _l.device.kind != "captain" or _l.ui.card.buttons[1].say_text() != "Squeeze the trigger" or _l.ui.pad.part != "trigger":
		return "Automatic: the Captain Pack, brakes on the trigger: '%s'" % _l.ui.card.buttons[1].say_text()
	_l.ui.list.choose.emit("joystick")
	return "" if _l.ui.card.buttons[1].say_text() == "Press the tops of the pedals" and _l.ui.pad.part == "pedals" else "a chosen joystick"


func test_the_drag_hint_shows_until_the_view_was_turned() -> String:
	_start()
	var b := _l.ui.banner
	_l.ui.place(Vector2(1280, 720))
	_drag(10.0)
	if not b.visible:
		return "the lesson begins with the hint, and a shaky click is not a drag"
	_drag(120.0)
	if b.visible or _l.picture.view.orbit.x == 0.0:
		return "the view was turned: the hint goes"
	_ts.restart()
	_l.set_process(false)
	if not b.visible:
		return "a restart: the hint is back"
	_l.ui.say_found("Joystick")
	if b.visible:
		return "the notice takes its place"
	_l.ui.close_notice()
	return "" if b.visible else "and gives it back"


## Lay the containers out now (the engine does it at the end of a frame, and a test has none): widths first, then the heights the
## wrapped text needs at those widths.
func _settle(vs: Vector2) -> void:
	var card: Control = _l.ui.card
	card.set_anchors_preset(Control.PRESET_TOP_LEFT)
	for i in 8:
		card.size = card.get_combined_minimum_size()
		card.position = Vector2((vs.x - card.size.x) * 0.5, vs.y - ControlLessonUi.BOTTOM - card.size.y)
		_l.ui.propagate_notification(Container.NOTIFICATION_SORT_CHILDREN)
		for l: Label in _l.ui.find_children("*", "Label", true, false):
			l.get_line_count()  # wraps the text at the width it has now
			l.update_minimum_size()
	_l.ui.place(vs)


## One state of the panels at one window size; "" when all of it fits. `share`: the least of the height the aircraft keeps.
func _fits(vs: Vector2, what: String, share: float) -> String:
	_settle(vs)
	var ui := _l.ui
	var all := Rect2(Vector2.ZERO, vs)
	var free := ui.free_rect()
	var bar := Rect2(ui.card.position, ui.card.size)
	var tops := {"list": ui.list, "hint": ui.banner, "notice": ui.notice, "picture": ui.pad}
	if free.size.x < vs.x * 0.55 or free.size.y < vs.y * share:
		return "%s, %s: the aircraft keeps too little room: %s" % [vs, what, free]
	if not all.encloses(bar) or bar.intersects(free):
		return "%s, %s: the bar %s leaves the window or covers the aircraft's room" % [vs, what, bar]
	for k in tops:
		if not tops[k].visible:
			continue
		var r := Rect2(tops[k].position, tops[k].size)
		if not all.encloses(r) or (r.intersects(free) and not (k == "list" and ui.list.unfolded())):
			return "%s, %s: the %s %s leaves the window or covers the aircraft's room %s" % [vs, what, k, r, free]
		for o in tops:
			if o != k and tops[o].visible and r.intersects(Rect2(tops[o].position, tops[o].size)):
				return "%s, %s: the %s and the %s overlap" % [vs, what, k, o]
	return ""


func test_panels_fit_every_window_and_leave_the_aircraft_room() -> String:
	_start()
	var ui := _l.ui
	ui.set_anchors_preset(Control.PRESET_TOP_LEFT)
	for vs: Vector2 in [Vector2(853, 480), Vector2(1280, 720), Vector2(1920, 1080), Vector2(2560, 1080)]:
		ui.size = vs
		ui._vs = Vector2.ZERO
		for kind in [ControlDevice.KEYBOARD, ControlDevice.JOYSTICK, ControlDevice.CAPTAIN]:
			_l.choose_device(kind)
			for c in _l.checks.controls:
				_l.checks.tried.clear()
				_l.learn(c.id, true)
				var bad := _fits(vs, "%s on the %s" % [c.id, kind], 0.55)
				if bad != "":
					return bad
				for p in c.parts:
					_l.checks.mark_tried(c.id, int(p.dir))
				ui.refresh(c.id)
				ui.card.open_why(true)
				bad = _fits(vs, "%s done, Why? open" % c.id, 0.3)
				if bad != "":
					return bad
			if ui.pad.visible != (kind != ControlDevice.KEYBOARD and not ui.compact):
				return "%s: a pad has its picture except on small screens" % vs
			ui.say_found("Captain Pack")
			var said := _fits(vs, "%s found" % kind, 0.3)
			ui.close_notice()
			if said != "":
				return said
		_l.choose_device(ControlDevice.KEYBOARD)
		ui.list.unfold(true)
		var list := _fits(vs, "list unfolded", 0.3)
		ui.list.unfold(false)
		if list != "":
			return list
	return ""
