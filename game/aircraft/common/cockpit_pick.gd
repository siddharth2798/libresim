class_name CockpitPick
extends RefCounted
## Picking a cockpit lever (pivot_* driven by aircraft.json cockpit.levers). Glass quads are the caller's
## problem: a screen hit wins, and this ray is only cast when the pointer missed them.
## next_value(drive, map, current, drag_dy) -> the value to write:
##   bool property (current is bool, or a known switch path) -> toggled
##   detent map (more than the two ends, or an integer on a 0/1 pair such as the gear) -> next mapped
##     value, wrapping. drag_dy is ignored.
##   continuous pair (exactly two rows, the ends of a range) -> current slid by drag_dy along that range.
##     Pointer up (negative drag_dy) moves toward the higher end. DRAG_PX covers the whole range.
## A lever's "kind" in aircraft.json overrides that guess: "toggle", "step", "drag", "select" (writes its "select" value, or
## "off" (default 0) when the drive already holds it: the EFIS option buttons), "pulse" (adds 1 to an int counter: the
## C208 GFC 700 keys), "swap" (the drive and the "with" property trade values: the C208 G1000 frequency transfer keys)
## and "knob" (CockpitKnob: drag turns it in detents, a click pushes it, Shift+click pulls it). "momentary": true gives the pivot a short press on a click
## (CockpitLevers) instead of following the latched value. "values": a step lever walks that list in its order, Shift+click
## back, "hold" springs back (CockpitPickStep: the C172 magneto key and fuel selector). "pick": false = shown moving, never
## picked (the C172 yokes follow controls/pitch and roll, which the keyboard writes every frame). "drag_sign": -1 turns a
## drag round (the C172 trim wheel: pulling its top toward you, pointer down, is nose up; the A320 speedbrake lever: pulling
## it aft toward you extends it, and past RET forward it reaches ARM, which sets controls/spoilers_armed).

const DRAG_PX := 140.0
const ARM_PROP := "controls/spoilers_armed"
const ARM_BELOW := 0.06  # lever value (RET 0, ARM about -0.12) past which a drag has reached ARM
const CLICK_PX := 4.0  # pointer travel below which a knob grab is a click
const PRESS_S := 0.18  # a momentary pushbutton stays in this long

static var _moved := 0.0  # pointer travel since the current lever grab began


static func next_value(drive: String, map: Array, current: Variant, drag_dy: float) -> Variant:
	if _toggle(drive, current):
		return not bool(current)
	if _drags(drive, map, current):
		return _slide(map, float(current), drag_dy)
	return _step(map, current)


static func drags(drive: String, map: Array, current: Variant) -> bool:
	return _drags(drive, map, current)


static func read_current(drive: String) -> Variant:
	var terms := CockpitLevers.parse_drive(drive)
	if terms.size() != 1:
		return CockpitLevers.read_drive(terms)
	var raw: Variant = Props.get_v(str(terms[0][1]), null)
	return 0.0 if raw == null else raw


static func write_drive(drive: String, value: Variant) -> void:
	var terms := CockpitLevers.parse_drive(drive)
	if terms.is_empty():
		return
	if terms.size() == 1:
		_write_one(str(terms[0][1]), float(terms[0][0]), value)
		return
	if terms.size() == 2 and float(terms[1][0]) < 0.0:
		var v := float(value)
		Props.set_v(str(terms[0][1]), v if v >= 0.0 else 0.0)
		if str(terms[1][1]) == ARM_PROP:  # the A320 speedbrake lever: forward of RET is ARM, a switch not a range
			Props.set_v(ARM_PROP, v < -ARM_BELOW)
		else:
			Props.set_v(str(terms[1][1]), 0.0 if v >= 0.0 else -v)
		return
	if terms.size() == 2 and float(terms[1][0]) > 0.0:
		var n := int(round(float(value)))
		Props.set_v(str(terms[0][1]), n >= 1)
		Props.set_v(str(terms[1][1]), n >= 2)


