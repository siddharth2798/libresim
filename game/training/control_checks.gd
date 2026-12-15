class_name ControlChecks
extends RefCounted
## What the pilot has done in the controls lesson (training/control_lesson.gd), without nodes: which controls were tried both
## ways, and one short check per control with a part for each action (nose up, then nose down). The controls and their texts are
## the aircraft's controls_lesson.json. A part keeps {tries, hint, ok}; "right first time" = one try and no reminder, and the
## share of those gives the stars through the lesson's grade (TrainingLogic.grade, record first_try_pct).

const FILE := "controls_lesson.json"

var data := {}
var controls: Array = []
var tried := {}  # control id -> {dir: true}
var results := {}  # control id -> {dir: {tries, hint, ok}}


func _init(lesson_data: Dictionary) -> void:
	data = lesson_data
	controls = lesson_data.get("controls", [])


static func load_for(def: AircraftDef) -> ControlChecks:
	return ControlChecks.new(def.json(FILE))


func control(id: String) -> Dictionary:
	for c in controls:
		if c.id == id:
			return c
	return {}


func id_of_axis(axis: String) -> String:
	for c in controls:
		if c.axis == axis:
			return c.id
	return ""


## The direction's texts of a control: {dir, action, say, chain, force, ask, why}, or the first one it has.
func side(id: String, dir: int) -> Dictionary:
	var parts: Array = control(id).get("parts", [])
	for p in parts:
		if int(p.dir) == dir:
			return p
	return parts[0] if not parts.is_empty() else {}


func mark_tried(id: String, dir: int) -> bool:
	var t: Dictionary = tried.get_or_add(id, {})
	if t.has(dir) or side(id, dir).get("dir", 0) != dir:
		return false
	t[dir] = true
	return true


func is_tried(id: String) -> bool:
	return control(id).parts.all(func(p): return tried.get(id, {}).has(int(p.dir)))


## Begin (or repeat) the check of a control: its earlier result goes.
func start(id: String) -> void:
	results[id] = {}


## The part to ask now, {} when the check of this control is done.
func part(id: String) -> Dictionary:
	for p in control(id).parts:
		if not results.get(id, {}).get(int(p.dir), {}).get("ok", false):
			return p
	return {}


func result(id: String, dir: int) -> Dictionary:
	return results.get_or_add(id, {}).get_or_add(dir, {"tries": 0, "hint": false, "ok": false})


func remind(id: String) -> void:
	var p := part(id)
	if not p.is_empty():
		result(id, int(p.dir)).hint = true


## The pilot moved control `moved` the way `dir` while `id` was being checked: {right, text}.
func answer(id: String, moved: String, dir: int) -> Dictionary:
	var p := part(id)
	if p.is_empty():
		return {}
	var r := result(id, int(p.dir))
	r.tries += 1
	var did := side(moved, dir)
	if moved == id and dir == int(p.dir):
		r.ok = true
		return {"right": true, "text": "%s." % did.chain[-1]}
	var mixed: String = str(control(id).get("not", {}).get(moved, ""))
	if mixed != "":
		return {"right": false, "text": mixed}
	if moved == id:
		return {"right": false, "text": "Right control, other way: that is %s." % str(did.say).to_lower()}
	return {"right": false, "text": "That is %s." % str(did.say).to_lower()}


func is_checked(id: String) -> bool:
	return results.has(id) and part(id).is_empty()


func checked_count() -> int:
	return controls.filter(func(c): return is_checked(c.id)).size()


func all_checked() -> bool:
	return not controls.is_empty() and checked_count() == controls.size()


## The next control whose check is not done, after `id` and round to the start; "" when all are.
func next_after(id: String) -> String:
	var at := controls.find_custom(func(c): return c.id == id)
	for i in range(1, controls.size() + 1):
		var c: Dictionary = controls[(at + i) % controls.size()]
		if not is_checked(c.id):
			return c.id
	return ""


static func first_time(r: Dictionary) -> bool:
	return bool(r.get("ok", false)) and int(r.tries) == 1 and not bool(r.hint)


## Share of all the actions that were right first time, percent.
func first_try_pct() -> float:
	var n := 0
	var good := 0
	for c in controls:
		for p in c.parts:
			n += 1
			good += int(first_time(results.get(c.id, {}).get(int(p.dir), {})))
	return 100.0 * good / maxf(n, 1.0)


## "first try" | "2 tries" | "with a reminder" | "not done".
static func how(r: Dictionary) -> String:
	if not bool(r.get("ok", false)):
		return "not done"
	if bool(r.hint):
		return "with a reminder"
	return "first try" if int(r.tries) == 1 else "%d tries" % int(r.tries)


## The first action that needed more than one try or a reminder: [control, part], [] when there is none.
func weakest() -> Array:
	for c in controls:
		for p in c.parts:
			var r: Dictionary = results.get(c.id, {}).get(int(p.dir), {})
			if bool(r.get("ok", false)) and not first_time(r):
				return [c, p]
	return []
