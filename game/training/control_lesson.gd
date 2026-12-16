class_name ControlLesson
extends Node
## "The controls", the first lesson (a lesson of kind "controls", started by training_session.gd): the aircraft hangs still in
## the sky (HeldAircraft) and the pilot learns one control at a time. Moving a control shows the part, the air, the push and
## what the aircraft does; moving another control switches to it. A direction is ticked off when the pilot holds it for
## ControlHold.HOLD_S without a break, from any device (ControlHand.holding()); when every direction is, the control is done,
## the card says what it is for and Next control lights up. Nothing moves on by itself. Who moves the controls is in
## ControlHand, what was done in ControlChecks, which device's moves the lesson shows in ControlDevice (found again on every
## joypad (dis)connection), the picture in ControlPicture, the panels in ControlLessonUi, the end in ControlResult.
## Keys: Enter = Next control (once done); Space = Show me; the flight controls as bound. While it runs, the camera rig's own
## code, the flight data and the 2D panel are off; leaving the lesson always loads a scene, so nothing is put back.

var session: TrainingSession
var fdm_node: FdmNode
var held: HeldAircraft
var checks: ControlChecks
var hand := ControlHand.new()
var hold := ControlHold.new()
var device := ControlDevice.new()
var picture := ControlPicture.new()
var ui: ControlLessonUi
var cur := ""
var mode := ""  # "learn" | "result"
var down: Array = []  # the directions held now
var _band: ResultBand
var _drag := false


static func begin(s: TrainingSession, f: FdmNode) -> ControlLesson:
	var c := ControlLesson.new()
	c.name = "ControlLesson"
	c.session = s
	c.fdm_node = f
	c.process_priority = 11  # after the aircraft and the camera rig
	s.add_child(c)
	return c


## Each (re)start: the aircraft was just placed in the air (flight.gd _reset).
func restart() -> void:
	if ui == null:
		_build(session.get_parent())
	checks.tried.clear()
	held = HeldAircraft.new(checks.data.get("tilt", {}))
	held.begin(fdm_node)
	fdm_node.held = held
	hand.restart(held)
	picture.view.jump()
	learn(checks.controls[0].id)


func _build(flight: Node) -> void:
	checks = ControlChecks.load_for(fdm_node.fdm.def)
	hand.setup(checks, flight.get_node_or_null("Controls") as KeyboardControls)
	hand.joy = flight.get_node_or_null("JoystickControls") as JoystickControls
	var rig: CameraRig = flight.get_node("Camera")
	rig.set_process(false)
	rig.set_process_unhandled_input(false)
	if rig._label != null:
		rig._label.visible = false  # the "Chase view" note of the start
	for n in ["Hud", "Panel"]:
		var o := flight.get_node("UI/" + n) as Control
		o.visible = false
		o.process_mode = Node.PROCESS_MODE_DISABLED
	ui = ControlLessonUi.new()
	flight.get_node("UI").add_child(ui)
	ui.setup(checks)
	picture.setup(flight.get_node("Aircraft"), ui, str(Graphics.preset) == "low")
	hand.turned.connect(func(d): ui.card.set_side(d))
	ui.picked.connect(learn)
	ui.finish.connect(finish)
	ui.card.show_me.connect(hand.show_me)
	ui.card.next.connect(next)
	ui.card.held.connect(hand.mouse)
	ui.list.choose.connect(choose_device)
	ui.notice.use_keys.connect(func(): choose_device(ControlDevice.KEYBOARD))
	Input.joy_connection_changed.connect(_on_joy)
	pads_changed()


func _on_joy(_device: int, _connected: bool) -> void:
	pads_changed()


func _exit_tree() -> void:
	if Input.joy_connection_changed.is_connected(_on_joy):
		Input.joy_connection_changed.disconnect(_on_joy)


## Look at the pads again (a joypad came or went): the lesson shows the found device's moves unless the pilot chose one.
func pads_changed() -> void:
	if device.refresh():
		_show_device()
		if device.kind != ControlDevice.KEYBOARD:
			ui.say_found(device.title())
		else:
			ui.close_notice()
	elif cur == "":
		ui.list.show_device(device)


