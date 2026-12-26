class_name CockpitLevers
extends Node
## Moves the cockpit's levers, sidesticks, pedals and knobs with the property tree. Built by Cockpit from aircraft.json
## "cockpit"."levers" and the interior glb's `pivot_<name>` nodes (A320; C172: yokes, throttle, mixture, switches, trim,
## fuel selector; an aircraft without the section builds nothing). Runs only in the cockpit view.
##   levers  {pivot name: {"drive": expr, "map": [[value, deg|m], ...], "move": "translate", "sign": +-1, "lag": seconds,
##            "rate": deg/s | m/s}}
##   drive   a property path, or paths joined by " + " / " - " (thrust lever: "controls/throttle_1 - controls/reverse_1"); bool = 0/1
##   map     piecewise linear, clamped like model.surfaces' "map" (ModelDrives.table); result = degrees about the pivot's +X
##           (rotate) or metres along it (translate)
##   lag     first-order low pass;  rate: travel limit, so a lever never jumps further than a person could move it
## Pivots are nested in the glb where one part sits on another (reverser flap on a thrust lever, pitch then roll of a
## sidestick): each keeps its own base transform and is turned about its own axis.
##   at      [x, y, z] FlightGear model frame (x aft, y right, z up): a hotspot for a part of the panel the glb does not
##           split out (an EFIS button, the BARO knob). An empty pivot_<name> is made there; "half" (m) is its pick box.
##   momentary  true: a pushbutton that springs back. The pivot pressed in for CockpitPick.PRESS_S after a click,
##           whatever the latched value (an FCU button lights for the mode, it does not stay pushed in).
##   push / pull  (FCU knobs, CockpitKnob) the knob also springs in (push) or out (pull) along its axis by PUSH_M for
##           PUSH_S on every pilot push / pull: a click on the knob, the key, the 2D FCU card (each bumps
##           CockpitKnob.motion_path). A push that changes nothing (already managed) still moves it; the autoflight
##           withdrawing the mode (HDG pushed with no route) does not pull it back out.
## Other keys (kind, value, step ...) are for CockpitPick / CockpitKnob and kept on the item.

const PUSH_M := 0.004  # push / pull travel of an FCU knob along its axis
const PUSH_S := 0.25  # how long it stays pushed in or pulled out
const PUSH_RATE := 0.06  # m/s

var _items: Array = []  # {node, basis, pos, drive, terms, map, move, sign, lag, rate, value, push_dir, push_t, off, id, motion, seen}
var _active := false


## Pivot nodes found in `interior` for the entries of `cfg` (missing nodes are skipped).
func build(interior: Node, cfg: Dictionary) -> int:
	for k in cfg:
		var s = cfg[k]
		if not s is Dictionary:
			continue
		var node := interior.find_child("pivot_" + str(k), true, false) as Node3D
		if node == null and s.get("at") is Array:
			node = _hotspot(interior, str(k), s.at)
		var map: Variant = s.get("map", [[0.0, 0.0], [1.0, 0.0]] if s.has("at") else null)
		if node == null or not map is Array or (map as Array).size() < 2:
			continue
		var drive := str(s.get("drive", ""))
		var it: Dictionary = (s as Dictionary).duplicate(true)
		it.merge({"node": node, "basis": node.transform.basis, "pos": node.position, "drive": drive, "terms": parse_drive(drive),
			"map": map, "move": str(s.get("move", "rotate")), "sign": float(s.get("sign", 1.0)), "lag": float(s.get("lag", 0.0)),
			"rate": float(s.get("rate", 0.0)), "value": NAN, "press_t": 0.0, "push_t": 0.0, "push_dir": 0.0, "off": 0.0}, true)
		init_motion(it, str(k))
		_items.append(it)
	set_process(not _items.is_empty())
	return _items.size()


## An empty pivot at a FlightGear model-frame point, in the glb's own frame (x aft, y up, z left).
static func _hotspot(interior: Node, k: String, at: Array) -> Node3D:
	var n := Node3D.new()
	n.name = "pivot_" + k
	n.position = Vector3(float(at[0]), float(at[2]), -float(at[1]))
	interior.add_child(n)
	return n