static func commit(item: Dictionary, drag_dy: float = 0.0, back: bool = false) -> void:
	var drive := str(item.get("drive", ""))
	if drive == "":
		return
	if CockpitPickStep.handles(item):
		CockpitPickStep.press(item, back)
		return
	match kind(item):
		"knob":
			CockpitKnob.turn(item, drag_dy)
			return
		"toggle":  # said so in aircraft.json: flips even a switch whose prop was never set (reads 0.0, not a bool)
			var cur: Variant = read_current(drive)
			write_drive(drive, not (bool(cur) if cur is bool else float(cur) >= 0.5))
		"pulse":  # one press = one bump of an int counter another module watches (the GFC 700 keys, G1000AfcsKeys.bump)
			Props.set_v(drive, int(Props.get_v(drive, 0)) + 1)
		"swap":  # a frequency transfer key: the drive and "with" trade values ("default": what an unset "with" reads)
			var other := str(item.get("with", ""))
			var a: Variant = Props.get_v(drive, item.get("default_drive", 0.0))
			Props.set_v(drive, Props.get_v(other, item.get("default", 0.0)))
			Props.set_v(other, a)
		"select":
			var want = item.get("select", 1.0)
			var off = item.get("off", 0.0)
			var cur = read_current(drive)
			Props.set_v(drive, off if cur != null and absf(float(cur) - float(want)) < 1.0e-4 else want)
		_:
			var map: Array = item.get("map", [])
			write_drive(drive, next_value(drive, map, read_current(drive), drag_dy))
	if item.get("momentary", false):
		item["press_t"] = PRESS_S


## What a pick does: the aircraft.json "kind", else guessed from the drive and its map.
static func kind(item: Dictionary) -> String:
	var k := str(item.get("kind", ""))
	if k != "":
		return k
	var drive := str(item.get("drive", ""))
	var map: Array = item.get("map", [])
	var cur: Variant = read_current(drive) if drive != "" else 0.0
	if _toggle(drive, cur):
		return "toggle"
	return "drag" if _drags(drive, map, cur) else "step"


## Does a press start a drag (nothing is written until the pointer moves)?
static func item_drags(item: Dictionary) -> bool:
	return kind(item) in ["drag", "knob"]


## The button came up on a lever grab: a knob that was not dragged was clicked (push, or pull with Shift).
static func release(item: Dictionary, shift: bool) -> void:
	if not item.is_empty() and kind(item) == "knob" and _moved < CLICK_PX:
		CockpitKnob.click(item, shift)  # a push / pull bumps the knob's motion counter: it moves even when the mode was already that
	CockpitPickStep.release()  # a key held at START springs back to BOTH
	_moved = 0.0


## Vertical drag drives `item`. A stick whose mesh belongs to the roll pivot (the pitch pivot has none)
## sends vertical motion to the parent pitch lever and horizontal motion to roll.
static func apply_motion(item: Dictionary, items: Array, relative: Vector2) -> void:
	_moved += relative.length()
	var vert := item
	var horiz: Dictionary = {}
	var node := item.get("node") as Node
	if node != null and str(node.name).ends_with("_roll"):
		var parent := node.get_parent()
		if parent != null and str(parent.name).ends_with("_pitch"):
			for other in items:
				if other is Dictionary and (other as Dictionary).get("node") == parent:
					vert = other
					horiz = item
					break
	_slide_item(vert, relative.y)
	if not horiz.is_empty():
		_slide_item(horiz, -relative.x)


## Closest lever under the ray (CockpitPickHit): a real hit on a pivot's own meshes, or the box of a hotspot pivot
## ("half" metres, no mesh), wins over a pointer that only grazes a part's box. Equal distances keep the deeper
## pivot, so a button wins over the lever it sits on. Each pick starts a fresh grab (no pointer travel yet).
static func pick(items: Array, from: Vector3, dir: Vector3) -> Dictionary:
	_moved = 0.0
	return lookup(items, from, dir)


## pick() without starting a grab (the wheel over a knob, CockpitWheel).
static func lookup(items: Array, from: Vector3, dir: Vector3) -> Dictionary:
	var best := _closest(items, from, dir, true)
	return best if not best.is_empty() else _closest(items, from, dir, false)


