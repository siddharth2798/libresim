class_name ControlLesson
extends Node
## "The controls", the first lesson (a lesson of kind "controls", started by training_session.gd): the aircraft hangs still in
## the sky (HeldAircraft) and the pilot learns one control at a time. Practise: moving a control shows the part, the air, the
## push and what the aircraft does; moving another control switches to it. Check: one part per action, asked without naming the
## key; whatever the pilot moves is the answer, from any device. Who moves the controls is in ControlHand, what was done in
## ControlChecks, the picture in ControlPicture, the panels in ControlLessonUi, the end in ControlResult.
## Keys: Enter = Check, or the filled button; Space = Show me; the flight controls as bound. While it runs, the camera rig's
## own code, the flight data and the 2D panel are off; leaving the lesson always loads a scene, so nothing is put back.

const ANSWER_S := 1.9  # an answer shows on the aircraft this long

var session: TrainingSession
var fdm_node: FdmNode
var held: HeldAircraft
var checks: ControlChecks
var hand := ControlHand.new()
var picture := ControlPicture.new()
var ui: ControlLessonUi
var cur := ""
var mode := ""  # "learn" | "check" | "done" | "result"
var _band: ResultBand
var _wait := 0.0  # s left of an answer on show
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
	checks.results.clear()
	held = HeldAircraft.new(checks.data.get("tilt", {}))
	held.begin(fdm_node)
	fdm_node.held = held
	hand.restart(held)
	picture.view.jump()
	learn(checks.controls[0].id)


func _build(flight: Node) -> void:
	checks = ControlChecks.load_for(fdm_node.fdm.def)
	hand.setup(checks, flight.get_node_or_null("Controls") as KeyboardControls)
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
	ui.picked.connect(_pick)
	ui.finish.connect(finish)
	ui.card.show_me.connect(hand.show_me)
	ui.card.check.connect(func(): check(cur, true))
	ui.card.held.connect(hand.mouse)
	ui.ask.remind.connect(_remind)
	ui.ask.repeat.connect(func(): check(cur, true))
	ui.ask.check_next.connect(func(): check(checks.next_after(cur), true))
	ui.ask.practise_next.connect(func(): learn(checks.next_after(cur)))
	ui.ask.finish.connect(finish)


## A control chosen in the list: practise it, or check it when checking.
func _pick(id: String) -> void:
	if mode in ["check", "done"]:
		check(id)
	else:
		learn(id)


## Practise control `id`; it shows itself once, unless the pilot's hand is on it already (`moved`).
func learn(id: String, moved := false) -> void:
	_drop_band()
	mode = "learn"
	cur = id
	var c := checks.control(id)
	hand.take(c, moved)
	picture.show_control(c)
	ui.card.show_control(c, hand.keys, _stick())
	ui.show_mode(false)
	ui.refresh(id)
	if not moved:
		hand.show_me()


static func _stick() -> bool:
	return not Input.get_connected_joypads().is_empty()


func _learn_step() -> void:
	hand.take_over()
	var got := hand.moved()
	if not got.is_empty():
		if got[0] != cur:
			learn(got[0], true)
		hand.turn(got[1])
	var p := hand.progress()
	if p > 0.8 and hand.own and checks.mark_tried(cur, hand.dir):
		ui.refresh(cur)
	ui.card.set_lit(0 if p < 0.06 else mini(5, 1 + int(p * 4.4)))
	ui.card.set_pressed_dir(hand.pressed())


## Check control `id`. A check already done shows how it went, unless `again`.
func check(id: String, again := false) -> void:
	_drop_band()
	cur = id
	if again or not checks.is_checked(id):
		checks.start(id)
	ui.show_mode(true)
	_ask()


## The next part of the check, or how it went.
func _ask() -> void:
	var c := checks.control(cur)
	var p := checks.part(cur)
	_wait = 0.0
	hand.take(c)
	picture.show_control(c)
	mode = "check" if not p.is_empty() else "done"
	if p.is_empty():
		ui.ask.show_done(c, checks.results[cur], checks.control(checks.next_after(cur)))
	else:
		hand.dir = int(p.dir)
		var before: Variant = c.get("check_rest", {}).get(str(int(p.dir)))
		if before != null:  # flaps up can only be asked with the flaps down
			hand.put(c.axis, float(before))
		ui.ask.show_part(c, p, checks.results[cur])
	ui.refresh(cur)


func _remind() -> void:
	var p := checks.part(cur)
	checks.remind(cur)
	var text := "It is %s" % KeyText.of(p.action, hand.keys)
	if p.has("stick") and _stick():
		text += ", or %s" % p.stick
	ui.ask.say(text + ".", ScenicTheme.ACCENT)


func _check_step(dt: float) -> void:
	if _wait > 0.0:
		_wait -= dt
		if _wait <= 0.0:
			_ask()
		return
	var got := hand.moved()
	if got.is_empty():
		return
	var a := checks.answer(cur, got[0], got[1])
	_wait = ANSWER_S
	if a.right:
		ui.ask.right(checks.control(cur), checks.results[cur], a.text)
		hand.hold(got[1])  # a tap is enough: the aircraft shows the whole action
		ui.refresh(cur)
		session.run.step = checks.checked_count()
	else:
		hand.dir = got[1]
		picture.show_control(checks.control(got[0]))
		ui.ask.wrong(a.text)


## The result: stars once every check is done, else what is left.
func finish() -> void:
	_drop_band()
	mode = "result"
	hand.rest()
	picture.fx.show_control({})
	ui.visible = false
	var stars := 0
	var run := session.run
	run.step = checks.checked_count()
	run.rec["first_try_pct"] = checks.first_try_pct()
	if checks.all_checked():
		stars = int(TrainingLogic.grade(run).stars)
		run.done = true
		session.stars = maxi(session.stars, stars)
		session.result_kind = "complete"
		TrainingLogic.save_stars(str(run.lesson.id), stars)
	var lessons := TrainingLogic.lessons_for(fdm_node.fdm.def.id)
	var has_next := not lessons.is_empty() and str(lessons[-1].id) != str(run.lesson.id)
	_band = ControlResult.build(checks, str(run.lesson.title), stars, has_next, {"repeat": func(id): check(id, true),
		"next": session._next_lesson, "menu": session._to_menu,
		"again": func(): learn(checks.controls[0].id if checks.all_checked() else checks.next_after(cur))})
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
	hand.step(dt)
	match mode:
		"learn": _learn_step()
		"check": _check_step(dt)
	picture.update(dt, held, str(checks.control(cur).axis), hand.dir, mode == "result")


func _input(e: InputEvent) -> void:
	if ui == null or not ui.is_visible_in_tree() or not e is InputEventKey or not e.pressed or e.echo or Props.get_b("ui/pause_open"):
		return
	if get_viewport().gui_get_focus_owner() != null:
		return  # somebody types or walks another panel (the Controls panel's search); the lesson's own buttons take no focus
	if e.keycode == KEY_ENTER and mode == "learn":
		check(cur, true)
	elif e.keycode == KEY_ENTER and mode == "done":
		ui.ask.main_btn.pressed.emit()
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
