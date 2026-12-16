class_name ControlHand
extends RefCounted
## The hand on the controls in the controls lesson (training/control_lesson.gd): the pilot's own, read whatever device it is,
## or the lesson's (Show me, the mouse on a key cap), which holds a direction through HeldAircraft.demo. Also puts the controls
## back to rest between two controls, says how far the taught one has moved and which of its directions are held (holding()).

signal turned(dir: int)  # the lesson's hand moves the control this way now

const DEMO := [[1, 1.5], [0, 0.9], [-1, 1.5], [0, 0.9]]  # Show me: [direction, seconds]
const DEMO_FLAPS := [[1, 0.9], [0, 0.25], [1, 0.9], [0, 0.25], [1, 1.1], [0, 0.6], [-1, 0.9], [0, 0.2], [-1, 0.9], [0, 0.2], [-1, 1.0]]
const DRIVE := {"power": 0.42, "trim": 0.25}  # travel per second of a control that stays put
const MOMENTARY := ["pitch", "roll", "yaw", "brake"]
const PROPS := {"power": "controls/throttle", "flaps": "controls/flaps", "trim": "controls/pitch_trim"}
const TOUCH := 0.3  # a sprung control held past this is the pilot's hand
const HOLD_SHARE := 0.5  # a sprung control (stick, pedals, brakes) counts as held past half its travel that way
const LEVER := {"power": 0.2, "flaps": 0.5, "trim": 0.1}  # a lever a device moved this far that way counts as held there

var held: HeldAircraft
var checks: ControlChecks
var motion := ControlMotion.new()
var keys := {}  # the key bindings
var kb: KeyboardControls
var joy: JoystickControls  # the pads' buttons, null without the node
var _lo := 0.0  # the lever's lowest and highest value since a key, the mouse or the lesson last moved it
var _hi := 0.0
var control := {}  # the one being taught or checked
var dir := 1  # the way it was last moved
var from := 0.0  # where it was when it was turned that way
var push := 0  # the direction the lesson holds now
var own := false  # the control was last moved by the pilot (or the mouse), not by Show me
var _plan: Array = []
var _t := 0.0
var _shifted := {}
var _rev := -1


func setup(c: ControlChecks, keyboard: KeyboardControls) -> void:
	checks = c
	kb = keyboard


func restart(h: HeldAircraft) -> void:
	held = h
	_rev = -1


## The keys as bound now (J can change them during the lesson).
func _read_keys() -> void:
	var rev := int(Props.get_v("input/bindings_rev", 0))
	if rev != _rev:
		_rev = rev
		keys = KeyBindings.load_from()
		_shifted = KeyBindings.shifted_keys(keys)


## Take up control `c` from rest. `keep`: the pilot is moving it already, so it is left alone.
func take(c: Dictionary, keep := false) -> void:
	_read_keys()
	control = c
	dir = int(c.parts[0].dir)
	from = float(held.value[c.axis]) if keep else 0.0
	rest(str(c.axis) if keep else "")
	_lo = _now()
	_hi = _lo


## The control goes the way `d` from here on.
func turn(d: int) -> void:
	if d != dir:
		dir = d
		from = float(held.value[control.axis])
	turned.emit(d)


## Every control back to rest and the wings level, except the axis `keep`.
func rest(keep := "") -> void:
	_plan = []
	push = 0
	own = false
	if keep == "":
		if kb != null:
			kb.reset_flight()
		for a in ["pitch", "roll", "yaw", "brake_left", "brake_right"]:
			Props.set_v("controls/" + a, 0.0)
	for a in PROPS:
		if a != keep:
			put(a, rest_value(a))
	held.level()
	motion.reset()


func rest_value(axis: String) -> float:
	return float(checks.control(checks.id_of_axis(axis)).get("rest", 0.0))


func put(axis: String, v: float) -> void:
	Props.set_v(PROPS[axis], int(v) if axis == "flaps" else v)


func show_me() -> void:
	rest()
	var both: bool = (control.parts as Array).size() > 1
	_plan = (DEMO_FLAPS if control.axis == "flaps" else DEMO).filter(func(p): return both or int(p[0]) >= 0)
	_t = 0.0
	hold(int(_plan[0][0]))


