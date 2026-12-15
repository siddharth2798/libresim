extends RefCounted
## The parts of the controls lesson that need no scene: its data (aircraft/c172/controls_lesson.json), the aircraft held still
## (fdm/held_aircraft.gd), which control was moved (training/control_motion.gd), the checks and their grade
## (control_checks.gd), key names in texts (key_text.gd), the trim keys every keyboard has, and the picture's maths.

const DT := 1.0 / 120.0
const REST := {"pitch": 0.0, "roll": 0.0, "yaw": 0.0, "power": 0.5, "flaps": 0.0, "trim": 0.0, "brake": 0.0}
const PATHS := ["pitch", "roll", "yaw", "throttle", "flaps", "pitch_trim", "brake_left", "brake_right"]
const TMP := "user://_test_controls_lesson_keys.json"

var _node: FdmNode
var _keep := {}


func teardown() -> void:
	if _node != null:
		_node.free()
		_node = null
	if not _keep.is_empty():  # everything the held aircraft published goes, what was there before comes back
		for k in Props.dump():
			if not _keep.has(k):
				Props.erase(k)
		Props.restore(_keep)
		_keep = {}
	if FileAccess.file_exists(TMP):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP))


func _data() -> Dictionary:
	return AircraftDef.load_def("c172").json(ControlChecks.FILE)


func _checks() -> ControlChecks:
	return ControlChecks.load_for(AircraftDef.load_def("c172"))


## A Cessna held at 1,000 m, heading 080, 90 kt, with the controls at rest.
func _held() -> HeldAircraft:
	_keep = Props.dump()
	for p in PATHS:
		Props.set_v("controls/" + p, 0 if p == "flaps" else 0.0)
	_node = FdmNode.new()
	_node.fdm = FDM.new()
	_node.fdm.set_airborne(0.0, 0.0, 1000.0, deg_to_rad(80.0), 46.0)
	_node._snap()
	var h := HeldAircraft.new()
	h.begin(_node)
	_node.held = h
	return h


func _fly(seconds: float) -> void:
	for i in int(seconds / DT):
		_node._physics_process(DT)


func test_lesson_data_is_complete() -> String:
	var d := _data()
	var seen := []
	var actions := KeyBindings.defaults()
	var surfaces: Dictionary = AircraftDef.load_def("c172").section("model").surfaces
	for c in d.get("controls", []):
		for k in ["id", "name", "short", "axis", "part", "does", "use", "tip", "parts", "look"]:
			if not c.has(k):
				return "control %s lacks %s" % [c.get("id", "?"), k]
		seen.append(c.axis)
		for p in c.parts:
			if not actions.has(p.action) or p.chain.size() != 5 or not int(p.dir) in [-1, 1]:
				return "%s / %s: a known action, five links and a direction" % [c.id, p.say]
			if not str(p.chain[0]).contains("{%s}" % p.action):
				return "%s: the first link names its key" % p.say
			for t in [p.ask, p.why]:
				if t.contains("{") or t.to_lower().contains("key"):
					return "the request must not give the key away: '%s'" % t
		for t in [c.does, c.use, c.tip] + c.parts.map(func(p): return p.chain[0]):
			for a in KeyText.actions(t):
				if not actions.has(a):
					return "unknown action {%s} in '%s'" % [a, t]
			for typed in ["PgUp", "PgDn", "Page Up", "Home", "↑", "↓", "←", "→"]:
				if t.contains(typed):
					return "a key typed into a text is wrong after a rebind: '%s'" % t
		for n in c.look.pivots:
			if not surfaces.has(n) and n != "prop":
				return "%s colours an unknown part %s" % [c.id, n]
	if seen.size() != HeldAircraft.AXES.size() or not HeldAircraft.AXES.all(func(a): return a in seen):
		return "one control per axis: %s" % [seen]
	var l := TrainingLogic.find("controls")
	if l.get("kind", "") != "controls" or TrainingLogic.lessons_for("c172")[0].id != "controls" or l.steps.size() != d.controls.size():
		return "the controls are the Cessna's first lesson, one step per control"
	return ""


