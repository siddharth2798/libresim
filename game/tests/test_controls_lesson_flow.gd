extends Node
## The controls lesson played on a small stand-in for the flight scene (the nodes training/control_lesson.gd uses, with the real
## Cessna model): practise, hold to tick off (keys, sticks, levers and pad buttons), switching by moving another control, Next
## control only once done and Finish on the last, the result and its stars, the device found or chosen and its words, and the
## panels at every window size. Time is stepped by hand.

const DT := 1.0 / 60.0
const STARS := "user://_test_controls_lesson_stars.json"
const BINDINGS := "user://_test_controls_lesson_pads.json"

var _flight: Node3D
var _fdm: FdmNode
var _ts: TrainingSession
var _l: ControlLesson
var _keep := {}


func teardown() -> void:
	if _flight != null:
		_flight.free()
		_flight = null
	if not _keep.is_empty():  # everything the held aircraft published goes, what was there before comes back
		for k in Props.dump():
			if not _keep.has(k):
				Props.erase(k)
		Props.restore(_keep)
		_keep = {}
	Session.end_lesson()
	TrainingLogic.save_path = ""
	CaptainDetect.pads_provider = Callable()
	CaptainDetect.bindings_path = ""
	for f in [STARS, BINDINGS]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(f))


func _start() -> void:
	_keep = Props.dump()
	TrainingLogic.save_path = STARS
	TrainingLogic.begin(TrainingLogic.find("controls"), "full")
	_flight = Node3D.new()
	_fdm = FdmNode.new()
	_fdm.name = "Fdm"
	_flight.add_child(_fdm)
	var model := AircraftModel.new()
	model.name = "Aircraft"
	_flight.add_child(model)
	var cam := CameraRig.new()
	cam.name = "Camera"
	_flight.add_child(cam)
	_ts = TrainingSession.new()
	_ts.name = "Training"
	_flight.add_child(_ts)
	var ui := CanvasLayer.new()
	ui.name = "UI"
	for n in ["Hud", "Panel"]:
		var c := Control.new()
		c.name = n
		ui.add_child(c)
	_flight.add_child(ui)
	add_child(_flight)
	_fdm.set_physics_process(false)
	cam.make_current()
	_fdm.place_airborne(0.0, 0.0, 760.0, 80.0, 90.0)
	model.build(_fdm)
	_ts.setup(_fdm, null, null)
	_ts.restart()
	_l = _ts._held
	_l.set_process(false)


func _run(seconds: float) -> void:
	for i in int(round(seconds / DT)):
		_fdm._physics_process(DT)
		_l._process(DT)


func _press(prop: String, v: Variant, seconds := 1.2) -> void:
	Props.set_v("controls/" + prop, v)
	_run(seconds)


## Let go of everything that springs back.
func _release(seconds := 0.3) -> void:
	for p in ["pitch", "roll", "yaw", "brake_left", "brake_right"]:
		Props.set_v("controls/" + p, 0.0)
	_run(seconds)


## Wait out Show me, which starts each control the lesson moves on to.
func _quiet() -> void:
	for i in 900:
		if not _l.hand.showing():
			return
		_run(DT)


const HOLD := {"nose": {1: ["pitch", 1.0], -1: ["pitch", -1.0]}, "bank": {1: ["roll", 1.0], -1: ["roll", -1.0]},
	"rudder": {1: ["yaw", 1.0], -1: ["yaw", -1.0]}, "power": {1: ["throttle", 0.9], -1: ["throttle", 0.2]},
	"flaps": {1: ["flaps", 1], -1: ["flaps", 0]}, "trim": {1: ["pitch_trim", 0.3], -1: ["pitch_trim", -0.3]}, "brakes": {1: ["brake_left", 1.0]}}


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
	_press("pitch", -1.0, 1.5)
	if _l.checks.is_tried("nose", -1) or _l.ui.card.buttons[-1].sub_text() != "Holding… 1.5 s":
		return "letting go starts the 2 s again, and it shows: '%s'" % _l.ui.card.buttons[-1].sub_text()
	_run(0.6)
	if not _l.checks.is_tried("nose", -1) or _l.checks.is_tried("nose") or _l.ui.card.buttons[-1].sub_text() != "✓ Held" or _l.ui.list.rows["nose"][1].text != "● ○":
		return "2 s held: ticked, its dot in the list filled: %s '%s'" % [_l.checks.tried, _l.ui.list.rows["nose"][1].text]
	_press("pitch", 0.4, 2.2)
	if _l.checks.is_tried("nose", 1):
		return "a stick under half way is not held"
	_release(0.3)
	_press("roll", 1.0)
	if _l.cur != "bank" or _l.held.att.x < 5.0 or _l.ui.card._title.text != "Bank left, bank right" or _l.ui.card._lit != 5:
		return "moving the roll control switches to it, full control lights the whole chain: %s" % _l.cur
	var up := _l.picture.model.pivot_meshes("aileron_L")
	var plain := _l.picture.model.pivot_meshes("elevator_L").all(func(m): return m.material_override == null)
	return "" if not up.is_empty() and up[0].material_override == _l.picture.fx._hot and plain else "the ailerons are coloured, the elevator plain"


func _enter() -> void:
	var e := InputEventKey.new()
	e.keycode = KEY_ENTER
	e.pressed = true
	_l._input(e)