## "controls/throttle_1 - controls/reverse_1" -> [[1, path], [-1, path]].
static func parse_drive(expr: String) -> Array:
	var out := []
	var sign := 1.0
	for tok in expr.split(" ", false):
		if tok == "+" or tok == "-":
			sign = 1.0 if tok == "+" else -1.0
		else:
			out.append([sign, tok])
			sign = 1.0
	return out


static func read_drive(terms: Array) -> float:
	var v := 0.0
	for t in terms:
		var x = Props.get_v(t[1], 0.0)
		v += float(t[0]) * (float(x) if not x is bool else (1.0 if x else 0.0))
	return v


## Degrees (or metres) the lever wants now. A momentary button is in (map at 1) only while its press lasts.
static func target(item: Dictionary) -> float:
	if item.get("momentary", false):
		return ModelDrives.table(item.map, 1.0 if float(item.get("press_t", 0.0)) > 0.0 else 0.0) * float(item.sign)
	return ModelDrives.table(item.map, read_drive(item.terms)) * float(item.sign)


## One smoothing step toward `goal`: low pass, then the rate limit. NAN `value` = snap.
static func step(value: float, goal: float, lag: float, rate: float, dt: float) -> float:
	if is_nan(value):
		return goal
	var v := value
	if lag > 0.0:
		v = lerpf(value, goal, 1.0 - exp(-dt / lag))
	else:
		v = goal
	if rate > 0.0:
		v = value + clampf(v - value, -rate * dt, rate * dt)
	return v


func _process(dt: float) -> void:
	var on := str(Props.get_v("view/mode", "")) == "Cockpit"
	if not on:
		_active = false
		return
	if not _active:  # coming into the cockpit: show the controls where they are, do not sweep from the old pose
		_active = true
		for it in _items:
			it.value = NAN
			sync_motion(it)
	dt = SimRate.real(dt)  # a click is seen as long in fast time
	for it in _items:
		if it.press_t > 0.0:
			it.press_t = maxf(it.press_t - dt, 0.0)
		var pushed := watch_push(it)
		if it.push_t > 0.0:
			it.push_t = maxf(it.push_t - dt, 0.0)
		var off := step(it.off, push_target(it), 0.0, PUSH_RATE, dt)
		var v := step(it.value, target(it), it.lag, it.rate, dt)
		if v == it.value and off == it.off and not pushed:
			continue
		it.value = v
		it.off = off
		apply(it, v)


## A push / pull knob watches its two motion counters (CockpitKnob.motion_path): [push path, pull path]; others get none.
static func init_motion(item: Dictionary, id: String) -> void:
	if not (item.get("push") is Dictionary or item.get("pull") is Dictionary or item.has("push_pulse") or item.has("pull_pulse")):
		return
	item["id"] = id
	item["motion"] = [CockpitKnob.motion_path(id, false), CockpitKnob.motion_path(id, true)]
	item["seen"] = [0, 0]
	sync_motion(item)


## Take the counters as they are (a push made outside the cockpit view does not play on the way in).
static func sync_motion(item: Dictionary) -> void:
	var m: Variant = item.get("motion")
	if m is Array:
		for i in 2:
			item.seen[i] = int(Props.get_v(m[i], 0))


## A pilot push / pull of this knob since the last look (its counter moved) starts that motion; true when one started.
## Mode changes alone (the autoflight withdrawing HDG managed, the MCDU DIR TO) do not move the knob. No allocation.
static func watch_push(item: Dictionary) -> bool:
	var m: Variant = item.get("motion")
	if not m is Array:
		return false
	var started := false
	for i in 2:
		var n := int(Props.get_v(m[i], 0))
		if n != int(item.seen[i]):
			item.seen[i] = n
			start_push(item, i == 1)
			started = true
	return started


## Spring the knob in (push) or out (pull) for PUSH_S.
static func start_push(item: Dictionary, pull: bool) -> void:
	item["push_dir"] = -1.0 if pull else 1.0
	item["push_t"] = PUSH_S


static func push_target(item: Dictionary) -> float:
	return PUSH_M * float(item.get("push_dir", 0.0)) if float(item.get("push_t", 0.0)) > 0.0 else 0.0


static func apply(item: Dictionary, v: float) -> void:
	var n: Node3D = item.node
	var b := item.basis as Basis
	if item.move == "translate":
		n.position = item.pos + b.x * v
	else:
		n.transform.basis = b * Basis(Vector3.RIGHT, deg_to_rad(v))
		n.position = item.pos + b.x * float(item.get("off", 0.0))
