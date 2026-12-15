extends Node
## The controls lesson played on a small stand-in for the flight scene (the nodes training/control_lesson.gd uses, with the real
## Cessna model): practise, switching by moving another control, the checks with a wrong and the right control, the result and
## its stars, Try again, and the panels at every window size. Time is stepped by hand.

const DT := 1.0 / 60.0
const STARS := "user://_test_controls_lesson_stars.json"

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
	if FileAccess.file_exists(STARS):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(STARS))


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
	for i in int(seconds / DT):
		_fdm._physics_process(DT)
		_l._process(DT)


func _press(prop: String, v: Variant, seconds := 1.2) -> void:
	Props.set_v("controls/" + prop, v)
	_run(seconds)


## Let go of everything, long enough for the next question.
func _release(seconds := 2.4) -> void:
	for p in ["pitch", "roll", "yaw", "brake_left", "brake_right"]:
		Props.set_v("controls/" + p, 0.0)
	_run(seconds)


const RIGHT := {"nose": {1: ["pitch", 1.0], -1: ["pitch", -1.0]}, "bank": {1: ["roll", 1.0], -1: ["roll", -1.0]},
	"rudder": {1: ["yaw", 1.0], -1: ["yaw", -1.0]}, "power": {1: ["throttle", 0.9], -1: ["throttle", 0.2]},
	"flaps": {1: ["flaps", 1], -1: ["flaps", 1]}, "trim": {1: ["pitch_trim", 0.3], -1: ["pitch_trim", -0.3]}, "brakes": {1: ["brake_left", 1.0]}}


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
	_release(0.5)
	_press("pitch", -1.0)
	if not _l.checks.tried.get("nose", {}).has(-1) or _l.checks.is_tried("nose"):
		return "one way tried: %s" % _l.checks.tried
	_release(0.5)
	_press("roll", 1.0)
	if _l.cur != "bank" or _l.held.att.x < 5.0 or _l.ui.card._title.text != "Bank left, bank right":
		return "moving the roll control switches to it: %s" % _l.cur
	var lit := 0
	for p in _l.ui.card.links:
		lit += int((p.get_theme_stylebox("panel") as StyleBoxFlat).bg_color.a > 0.5)
	if lit != 5:
		return "full control lights the whole chain: %d links" % lit
	var up := _l.picture.model.pivot_meshes("aileron_L")
	if up.is_empty() or up[0].material_override != _l.picture.fx._hot:
		return "the ailerons are coloured"
	if not _l.picture.model.pivot_meshes("elevator_L").all(func(m): return m.material_override == null):
		return "the elevator is plain again"
	return ""


func test_every_check_to_the_stars() -> String:
	_start()
	_l.check("nose", true)
	_run(0.3)
	if _l.ui.ask.request.text != "Make the nose go up" or not _l.ui.ask.visible or _l.ui.card.visible:
		return "asked in plain words: " + _l.ui.ask.request.text
	_press("yaw", 1.0, 0.4)
	if not _l.ui.ask.answer.text.contains("swing right") or _l.picture.shown.id != "rudder":
		return "the wrong control is named and shown: " + _l.ui.ask.answer.text
	_release()
	for c in _l.checks.controls:
		if c.id != "nose":
			_l.check(c.id, true)
			_run(0.3)
		for p in c.parts:
			var act: Array = RIGHT[c.id][int(p.dir)]
			_press(act[0], act[1], 0.3)
			if not _l.checks.results[c.id].get(int(p.dir), {}).get("ok", false):
				return "%s / %s: not taken as right: %s" % [c.id, p.say, _l.ui.ask.answer.text]
			_release()
		if not _l.checks.is_checked(c.id) or _l.mode != "done":
			return "%s should be done: %s" % [c.id, _l.mode]
	if _ts.run.step != 7 or _ts.result_kind != "":
		return "seven checks counted, no result yet: %d" % _ts.run.step
	_l.finish()
	if _ts.result_kind != "complete" or _ts.stars != 3 or _l._band == null:
		return "12 of 13 right first time: three stars, got %d (%s)" % [_ts.stars, _ts.result_kind]
	if int(FlightLogTraining.result_fields(_ts).stars) != 3:
		return "the flight log reads the same stars"
	_ts.restart()
	_l.set_process(false)
	return "" if _l.mode == "learn" and _l.checks.results.is_empty() and _ts.result_kind == "" and _ts.stars == 0 else "a restart begins again"