func showing() -> bool:
	return not _plan.is_empty()


## Hold the control one way for the pilot (0 lets go).
func hold(d: int) -> void:
	push = d
	var axis: String = control.axis
	if axis == "flaps":
		if d != 0:
			ControlSteps.press("flaps_down" if d > 0 else "flaps_up")
	elif d == 0:
		held.demo.erase(axis)
	elif axis in MOMENTARY:
		held.demo[axis] = float(d)
	if d != 0:
		turn(d)


## The mouse on a key cap.
func mouse(d: int, down: bool) -> void:
	_plan = []
	hold(d if down else 0)
	own = true
	if not down:
		motion.reset()


func step(dt: float) -> void:
	if not _plan.is_empty():
		_t += dt
		if _t >= float(_plan[0][1]):
			_t = 0.0
			_plan.pop_front()
			hold(int(_plan[0][0]) if not _plan.is_empty() else 0)
			if _plan.is_empty():
				motion.reset()
	var axis: String = control.axis
	if push != 0 and DRIVE.has(axis):
		var v := clampf(float(held.wanted()[axis]) + push * float(DRIVE[axis]) * dt, 0.05 if axis == "power" else -1.0, 1.0)
		put(axis, v)  # it stays there when let go, as the real control does
		held.demo[axis] = v  # a joystick that owns the axis would write its own value over it


## The control the pilot just moved: [control id, direction], [] for none (or while the lesson's hand is on them).
func moved() -> Array:
	if push != 0 or showing():
		return []
	var got := motion.step(held.wanted(false))
	if got.is_empty():
		return []
	var id := checks.id_of_axis(got[0])
	own = true
	return [id, int(checks.side(id, int(got[1])).dir)]


## The pilot moves a control while Show me runs: it stops.
func take_over() -> void:
	var w := held.wanted(false)
	if showing() and MOMENTARY.any(func(a): return absf(float(w[a])) > TOUCH):
		_plan = []
		push = 0
		held.demo.clear()
		motion.arm(w.merged({"pitch": 0.0, "roll": 0.0, "yaw": 0.0, "brake": 0.0}, true))


## How far the control is along its travel the way it was last moved, 0..1.
func progress() -> float:
	return travel(str(control.axis), float(held.value[control.axis]), dir, rest_value("power"), from)


## `start`: the value when it was turned `way` (flaps that were never down cannot come up).
static func travel(axis: String, v: float, way: int, idle: float, start: float) -> float:
	match axis:
		"power": v = (v - idle) / 0.4
		"trim": v /= 0.3
		"flaps": return clampf(v * 3.0, 0.0, 1.0) if way > 0 else (clampf(1.0 - v / start, 0.0, 1.0) if start > 0.05 else 0.0)
	return clampf(v * way, 0.0, 1.0)


func _now() -> float:
	return float(held.wanted(false)[control.axis])


## The directions the pilot holds now, whatever the device: a key, the mouse on a key cap, a pad button bound to the action, a
## stick or pedal past HOLD_SHARE that way, or a lever a pad moved by LEVER that way (and left there). Show me holds nothing.
## A lever moved by a key, the mouse or Show me does not count once let go: its low and high marks start again from there.
func holding() -> Array:
	var out := []
	if control.is_empty():
		return out
	var axis: String = control.axis
	var v := _now()
	var by_hand := showing()
	for p in control.parts:
		var d := int(p.dir)
		var on := not showing() and (push == d or KeyBindings.held(keys, p.action, _shifted) or (joy != null and joy.button_down(p.action)))
		by_hand = by_hand or on or push != 0
		if on or (axis in MOMENTARY and not showing() and v * d >= HOLD_SHARE):
			out.append(d)
	if axis in MOMENTARY:
		return out
	if by_hand:
		_lo = v
		_hi = v
		return out
	_lo = minf(_lo, v)
	_hi = maxf(_hi, v)
	for p in control.parts:
		var d := int(p.dir)
		var moved := v - _lo if d > 0 else _hi - v
		if moved >= float(LEVER[axis]) - 1e-6 and not d in out:
			out.append(d)
	return out