func test_hold_every_control_then_next_and_finish_to_the_stars() -> String:
	_start()
	for c in _l.checks.controls:
		if _l.cur != c.id:
			return "Next control goes on to %s, not %s" % [c.id, _l.cur]
		_quiet()
		var last := _l.checks.next_open(c.id) == ""
		if _l.ui.card.next_btn.text != ("Finish lesson" if last else "Next control →"):
			return "%s: the button reads '%s'" % [c.id, _l.ui.card.next_btn.text]
		for p in c.parts:
			if _l.checks.is_tried(c.id) or _l.ui.card.ready_to_go or ScenicTheme.is_filled(_l.ui.card.next_btn):
				return "%s: not done yet, Next is dimmed" % c.id
			_l.ui.card.next_btn.pressed.emit()
			_enter()
			if _l.cur != c.id or _l.mode != "learn":
				return "%s: Next does nothing before the control is done" % c.id
			var act: Array = HOLD[c.id][int(p.dir)]
			_press(act[0], act[1], 2.2)
			if not _l.checks.is_tried(c.id, int(p.dir)):
				return "%s / %s: held 2.2 s, not ticked (%s)" % [c.id, p.say, _l.hand.holding()]
			_release()
		if not _l.ui.card.ready_to_go or not _l.ui.card._done.visible or not ScenicTheme.is_filled(_l.ui.card.next_btn):
			return "%s done: 'Done.' and a filled Next" % c.id
		_run(3.0)
		if _l.cur != c.id:
			return "%s: nothing moves on by itself" % c.id
		if c.id == "nose":
			_l.ui.card.next_btn.pressed.emit()
		else:
			_enter()
	if _l.mode != "result" or _ts.result_kind != "complete" or _ts.stars != 3 or _l._band == null or _ts.run.step != 7:
		return "Finish lesson on the last: complete, three stars, got %d (%s)" % [_ts.stars, _ts.result_kind]
	if int(FlightLogTraining.result_fields(_ts).stars) != 3:
		return "the flight log reads the same stars"
	_ts.restart()
	_l.set_process(false)
	return "" if _l.mode == "learn" and _l.checks.tried.is_empty() and _ts.result_kind == "" and _ts.stars == 0 else "a restart begins again"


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


func test_the_device_is_found_and_the_pilots_choice_wins() -> String:
	_start()
	if _l.device.kind != "keyboard" or _l.ui.notice.visible or _l.ui.card.buttons[1].say_text() != "Nose up":
		return "no pad: the keys"
	CaptainDetect.pads_provider = func(): return [{"id": 0, "name": "Xbox Wireless Controller", "guid": "x"}]
	_l.pads_changed()
	if _l.device.kind != "joystick" or not _l.ui.notice.visible or _l.ui.notice.text.text != "Joystick found. The lesson now shows its moves.":
		return "a pad plugged in: joystick, and it says so"
	if _l.ui.card.buttons[1].say_text() != "Pull the stick back" or _l.ui.card.buttons[1].key_text() != "STICK" or _l.ui.list.tag.text != "found automatically":
		return "the stick's words: '%s'" % _l.ui.card.buttons[1].say_text()
	_run(6.2)
	if _l.ui.notice.visible or _l.ui.banner.visible == _l.ui.compact:
		return "the notice goes after 6 s, the banner comes back"
	_l.ui.notice.use_keys.emit()
	if _l.device.kind != "keyboard" or _l.device.auto or _l.ui.list.tag.text != "your choice" or _l.ui.card.buttons[1].say_text() != "Nose up":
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


## Lay the containers out now (the engine does it at the end of a frame, and a test has none): widths first, then the heights the
## wrapped text needs at those widths, and the anchored card takes them.
func _settle(vs: Vector2) -> void:
	var card: Control = _l.ui.card
	var x := Vector2(card.offset_left, vs.x + card.offset_right)
	card.set_anchors_preset(Control.PRESET_TOP_LEFT)
	for i in 8:
		var h := card.get_combined_minimum_size().y
		card.size = Vector2(x.y - x.x, h)
		card.position = Vector2(x.x, vs.y - ControlLessonUi.BOTTOM - h)
		_l.ui.propagate_notification(Container.NOTIFICATION_SORT_CHILDREN)
		for l: Label in _l.ui.find_children("*", "Label", true, false):
			l.get_line_count()  # wraps the text at the width it has now
			l.update_minimum_size()
	_l.ui.list.reset_size()
	_l.ui.pad.reset_size()


func test_panels_fit_every_window_and_leave_the_aircraft_room() -> String:
	_start()
	for p in _l.checks.control("nose").parts:
		_l.checks.mark_tried("nose", int(p.dir))
	_l.learn("nose", true)  # the tallest card: done, with its green line
	for vs: Vector2 in [Vector2(853, 480), Vector2(1280, 720), Vector2(1920, 1080), Vector2(2560, 1080)]:
		_l.ui.set_anchors_preset(Control.PRESET_TOP_LEFT)
		_l.ui.size = vs
		_l.ui.card.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		_l.ui._vs = Vector2.ZERO
		_l.ui.place(vs)
		_settle(vs)
		_l.ui.place(vs)
		var free := _l.ui.free_rect()
		if free.size.x < vs.x * 0.55 or free.size.y < vs.y * 0.3:
			return "%s: the aircraft keeps too little room: %s" % [vs, free]
		var r := Rect2(_l.ui.card.position, _l.ui.card.size)
		var list := Rect2(_l.ui.list.position, _l.ui.list.size)
		if r.intersects(list) or not Rect2(Vector2.ZERO, vs).encloses(r):
			return "%s: the card %s overlaps the list or leaves the window" % [vs, r]
		if list.end.y > vs.y:
			return "%s: the list runs off the bottom" % vs
		if _l.ui.pad.visible == _l.ui.compact:
			return "%s: the device picture shows except on small screens" % vs
		var pad := Rect2(_l.ui.pad.position, _l.ui.pad.size)
		if _l.ui.pad.visible and (pad.intersects(free) or pad.intersects(r) or not Rect2(Vector2.ZERO, vs).encloses(pad)):
			return "%s: the device picture %s covers the aircraft's room %s or the card" % [vs, pad, free]
	return ""