static func _closest(items: Array, from: Vector3, dir: Vector3, exact: bool) -> Dictionary:
	var best := {}
	var best_t := INF
	var best_d := -1
	for it in items:
		if not it is Dictionary:
			continue
		var item: Dictionary = it
		var node := item.get("node") as Node3D
		if node == null or not node.is_inside_tree() or not item.get("pick", true):
			continue
		var half := float(item.get("half", CockpitPickHit.EMPTY_HALF))
		var t := CockpitPickHit.exact(node, from, dir, half) if exact else CockpitPickHit.near(node, from, dir)
		if t < 0.0:
			continue
		var depth := CockpitPickHit.depth(node)
		if t < best_t - 1.0e-4 or (absf(t - best_t) <= 1.0e-4 and depth > best_d):
			best_t = t
			best_d = depth
			best = item
	return best


## LineEdit / TextEdit focus (the key check), the pause screen, or the pointer over a GUI control.
static func gui_blocks(viewport: Viewport) -> bool:
	if Props.get_b("ui/pause_open"):
		return true
	var focus := viewport.gui_get_focus_owner()
	if focus is LineEdit or focus is TextEdit:
		return true
	var hovered := viewport.gui_get_hovered_control()
	return hovered != null and hovered.mouse_filter != Control.MOUSE_FILTER_IGNORE


static func _slide_item(item: Dictionary, drag_dy: float) -> void:
	if kind(item) == "knob":
		CockpitKnob.turn(item, drag_dy)
		return
	if str(item.get("drive", "")) == "" or kind(item) != "drag":
		return
	commit(item, drag_dy * float(item.get("drag_sign", 1.0)))


static func _write_one(path: String, sign: float, value: Variant) -> void:
	if value is bool or (value is int and absf(sign - 1.0) < 1.0e-6):
		Props.set_v(path, value)
	else:
		Props.set_v(path, float(value) / sign if absf(sign) > 1.0e-6 else float(value))


static func _toggle(drive: String, current: Variant) -> bool:
	if drive.contains(" + ") or drive.contains(" - "):
		return false
	if current is bool:
		return true
	return _bool_path(_one_path(drive))


static func _bool_path(path: String) -> bool:
	if path == "":
		return false
	for action in ControlActions.TOGGLES:
		if str(ControlActions.TOGGLES[action]) == path:
			return true
	if path == "controls/apu_start":
		return true
	return path.begins_with("controls/lights/") and path != "controls/lights/panel"


static func _one_path(drive: String) -> String:
	var terms := CockpitLevers.parse_drive(drive)
	return "" if terms.size() != 1 else str(terms[0][1])


static func _drags(drive: String, map: Array, current: Variant) -> bool:
	return not _toggle(drive, current) and map.size() == 2 and not _two_stop(map, current)


## Gear is stored as an int and its map is the two positions. A float on the same shape (speedbrake) is a range.
static func _two_stop(map: Array, current: Variant) -> bool:
	if not (current is int) or map.size() != 2:
		return false
	if not _integral(map[0][0]) or not _integral(map[1][0]):
		return false
	return absf(float(map[1][0]) - float(map[0][0])) <= 1.0 + 1.0e-3


static func _integral(x: Variant) -> bool:
	return absf(float(x) - roundf(float(x))) < 1.0e-3


static func _slide(map: Array, current: float, drag_dy: float) -> float:
	var lo := float(map[0][0])
	var hi := float(map[1][0])
	var v := clampf(current, minf(lo, hi), maxf(lo, hi)) - drag_dy * (hi - lo) / DRAG_PX
	return clampf(v, minf(lo, hi), maxf(lo, hi))


static func _step(map: Array, current: Variant) -> Variant:
	if map.is_empty():
		return current
	var x := float(current)
	var nxt := float(map[0][0])
	for row in map:
		if float(row[0]) > x + 1.0e-4:
			nxt = float(row[0])
			break
	if current is int and _integral(nxt):
		return int(round(nxt))
	return nxt
