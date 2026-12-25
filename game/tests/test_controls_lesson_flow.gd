extends "res://tests/controls_lesson_stage.gd"
## The controls lesson played through (stage: controls_lesson_stage.gd): practise, hold to tick off (keys, sticks, levers and pad
## buttons), switching by moving another control, Next and Skip, Finish on the last, and the result and its stars. What the
## panels say and where they are: test_controls_lesson_panel.gd.


func test_practice_shows_itself_then_follows_the_pilot() -> String:
	_start()
	if _l.mode != "learn" or _l.cur != "nose" or not _l.hand.showing() or _fdm.held == null:
		return "starts with the nose, showing itself, held still"
	_run(1.2)
	if _l.held.att.y < 5.0 or Props.get_f("controls/pitch") != 0.0 or not _l.checks.tried.is_empty():
		return "Show me lifts the nose without the pilot, and ticks nothing: %.1f" % _l.held.att.y
	_press("pitch", -1.0)
	if _l.hand.showing() or _l.held.att.y > 0.0:
		return "the pilot takes over: %.1f" % _l.held.att.y
	_release(0.3)  # 1.2 s held, let go, then 1.5 s: never 2 s without a break
	var chip: HoldChip = _l.ui.card.buttons[-1]
	if chip.sub_text() != "" or chip.fill_share() != 0.0:
		return "let go: the fill is gone and the chip says only the move: '%s'" % chip.sub_text()
	_press("pitch", -1.0, 1.5)
	if _l.checks.is_tried("nose", -1) or chip.sub_text() != HoldChip.HOLDING or absf(chip.fill_share() - 0.75) > 0.03:
		return "letting go starts the 2 s again, and it shows: '%s' %.2f" % [chip.sub_text(), chip.fill_share()]
	_run(0.6)
	if not _l.checks.is_tried("nose", -1) or _l.checks.is_tried("nose") or chip.sub_text() != "✓ Done" or _l.ui.list.rows["nose"][1].text != "● ○":
		return "2 s held: ticked, its dot in the list filled: %s '%s'" % [_l.checks.tried, _l.ui.list.rows["nose"][1].text]
	_press("pitch", 0.4, 2.2)
	if _l.checks.is_tried("nose", 1):
		return "a stick under half way is not held"
	_release(0.3)
	_press("roll", 1.0)
	if _l.cur != "bank" or _l.held.att.x < 5.0 or _l.ui.card.buttons[1].say_text() != "Bank right" or _l.ui.card._lit != 5:
		return "moving the roll control switches to it, full control lights the whole chain: %s" % _l.cur
	var up := _l.picture.model.pivot_meshes("aileron_L")
	var plain := _l.picture.model.pivot_meshes("elevator_L").all(func(m): return m.material_override == null)
	return "" if not up.is_empty() and up[0].material_override == _l.picture.fx._hot and plain else "the ailerons are coloured, the elevator plain"


func test_hold_every_control_then_next_and_finish_to_the_stars() -> String:
	_start()
	var ids: Array = _l.checks.controls.map(func(c): return c.short)
	for i in _l.checks.controls.size():
		var c: Dictionary = _l.checks.controls[i]
		var next: Button = _l.ui.card.next_btn
		if _l.cur != c.id:
			return "Next goes on to %s, not %s" % [c.id, _l.cur]
		_quiet()
		for p in c.parts:
			if _l.checks.is_tried(c.id) or _l.ui.card.ready_to_go or ScenicTheme.is_filled(next) or next.text != "Skip":
				return "%s: not done yet, a plain Skip: '%s'" % [c.id, next.text]
			_enter()
			if _l.cur != c.id or _l.mode != "learn":
				return "%s: Enter does nothing before the control is done" % c.id
			var act: Array = HOLD[c.id][int(p.dir)]
			_press(act[0], act[1], 2.2)
			if not _l.checks.is_tried(c.id, int(p.dir)):
				return "%s / %s: held 2.2 s, not ticked (%s)" % [c.id, p.say, _l.hand.holding()]
			_release()
		var want := "Finish lesson" if i == ids.size() - 1 else "Next: %s →" % ids[i + 1]
		if not _l.ui.card.ready_to_go or not _l.ui.card.shows_use() or not ScenicTheme.is_filled(next) or next.text != want:
			return "%s done: what it is for and a filled '%s', got '%s'" % [c.id, want, next.text]
		_run(3.0)
		if _l.cur != c.id:
			return "%s: nothing moves on by itself" % c.id
		if c.id == "nose":
			next.pressed.emit()
		else:
			_enter()
	if _l.mode != "result" or _ts.result_kind != "complete" or _ts.stars != 3 or _l._band == null or _ts.run.step != 7:
		return "Finish lesson on the last: complete, three stars, got %d (%s)" % [_ts.stars, _ts.result_kind]
	if int(FlightLogTraining.result_fields(_ts).stars) != 3:
		return "the flight log reads the same stars"
	_ts.restart()
	_l.set_process(false)
	return "" if _l.mode == "learn" and _l.checks.tried.is_empty() and _ts.result_kind == "" and _ts.stars == 0 else "a restart begins again"