func test_held_aircraft_stays_where_it_is_and_still_answers() -> String:
	var h := _held()
	var at := _node.position_enu()
	Props.set_v("controls/pitch", 1.0)
	_fly(3.0)
	var e := _node.fdm.euler()
	if not _node.position_enu().is_equal_approx(at):
		return "held still: it moved by %s" % [_node.position_enu() - at]
	if absf(rad_to_deg(e.y) - 15.0) > 1.0 or rad_to_deg(_node.fdm.fcs.elevator) > -20.0:
		return "yoke back: nose 15 deg up, elevator up: %.1f deg, elevator %.1f" % [rad_to_deg(e.y), rad_to_deg(_node.fdm.fcs.elevator)]
	if absf(Props.get_f("fdm/vs_mps")) > 0.01 or absf(wrapf(rad_to_deg(e.z) - 80.0, -180.0, 180.0)) > 0.1:
		return "no climb and no turn: vs %.2f, heading %.1f" % [Props.get_f("fdm/vs_mps"), rad_to_deg(e.z)]
	Props.set_v("controls/pitch", 0.0)
	_fly(3.0)
	if absf(h.att.y) > 0.5:
		return "let go, the nose comes back: %.1f deg" % h.att.y
	_node.held = null
	_fly(1.0)
	return "" if _node.position_enu().distance_to(at) > 20.0 else "not held any more, it flies on"


func test_bank_and_trim_stay_as_in_flight() -> String:
	var h := _held()
	Props.set_v("controls/roll", 1.0)
	_fly(1.0)
	Props.set_v("controls/roll", 0.0)
	_fly(2.0)
	var bank := h.att.x
	if bank < 20.0:
		return "the bank stays when the yoke is let go: %.1f deg" % bank
	h.level()
	_fly(3.0)
	if absf(h.att.x) > 1.0:
		return "level() rolls the wings level: %.1f deg" % h.att.x
	Props.set_v("controls/pitch_trim", 0.35)
	_fly(3.0)
	if absf(h.att.y - 9.0) > 0.7:
		return "trimmed nose up, hands off, it stays up: %.1f deg" % h.att.y
	h.demo = {"yaw": 1.0}
	_fly(2.0)
	if absf(h.att.z - 15.0) > 1.0 or Props.get_f("controls/yaw") != 0.0 or h.wanted(false).yaw != 0.0:
		return "a demo moves the aircraft, not the pilot's control: %.1f deg" % h.att.z
	_node.paused = true
	h.demo = {}
	_fly(1.0)
	return "" if absf(h.att.z - 15.0) < 1.0 else "paused, nothing moves"


func test_motion_names_the_control_that_moved() -> String:
	var m := ControlMotion.new()
	var held_key := REST.merged({"pitch": 1.0}, true)
	for i in 5:
		if not m.step(held_key).is_empty():
			return "a key held from before is no answer"
	for i in 3:
		m.step(REST)
	if not m.step(REST.merged({"roll": 0.3}, true)).is_empty():
		return "a small move is no answer"
	if m.step(REST.merged({"roll": -0.8}, true)) != ["roll", -1]:
		return "roll left"
	if m.step(REST.merged({"power": 0.65}, true)) != ["power", 1]:
		return "power by how far it moved, not by where it is"
	for i in ControlMotion.SETTLE + 2:
		m.step(REST.merged({"power": 0.65}, true))
	if m.step(REST.merged({"power": 0.65, "yaw": 0.6}, true)) != ["yaw", 1]:
		return "a throttle left where it is does not hide the rudder"
	if m.step(REST.merged({"power": 0.65, "flaps": 1.0}, true)) != ["flaps", 1]:
		return "flaps down one notch"
	return ""


func test_checks_ask_each_action_and_explain_mistakes() -> String:
	var c := _checks()
	c.start("nose")
	if c.part("nose").say != "Nose up" or c.is_checked("nose"):
		return "the check starts with its first action"
	var other := c.answer("nose", "rudder", 1)
	var way := c.answer("nose", "nose", -1)
	var mixed := c.answer("nose", "trim", 1)
	if other.right or not other.text.contains("swing right") or not way.text.begins_with("Right control, other way") or not mixed.text.contains("trim"):
		return "a wrong control says what it does: %s | %s | %s" % [other.text, way.text, mixed.text]
	var yes := c.answer("nose", "nose", 1)
	if not yes.right or c.part("nose").say != "Nose down" or ControlChecks.how(c.results["nose"][1]) != "4 tries":
		return "right, then on to the next action: %s" % [yes]
	c.remind("nose")
	c.answer("nose", "nose", -1)
	if not c.is_checked("nose") or ControlChecks.how(c.results["nose"][-1]) != "with a reminder" or c.next_after("nose") != "bank":
		return "both actions done: checked, on to the bank"
	c.start("nose")
	return "" if not c.is_checked("nose") and c.next_after("brakes") == "nose" else "repeating a check clears it"


