class_name ControlChecks
extends RefCounted
## What the pilot has done in the controls lesson (training/control_lesson.gd), without nodes: which directions of each control
## were held for ControlHold.HOLD_S. A control is done when every one of its directions was; the share of directions done is
## the lesson's record done_pct (TrainingLogic.grade), and the lesson is complete when every control is done. The controls and
## their texts are the aircraft's controls_lesson.json.

const FILE := "controls_lesson.json"

var data := {}
var controls: Array = []
var tried := {}  # control id -> {dir: true}, a direction held long enough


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


## The direction's texts of a control: {dir, action, say, chain, force, stick, captain}, or the first one it has.
func side(id: String, dir: int) -> Dictionary:
	var parts: Array = control(id).get("parts", [])
	for p in parts:
		if int(p.dir) == dir:
			return p
	return parts[0] if not parts.is_empty() else {}


## Tick off one direction; false when it was ticked already or the control has no such direction.
func mark_tried(id: String, dir: int) -> bool:
	var t: Dictionary = tried.get_or_add(id, {})
	if t.has(dir) or side(id, dir).get("dir", 0) != dir:
		return false
	t[dir] = true
	return true


func is_tried(id: String, dir := 0) -> bool:
	if dir != 0:
		return tried.get(id, {}).has(dir)
	var c := control(id)
	return not c.is_empty() and c.parts.all(func(p): return tried.get(id, {}).has(int(p.dir)))


func done_count() -> int:
	return controls.filter(func(c): return is_tried(c.id)).size()


func all_done() -> bool:
	return not controls.is_empty() and done_count() == controls.size()


## The next control not done yet, after `id` and round to the start; "" when every other one is.
func next_open(id: String) -> String:
	var at := controls.find_custom(func(c): return c.id == id)
	for i in range(1, controls.size()):
		var c: Dictionary = controls[(at + i) % controls.size()]
		if not is_tried(c.id):
			return c.id
	return ""


## Share of all the directions held long enough, percent.
func done_pct() -> float:
	var n := 0
	var good := 0
	for c in controls:
		for p in c.parts:
			n += 1
			good += int(is_tried(c.id, int(p.dir)))
	return 100.0 * good / maxf(n, 1.0)
