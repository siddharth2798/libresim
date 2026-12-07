class_name CockpitPickStep
extends RefCounted
## A cockpit selector that steps through its own order (aircraft.json cockpit.levers "values"), not the order of its prop
## values: the C172 magneto key OFF R L BOTH (0 2 1 3), fuel selector LEFT BOTH RIGHT (1 3 2), flap lever 0 10 20 30.
## A click takes the next value, Shift+click the one before; "wrap": false stops at the ends (default: wraps round).
## "hold": "<control>" (the key's START): a press while the selector already sits on its last value holds
## controls/<control> true until the button comes up (it springs back), and keeps the keyboard and the joystick off that
## control meanwhile (input/axis_owner/<control> = "cockpit"; KeyboardControls._put writes only unowned controls).

const OWNER := "cockpit"

static var _held := ""  # the control a press is holding ("starter"), "" when none


## Does this lever step through a "values" list (kind step, or no kind)?
static func handles(item: Dictionary) -> bool:
	var v: Variant = item.get("values")
	return v is Array and not (v as Array).is_empty() and str(item.get("kind", "step")) == "step"


## One press: the next value in the list (back = the one before), or START held at the end of a "hold" selector.
static func press(item: Dictionary, back: bool) -> void:
	var path := _path(item)
	if path == "":
		return
	var vals: Array = item.values
	var i := index(vals, Props.get_v(path, null))
	var hold := str(item.get("hold", ""))
	if not back and hold != "" and i == vals.size() - 1:
		start_hold(hold)
		return
	var j := i + (-1 if back else 1)
	j = posmod(j, vals.size()) if bool(item.get("wrap", true)) else clampi(j, 0, vals.size() - 1)
	Props.set_v(path, plain(vals[j]))


## Position of `cur` in `vals` (the nearest value; unset = the first).
static func index(vals: Array, cur: Variant) -> int:
	if cur == null:
		return 0
	var x := float(cur) if not cur is bool else (1.0 if cur else 0.0)
	var best := 0
	for k in vals.size():
		if absf(float(vals[k]) - x) < absf(float(vals[best]) - x):
			best = k
	return best


## JSON numbers are floats: a whole number is written as an int (selectors and detents are ints in the property tree).
static func plain(v: Variant) -> Variant:
	if v is float and absf(v - roundf(v)) < 1.0e-6:
		return int(roundf(v))
	return v


static func start_hold(control: String) -> void:
	_held = control
	Props.set_v("input/axis_owner/" + control, OWNER)
	Props.set_v("controls/" + control, true)


## The button came up: a held control springs back and goes back to the keyboard and joystick.
static func release() -> void:
	if _held == "":
		return
	Props.set_v("controls/" + _held, false)
	Props.set_v("input/axis_owner/" + _held, "")
	_held = ""


static func held() -> String:
	return _held


## A hold whose button is already up springs back: the release went to another view, the pause screen, another window,
## or a restarted flight, never to CockpitPick.release. KeyboardControls calls this every frame. `pressed`: is the left
## button down now (Input.is_mouse_button_pressed; a parameter so tests can drive it).
static func release_if_up(pressed: bool) -> void:
	if _held != "" and not pressed:
		release()


static func _path(item: Dictionary) -> String:
	var terms := CockpitLevers.parse_drive(str(item.get("drive", "")))
	return "" if terms.is_empty() else str(terms[0][1])
