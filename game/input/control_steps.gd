class_name ControlSteps
extends RefCounted
## What a key press or a joystick button press does to Props, shared by keyboard_controls.gd and
## joystick_controls.gd (tables in control_actions.gd). Gating by what the aircraft offers is done
## by the callers.

const KNOB_DELAY := 0.4   # s held before an FCU knob repeats
const KNOB_REPEAT := 0.08  # s between repeats


## True when `action` is one of the shared press actions (flaps, toggles, cycles, steps).
static func handles(action: String) -> bool:
	return action in ["flaps_up", "flaps_down", "nd_range_up", "nd_range_down", "breakers_in"] or ControlActions.TOGGLES.has(action) \
		or ControlActions.CYCLES.has(action) or ControlActions.STEPS.has(action) or ControlActions.PULSES.has(action) \
		or ControlActions.SETS.has(action) or ControlActions.INT_STEPS.has(action)


## Apply a press action; false when it is not one of ours.
static func press(action: String) -> bool:
	if action == "flaps_down" or action == "flaps_up":
		var flaps: int = Props.get_v("controls/flaps", 0)
		var top := int(Props.get_v("fdm/flap_detents", 4)) - 1
		Props.set_v("controls/flaps", mini(flaps + 1, top) if action == "flaps_down" else maxi(flaps - 1, 0))
	elif action == "nd_range_up" or action == "nd_range_down":
		var r: Array = ControlActions.ND_RANGES
		var i := r.find(Props.get_f("controls/nd/range_nm", 40.0))
		Props.set_v("controls/nd/range_nm", r[clampi((i if i >= 0 else 2) + (1 if action == "nd_range_up" else -1), 0, r.size() - 1)])
	elif action == "breakers_in":
		CircuitBreakers.push_all_in()
	elif ControlActions.TOGGLES.has(action):
		var p: String = ControlActions.TOGGLES[action]
		Props.set_v(p, not Props.get_b(p))
	elif ControlActions.CYCLES.has(action):
		var c: Array = ControlActions.CYCLES[action]
		var cur := int(Props.get_v(c[0], c[2]))
		if c.size() > 3:  # its own value order: the next one in the list (an unknown value starts it)
			var order: Array = c[3]
			Props.set_v(c[0], order[(order.find(cur) + 1) % order.size()])
		else:
			Props.set_v(c[0], (cur + 1) % int(c[1]))
	elif ControlActions.PULSES.has(action):
		var q: String = ControlActions.PULSES[action]
		Props.set_v(q, int(Props.get_v(q, 0)) + 1)
	elif ControlActions.SETS.has(action):
		var w: Dictionary = ControlActions.SETS[action]
		for p in w:
			Props.set_v(p, w[p])
		if action.begins_with("fcu_") and (action.ends_with("_push") or action.ends_with("_pull")):  # fcu_hdg_push -> hdg_sel
			CockpitKnob.bump(action.get_slice("_", 1) + "_sel", action.ends_with("_pull"))
	elif action == "speedbrake_in" and Props.get_f("controls/speedbrake") <= 0.001:  # lever already at RET: on to ARM
		Props.set_v("controls/spoilers_armed", true)
	elif action == "speedbrake_out" and Props.get_b("controls/spoilers_armed"):  # out of ARM, back to RET
		Props.set_v("controls/spoilers_armed", false)
	elif ControlActions.STEPS.has(action):
		var s: Array = ControlActions.STEPS[action]
		Props.set_v(s[0], clampf(Props.get_f(s[0]) + float(s[1]), 0.0, 1.0))
	elif ControlActions.INT_STEPS.has(action):
		var n: Array = ControlActions.INT_STEPS[action]
		Props.set_v(n[0], clampi(int(Props.get_v(n[0], n[4])) + int(n[1]), int(n[2]), int(n[3])))
	else:
		return false
	return true


## A latching switch changed: set its prop to the "on" or "off" value (ControlActions.LEVELS).
static func level(action: String, on: bool) -> void:
	var l: Array = ControlActions.LEVELS[action]
	Props.set_v(l[0], l[2] if on else l[1])


## The flap setting for a flaps-lever notch. With the aircraft's notch table (aircraft.json controls.flaps_lever
## "settings", AircraftControls.flap_notches) the notch picks that sim setting; "on_ground" {"<notch>": setting}
## overrides it while the aircraft is on its wheels (A320: lever 1 = CONF 1+F for take-off, CONF 1 in the air).
## Without a table the notch is the setting, and notches beyond the aircraft's last detent stay on it.
static func flap_setting(notch: int, ctl: AircraftControls = null) -> int:
	var top := int(Props.get_v("fdm/flap_detents", 4)) - 1
	if ctl != null and not ctl.flap_notches.is_empty():
		var s := int(ctl.flap_notches[clampi(notch, 0, ctl.flap_notches.size() - 1)])
		if Props.get_b("fdm/wow") and ctl.flap_ground.has(str(notch)):
			s = int(ctl.flap_ground[str(notch)])
		return clampi(s, 0, top)
	return clampi(notch, 0, top)


## One FCU knob step (the first press) or a repeat while held; `state` keeps the hold timer per
## action. Returns true when the set-point changed.
static func knob(action: String, down: bool, dt: float, state: Dictionary) -> bool:
	if not down:
		state.erase(action)
		return false
	var k: Array = ControlActions.KNOBS[action]
	if (action == "fcu_spd_up" or action == "fcu_spd_down") and Props.get_b("controls/fcu/spd_mach"):  # SPD/MACH: the speed knob turns the Mach window
		k = ["controls/fcu/mach_sel", 0.01 * signf(float(k[1])), AfSpeeds.MACH_MIN, AfSpeeds.MACH_MAX, false, "controls/fcu/mach_sel"]
	var due := false
	if not state.has(action):
		state[action] = -KNOB_DELAY
		due = true
	else:
		state[action] += dt
		if state[action] >= 0.0:
			state[action] -= KNOB_REPEAT
			due = true
	if due:
		var unset: float = Props.get_f(k[5], k[2]) if k.size() > 5 else 0.0
		var v: float = Props.get_f(k[0], unset) + float(k[1])
		Props.set_v(k[0], snappedf(wrapf(v, k[2], k[3] + 1.0) if k[4] else clampf(v, k[2], k[3]), 0.001))
	return due