## A pick from the Change menu or the notice's Use keyboard instead.
func choose_device(what: String) -> void:
	device.choose(what)
	ui.close_notice()
	_show_device()


func _show_device() -> void:
	ui.list.show_device(device)
	if cur != "":
		var c := checks.control(cur)
		ui.card.show_control(c, hand.keys, device)
		ui.pad.show_control(device, c, hand.keys)


## Practise control `id`; it shows itself once, unless the pilot's hand is on it already (`moved`).
func learn(id: String, moved := false) -> void:
	_drop_band()
	mode = "learn"
	cur = id
	hold.reset()
	var c := checks.control(id)
	hand.take(c, moved)
	picture.show_control(c)
	_show_device()
	ui.refresh(id)
	if not moved:
		hand.show_me()


## Next control, once this one is done: the next one not done yet, or the result when it was the last.
func next() -> void:
	if mode != "learn" or not checks.is_tried(cur):
		return
	var n := checks.next_open(cur)
	if n == "":
		finish()
	else:
		learn(n)


func _learn_step(dt: float) -> void:
	hand.take_over()
	var got := hand.moved()
	if not got.is_empty():
		if got[0] != cur:
			learn(got[0], true)
		hand.turn(got[1])
	down = hand.holding()
	for d in hold.step(down, dt):
		if checks.mark_tried(cur, d):
			session.run.step = checks.done_count()
			ui.refresh(cur)
	var p := hand.progress()
	ui.card.set_lit(0 if p < 0.06 else mini(5, 1 + int(p * 4.4)))
	ui.card.show_holds(hold, checks.tried.get(cur, {}), down)


## The result: stars once every control is done, else what is left.
func finish() -> void:
	_drop_band()
	mode = "result"
	down = []
	hand.rest()
	picture.fx.show_control({})
	ui.visible = false
	var stars := 0
	var run := session.run
	run.step = checks.done_count()
	run.rec["done_pct"] = checks.done_pct()
	if checks.all_done():
		stars = int(TrainingLogic.grade(run).stars)
		run.done = true
		session.stars = maxi(session.stars, stars)
		session.result_kind = "complete"
		TrainingLogic.save_stars(str(run.lesson.id), stars)
	var lessons := TrainingLogic.lessons_for(fdm_node.fdm.def.id)
	var has_next := not lessons.is_empty() and str(lessons[-1].id) != str(run.lesson.id)
	var open := checks.next_open(cur) if checks.is_tried(cur) else cur
	_band = ControlResult.build(checks, str(run.lesson.title), stars, has_next, {"practise": learn,
		"next": session._next_lesson, "menu": session._to_menu,
		"again": func(): learn(checks.controls[0].id if checks.all_done() or open == "" else open)})
	ui.get_parent().add_child(_band)
	_band.layout_for(_band.get_viewport_rect().size)
	Motion.appear(_band, false)
	_band.buttons[0].grab_focus.call_deferred()


func _drop_band() -> void:
	ui.visible = true
	if _band != null:
		_band.queue_free()
		_band = null


func _process(dt: float) -> void:
	if held == null or fdm_node.paused or fdm_node.replaying:
		return
	session.run.t += dt
	ui.tick(dt)
	hand.step(dt)
	if mode == "learn":
		_learn_step(dt)
	picture.update(dt, held, hand.dir, down, mode == "result")


func _input(e: InputEvent) -> void:
	if ui == null or not ui.is_visible_in_tree() or not e is InputEventKey or not e.pressed or e.echo or Props.get_b("ui/pause_open"):
		return
	if get_viewport().gui_get_focus_owner() != null:
		return  # somebody types or walks another panel (the Controls panel's search); the lesson's own buttons take no focus
	if e.keycode in [KEY_ENTER, KEY_KP_ENTER] and mode == "learn" and checks.is_tried(cur):
		next()
	elif e.keycode == KEY_SPACE and mode == "learn":
		hand.show_me()
	else:
		return
	get_viewport().set_input_as_handled()


## A drag anywhere off the panels turns the camera.
func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		_drag = e.pressed
	elif e is InputEventMouseMotion and _drag:
		picture.view.drag(e.relative)