func _enter() -> void:
	var e := InputEventKey.new()
	e.keycode = KEY_ENTER
	e.pressed = true
	_l._input(e)


func test_enter_checks_but_not_while_typing_elsewhere_and_new_keys_show() -> String:
	_start()
	var box := LineEdit.new()
	_flight.get_node("UI").add_child(box)
	box.grab_focus()
	_enter()
	if _l.mode != "learn":
		return "Enter in another panel's text box is not the lesson's"
	box.release_focus()
	_enter()
	if _l.mode != "check":
		return "Enter starts the check"
	_l.hand.keys = {"pitch_up": [KeyBindings.spec(KEY_W)]}
	Props.set_v("input/bindings_rev", int(Props.get_v("input/bindings_rev", 0)) + 1)
	_l.learn("nose")
	return "" if _l.ui.card.buttons[1].key_text() == KeyText.of("pitch_up") else "a key changed during the lesson shows at the next control"


func test_finishing_early_gives_no_stars() -> String:
	_start()
	_l.finish()
	if _ts.result_kind != "" or _ts.stars != 0 or ControlResult.next_line(_l.checks) != "7 checks to go. Select a control to do its check.":
		return "nothing checked: not complete: '%s'" % ControlResult.next_line(_l.checks)
	_l.learn("flaps")
	return "" if _l._band == null and _l.ui.visible else "carrying on puts the panels back"


## Lay the containers out now (the engine does it at the end of a frame, and a test has none): widths first, then the heights the
## wrapped text needs at those widths, and the anchored panels take them.
func _settle(vs: Vector2) -> void:
	var rects := {_l.ui.card: Vector2(_l.ui.card.offset_left, vs.x + _l.ui.card.offset_right),
		_l.ui.ask: Vector2(_l.ui.ask.offset_left, vs.x + _l.ui.ask.offset_right)}
	for c: Control in rects:
		c.set_anchors_preset(Control.PRESET_TOP_LEFT)
	for i in 8:
		for c: Control in rects:
			var h := c.get_combined_minimum_size().y
			c.size = Vector2(rects[c].y - rects[c].x, h)
			c.position = Vector2(rects[c].x, vs.y - ControlLessonUi.BOTTOM - h if c == _l.ui.card else ControlLessonUi.SIDE)
		_l.ui.propagate_notification(Container.NOTIFICATION_SORT_CHILDREN)
		for l: Label in _l.ui.find_children("*", "Label", true, false):
			l.get_line_count()  # wraps the text at the width it has now
			l.update_minimum_size()
	_l.ui.list.reset_size()


func test_panels_fit_every_window_and_leave_the_aircraft_room() -> String:
	_start()
	for vs: Vector2 in [Vector2(853, 480), Vector2(1280, 720), Vector2(1920, 1080), Vector2(2560, 1080)]:
		_l.ui.set_anchors_preset(Control.PRESET_TOP_LEFT)
		_l.ui.size = vs
		for checking in [false, true]:
			_l.ui.show_mode(checking)
			_l.ui.card.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
			_l.ui.ask.set_anchors_preset(Control.PRESET_TOP_WIDE)
			_l.ui._vs = Vector2.ZERO
			_l.ui.place(vs)
			_settle(vs)
			var free := _l.ui.free_rect()
			var what := "%s %s" % [vs, "check" if checking else "practise"]
			if free.size.x < vs.x * 0.55 or free.size.y < vs.y * 0.3:
				return "%s: the aircraft keeps too little room: %s" % [what, free]
			var main: Control = _l.ui.ask if checking else _l.ui.card
			var r := Rect2(main.position, main.size)
			if r.intersects(Rect2(_l.ui.list.position, _l.ui.list.size)) or not Rect2(Vector2.ZERO, vs).encloses(r):
				return "%s: %s overlaps the list or leaves the window" % [what, r]
			if _l.ui.list.position.y + _l.ui.list.size.y > vs.y:
				return "%s: the list runs off the bottom" % what
	return ""
