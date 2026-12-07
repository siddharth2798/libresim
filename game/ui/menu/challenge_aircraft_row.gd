class_name ChallengeAircraftRow
extends VBoxContainer
## The aircraft of the chosen challenge on the Challenges page (challenges_page.gd): a row of segments, one per installed aircraft
## (the aircraft the challenge was written for first), the ones that cannot fly it greyed, and under the row a line saying why
## (ChallengeFit.choices: "Runway 1,196 m: the A320-family needs about 2,850 m here", "Not yet written for this aircraft").
## A challenge with a single candidate shows no row (the page's badge names the aircraft); only the "why not" lines stay, so the
## player learns why the other aircraft are not offered. `picked(id)` when the player lights an available aircraft.

signal picked(id: String)

var _seg := Segmented.new()
var _note: Label
var _sig := ""  # the options the segments were built for


func _init() -> void:
	add_theme_constant_override("separation", 6)
	_seg.equal_width = false
	_seg.selected.connect(func(v): picked.emit(str(v)))
	add_child(_seg)
	_note = MenuTheme.note("")
	add_child(_note)


## `options`: ChallengeFit.choices(...).options; `current`: the aircraft to light; `picker`: show the segments (more than one candidate).
func show_choices(options: Array, current: String, picker: bool) -> void:
	_seg.visible = picker
	if picker:
		var sig := JSON.stringify(options)
		if sig == _sig:  # same aircraft and reasons (the player lit one of them: this runs inside its press): only move the light
			_seg.select(current)
		else:
			_sig = sig
			_seg.set_options(options.map(func(o): return {"value": o.id, "label": o.name, "tip": o.reason}), current)
			for o in options:
				if not o.ok:
					var b := _seg.button_of(o.id)
					b.disabled = true
					b.focus_mode = Control.FOCUS_NONE
	var lines := []
	for o in options:
		if not o.ok:
			lines.append(why(o))
	if not picker and not lines.is_empty():
		lines.push_front("Other aircraft are not offered:")  # no row to grey them in: say it in words
	_note.text = "\n".join(lines)
	_note.visible = not lines.is_empty()


## The lit aircraft ("" when none).
func chosen() -> String:
	return str(_seg.get_value()) if _seg.get_value() != null else ""


## The segment of an aircraft (tests), null when there is none.
func button_of(id: String) -> Button:
	return _seg.button_of(id)


## A greyed aircraft's line: its reason, led by its name unless the reason already names it.
static func why(o: Dictionary) -> String:
	var r := str(o.reason)
	return r if r.contains(str(o.name)) else "%s: %s" % [o.name, r]