func test_stars_count_what_was_right_first_time() -> String:
	var lesson := TrainingLogic.find("controls")
	var want := {0: 3, 2: 3, 3: 2, 6: 2, 7: 1, 13: 1}  # actions needing a reminder, of 13 -> stars (80 %, 50 %)
	for slips in want:
		var c := _checks()
		var left: int = slips
		for ctl in c.controls:
			c.start(ctl.id)
			for p in ctl.parts:
				if left > 0:
					c.remind(ctl.id)
					left -= 1
				c.answer(ctl.id, ctl.id, int(p.dir))
		var run := TrainingLogic.new_run(lesson)
		run.rec["first_try_pct"] = c.first_try_pct()
		if not c.all_checked() or int(TrainingLogic.grade(run).stars) != want[slips]:
			return "%d of 13 with a reminder: %d stars, want %d (%.0f %%)" % [slips, TrainingLogic.grade(run).stars, want[slips], c.first_try_pct()]
		if c.weakest().is_empty() != (slips == 0):
			return "the result names what took longer"
	return ""


func test_key_text_follows_the_bindings() -> String:
	var t := KeyBindings.defaults()
	if KeyText.of("pitch_up", t) != "↓" or KeyText.of("throttle_up", t) != "=" or KeyText.of("flaps_down", t) != "]" or KeyText.of("trim_up", t) != "Shift+↓":
		return "the key every keyboard has: %s %s %s %s" % [KeyText.of("pitch_up", t), KeyText.of("throttle_up", t), KeyText.of("flaps_down", t), KeyText.of("trim_up", t)]
	t.pitch_up = [KeyBindings.spec(KEY_W)]
	t.starter = []
	if KeyText.fill("Hold {pitch_up} or {starter}.", t) != "Hold W or no key set.":
		return "after a rebind: " + KeyText.fill("Hold {pitch_up} or {starter}.", t)
	return ""


func test_older_key_files_get_the_new_trim_keys() -> String:
	var old := KeyBindings.defaults()
	old.trim_up = [KeyBindings.spec(KEY_END), KeyBindings.spec(KEY_KP_1)]
	old.trim_down = [KeyBindings.spec(KEY_9)]
	FileAccess.open(TMP, FileAccess.WRITE).store_string(JSON.stringify({"version": 2, "keys": old}))
	var t := KeyBindings.load_from(TMP)
	if t.trim_up.size() != 3 or not KeyBindings.same(t.trim_up[2], KeyBindings.spec(KEY_DOWN, true)):
		return "untouched old trim keys take the new default: %s" % [t.trim_up]
	if t.trim_down.size() != 1 or int(t.trim_down[0].key) != KEY_9:
		return "a key the pilot chose stays: %s" % [t.trim_down]
	KeyBindings.save_to(old, TMP)  # saved by this version: Home alone is now a choice
	return "" if KeyBindings.load_from(TMP).trim_up.size() == 2 else "a new file is taken as it is"


func test_flaps_up_needs_flaps_down() -> String:
	if ControlHand.travel("flaps", 0.0, -1, 0.55, 0.0) != 0.0 or ControlHand.travel("flaps", 0.0, -1, 0.55, 1.0) != 1.0:
		return "flaps that were never down cannot come up"
	if not is_equal_approx(ControlHand.travel("power", 0.75, 1, 0.55, 0.0), 0.5) or ControlHand.travel("pitch", -1.0, 1, 0.55, 0.0) != 0.0:
		return "travel counts from rest, the way the control was moved"
	return ""


func test_air_bends_behind_the_hinge_and_the_camera_keeps_the_aircraft_in_view() -> String:
	var before := ControlFx.stream_point(Vector3(1, 0, 2), 4.0, "up", 0.4)
	var after := ControlFx.stream_point(Vector3(1, 0, 6), 4.0, "up", 0.4)
	var side := ControlFx.stream_point(Vector3(1, 0, 6), 4.0, "side", 0.4)
	if before != Vector3(1, 0, 2) or after.y <= 0.5 or side.x <= 1.5 or side.y != 0.0:
		return "straight before the hinge, bent after it: %s %s %s" % [before, after, side]
	var vs := Vector2(1280, 720)
	var full := ControlCamera.distance(3.5, vs, Rect2(Vector2.ZERO, vs))
	var half := ControlCamera.distance(3.5, vs, Rect2(260, 60, 1000, 360))
	if half < full * 1.8:
		return "half the height: nearly twice as far (%.1f, %.1f)" % [full, half]
	var off := ControlCamera.offset(full, vs, Rect2(640, 0, 640, 720))
	if off.x <= 0.0 or absf(off.y) > 0.001:
		return "the free part is at the right: the camera moves left: %s" % off
	var d := ControlCamera.turned(Vector3(0, 0, 5), Vector2(PI * 0.5, -9.0))
	return "" if absf(d.length() - 1.0) < 0.001 and d.y < 0.995 else "a drag never reaches straight up: %s" % d