func test_skip_leaves_a_control_for_later_and_ticks_nothing() -> String:
	_start()
	_l.ui.card.next_btn.pressed.emit()
	if _l.cur != "bank" or not _l.checks.tried.is_empty():
		return "Skip goes on to the next one and ticks nothing: %s %s" % [_l.cur, _l.checks.tried]
	for c in _l.checks.controls:
		if c.id != "nose":
			for p in c.parts:
				_l.checks.mark_tried(c.id, int(p.dir))
	_l.learn("brakes")
	if _l.ui.card.next_btn.text != "Next: nose →":
		return "the skipped one comes round again: '%s'" % _l.ui.card.next_btn.text
	_enter()
	if _l.cur != "nose":
		return "Next leads back to the skipped one, not %s" % _l.cur
	_l.ui.card.next_btn.pressed.emit()
	return "" if _l.mode == "result" and _ts.stars == 0 and _ts.result_kind == "" else "skipping the last open one ends the lesson without stars"


func test_pad_buttons_and_the_list_jump_count_too() -> String:
	_start()
	_l.learn("brakes")
	_quiet()
	var joy := JoystickControls.new()
	joy.fake_buttons = {"brakes": true}
	_l.hand.joy = joy
	_run(2.2)
	_l.hand.joy = null
	joy.free()
	if not _l.checks.is_tried("brakes"):
		return "the pad's brakes button held 2 s ticks the brakes"
	_l.ui.list.rows["trim"][0].pressed.emit()  # a control picked in the list
	_quiet()
	_l.ui.card.held.emit(1, true)  # the mouse on the trim up chip
	_run(2.2)
	_l.ui.card.held.emit(1, false)
	return "" if _l.cur == "trim" and _l.checks.is_tried("trim", 1) else "picked in the list, the mouse held on a chip counts: %s" % _l.cur


func test_enter_not_from_a_text_box_new_keys_show_and_finishing_early_gives_no_stars() -> String:
	_start()
	_l.checks.tried["nose"] = {1: true, -1: true}
	var box := LineEdit.new()
	_flight.get_node("UI").add_child(box)
	box.grab_focus()
	_enter()
	if _l.cur != "nose":
		return "Enter in another panel's text box is not the lesson's"
	box.release_focus()
	_l.hand.keys = {"pitch_up": [KeyBindings.spec(KEY_W)]}
	Props.set_v("input/bindings_rev", int(Props.get_v("input/bindings_rev", 0)) + 1)
	_l.learn("nose")
	if _l.ui.card.buttons[1].key_text() != KeyText.of("pitch_up"):
		return "a key changed during the lesson shows at the next control"
	_l.checks.tried.clear()
	_l.finish()
	if _ts.result_kind != "" or _ts.stars != 0 or ControlResult.next_line(_l.checks) != "7 controls to go. Select one to practise it.":
		return "nothing done: not complete: '%s'" % ControlResult.next_line(_l.checks)
	_l.learn("flaps")
	return "" if _l._band == null and _l.ui.visible else "carrying on puts the panels back"
