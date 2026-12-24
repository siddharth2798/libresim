extends RefCounted
## The parts of the controls lesson that need no scene: its data (aircraft/c172/controls_lesson.json), the aircraft held still
## (fdm/held_aircraft.gd), which control was moved (training/control_motion.gd), hold to tick off (control_hold.gd), what is
## done and its grade (control_checks.gd), the device shown and its words (control_device.gd, input_profiles.gd), key names in
## texts (key_text.gd), the trim keys every keyboard has, and the picture's maths.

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
	var d := AircraftDef.load_def("c172").json(ControlChecks.FILE)
	var seen := []
	var actions := KeyBindings.defaults()
	var surfaces: Dictionary = AircraftDef.load_def("c172").section("model").surfaces
	for c in d.get("controls", []):
		for k in ["id", "name", "short", "axis", "part", "use", "tip", "parts", "look", "device"]:
			if not c.has(k):
				return "control %s lacks %s" % [c.get("id", "?"), k]
		seen.append(c.axis)
		if c.use.count("\n") != 1 or Array(c.use.split("\n")).any(func(t): return t.length() > 36) or c.tip.length() > 110:
			return "%s: what it is for in two short lines, and one line of tip" % c.id
		for dev in ["stick", "captain"]:
			if not ControlDevice.CHIPS.has(str(c.device.get(dev, ""))):
				return "%s: the %s picture has no part '%s'" % [c.id, dev, c.device.get(dev, "")]
		for p in c.parts:
			if not actions.has(p.action) or p.chain.size() != 5 or not int(p.dir) in [-1, 1]:
				return "%s / %s: a known action, five links and a direction" % [c.id, p.say]
			if not str(p.chain[0]).contains("{%s}" % p.action):
				return "%s: the first link names its key" % p.say
			for k in ["stick", "captain"]:
				if str(p.get(k, "")) == "" or str(p[k]).contains("{"):
					return "%s / %s: the move on the %s, in words" % [c.id, p.say, k]
		for t in [c.use, c.tip] + c.parts.map(func(p): return p.chain[0]):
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


func test_a_direction_ticks_after_two_seconds_held_without_a_break() -> String:
	var h := ControlHold.new()
	var ticked := []
	for i in 190:  # 1.9 s at 100 steps a second
		ticked += h.step([1], 0.01)
	if not ticked.is_empty() or absf(h.seconds(1) - 1.9) > 0.001:
		return "held 1.9 s: not yet (%.2f s)" % h.seconds(1)
	h.step([], 0.01)
	if h.seconds(1) != 0.0:
		return "letting go starts that direction again"
	for i in 190:
		ticked += h.step([1, -1], 0.01)
	ticked += h.step([1], 0.15)  # time, not steps: one long frame takes it past 2 s
	if ticked != [1] or h.seconds(-1) != 0.0:
		return "2 s in all ticks once, the other way was let go: %s" % [ticked]
	if not h.step([1], 0.5).is_empty():
		return "held on after the tick: no second tick"
	return "" if ControlHold.HOLD_S == 2.0 else "two seconds"


func test_a_control_is_done_when_every_direction_is_and_all_done_gives_the_stars() -> String:
	var c := _checks()
	if c.mark_tried("brakes", -1) or not c.mark_tried("nose", 1) or c.mark_tried("nose", 1):
		return "only a direction the control has, once"
	if c.is_tried("nose") or not c.is_tried("nose", 1) or c.done_count() != 0:
		return "one way of two is not done"
	c.mark_tried("nose", -1)
	c.mark_tried("brakes", 1)
	if not c.is_tried("nose") or c.done_count() != 2 or c.next_open("nose") != "bank" or c.next_open("trim") != "bank":
		return "both ways done: done, the next open one is the bank (%s)" % c.next_open("nose")
	var run := TrainingLogic.new_run(TrainingLogic.find("controls"))
	for ctl in c.controls:
		if ctl.id != "trim":
			for p in ctl.parts:
				c.mark_tried(ctl.id, int(p.dir))
	if c.all_done() or c.next_open("nose") != "trim" or c.next_open("trim") != "":
		return "trim is the last open control"
	c.mark_tried("trim", 1)
	c.mark_tried("trim", -1)
	run.rec["done_pct"] = c.done_pct()
	if not c.all_done() or c.done_pct() != 100.0 or int(TrainingLogic.grade(run).stars) != 3:
		return "every direction held: three stars (%.0f %%)" % c.done_pct()
	return ""


func test_the_lesson_shows_the_device_that_is_plugged_in() -> String:
	var pad := [{"id": 0, "name": "Xbox Wireless Controller", "guid": "a"}]
	var pack := [{"id": 0, "name": "TCA Sidestick X Copilot", "guid": "b"}, {"id": 1, "name": "TCA Q-Eng 1&2", "guid": "c"}]
	var captain := InputBindings.defaults()
	InputProfiles.apply_to(captain, InputProfiles.CAPTAIN_PACK)
	if ControlDevice.detect([], {}) != "keyboard" or ControlDevice.detect(pad, {}) != "joystick":
		return "nothing: keyboard, a pad: joystick"
	if ControlDevice.detect(pack, InputBindings.defaults()) != "joystick" or ControlDevice.detect(pack, captain) != "captain":
		return "the Captain Pack once its profile is in the table (else its buttons do other things)"
	var d := ControlDevice.new()
	var nose := _checks().control("nose")
	var up: Dictionary = nose.parts[0]
	d.found = "joystick"
	d.choose("auto")
	if d.words(up) != "pull the stick back" or d.chip(nose) != "STICK" or d.title() != "Joystick":
		return "joystick words: %s" % d.words(up)
	d.choose("captain")
	if d.words(up) != "pull the sidestick back" or d.auto or d.part_of(_checks().control("brakes")) != "trigger":
		return "the pilot's choice: %s" % d.words(up)
	d.choose("keyboard")
	return "" if d.words(up) == "" and d.chip(nose) == "PAD" else "the keyboard shows keys, not words"


## The Captain Pack's words are what core/input_profiles.gd binds: brakes on the trigger, trim on the hat, rudder on the twist.
func test_captain_words_follow_its_profile() -> String:
	var stick: Dictionary = InputProfiles.PROFILES[InputProfiles.CAPTAIN_PACK].sidestick
	var quad: Dictionary = InputProfiles.PROFILES[InputProfiles.CAPTAIN_PACK].quadrant
	if int(stick.buttons.brakes) != 0 or not stick.axes.has("yaw") or not quad.axes.has("throttle") or not quad.axes.has("flaps_lever"):
		return "the profile changed: reword the lesson's captain words"
	if int(stick.buttons.trim_up) != 12 or int(stick.buttons.trim_down) != 11:  # 11 = hat up, 12 = hat down
		return "the trim moved off the hat"
	var c := _checks()
	var want := {"brakes": ["trigger"], "trim": ["hat switch down", "hat switch up"], "rudder": ["twist"], "power": ["thrust lever"], "flaps": ["flaps lever"]}
	for id in want:
		var words: Array = c.control(id).parts.map(func(p): return str(p.captain))
		for i in words.size():
			if not words[i].contains(want[id][mini(i, want[id].size() - 1)]):
				return "%s: '%s'" % [id, words[i]]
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
