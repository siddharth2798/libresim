class_name HeldAircraft
extends RefCounted
## The aircraft held still in the sky (FdmNode.held, the controls lesson: training/control_lesson.gd). The position and the
## speed through the air stay as they were; the pilot's controls still move the real surfaces (FlightControls.update), and the
## attitude leans toward an angle per control instead of coming from the flight model, which would drift, speed up and stall.
## Kept true to flight: the bank stays when the roll control is let go, nose and rudder come back, power and trim stay put.
## `demo` {axis: value} takes the place of the pilot's own control ("Show me", an on-screen button), whatever device owns it.
## Numbers: the "tilt" block of the aircraft's controls_lesson.json, over DEFAULT_TILT. FdmNode.held = null flies again.

const AXES := ["pitch", "roll", "yaw", "power", "flaps", "trim", "brake"]
const EASE := 7.0  # 1/s, control toward what is asked
const TILT_EASE := 2.6  # 1/s, attitude toward its angle
const RPM_EASE := 2.0
## deg at full control; roll is a rate (deg/s) up to roll_max; trim_full = pitch_trim that counts as full; rpm [idle, full].
const DEFAULT_TILT := {"pitch": 15.0, "trim": 9.0, "yaw": 15.0, "roll_rate": 34.0, "roll_max": 32.0, "trim_full": 0.35, "rpm": [900.0, 2500.0]}

var tilt := DEFAULT_TILT.duplicate()
var demo := {}  # axis -> value, instead of the pilot's control
var value := {"pitch": 0.0, "roll": 0.0, "yaw": 0.0, "power": 0.0, "flaps": 0.0, "trim": 0.0, "brake": 0.0}  # where the controls are (flaps 0..1 of full, trim raw)
var att := Vector3.ZERO  # roll, pitch, yaw from level, degrees
var _levelling := false
var _heading := 0.0
var _v_ned := Vector3.ZERO


func _init(numbers := {}) -> void:
	tilt.merge(numbers, true)


## Take hold of the aircraft where it is, level, on its heading.
func begin(node: FdmNode) -> void:
	_heading = node.fdm.euler().z
	var v := node.fdm.velocity_ned()
	_v_ned = Vector3(v.x, v.y, 0.0)
	att = Vector3.ZERO
	demo.clear()
	_levelling = false


## The heading it was taken on, rad (its tilt does not change it).
func heading() -> float:
	return _heading


## Roll the wings level (a bank stays otherwise) and drop any demo.
func level() -> void:
	demo.clear()
	_levelling = true


## What is asked for now: the pilot's controls, whatever device moves them. `with_demo` puts the demo values over them.
func wanted(with_demo := true) -> Dictionary:
	var out := {"pitch": Props.get_f("controls/pitch"), "roll": Props.get_f("controls/roll"), "yaw": Props.get_f("controls/yaw"),
		"power": Props.get_f("controls/throttle"), "flaps": float(Props.get_v("controls/flaps", 0)), "trim": Props.get_f("controls/pitch_trim"),
		"brake": maxf(Props.get_f("controls/brake_left"), Props.get_f("controls/brake_right"))}
	if with_demo:
		out.merge(demo, true)
	return out


## One physics tick instead of FDM.step.
func tick(node: FdmNode, dt: float) -> void:
	var f := node.fdm
	node._prev_q = f.q
	var w := wanted()
	var k := 1.0 - exp(-EASE * dt)
	for a in ["pitch", "roll", "yaw", "power", "trim", "brake"]:
		value[a] = lerpf(float(value[a]), float(w[a]), k)
	_surfaces(f, int(w.flaps), dt)
	_lean(dt)
	f.q = FDM.euler_to_quat(deg_to_rad(att.x), deg_to_rad(att.y), _heading + deg_to_rad(att.z))
	f.v_b = Basis(f.q).transposed() * _v_ned  # the same flight path whatever the attitude
	f.w_b = Vector3.ZERO
	var rpm: Array = tilt.rpm
	f.prop.rpm = lerpf(f.prop.rpm, lerpf(float(rpm[0]), float(rpm[1]), float(value.power)), 1.0 - exp(-RPM_EASE * dt))
	node._publish()


func _surfaces(f: FDM, flap_detent: int, dt: float) -> void:
	var c := f.fcs
	c.pitch = value.pitch
	c.roll = value.roll
	c.yaw = value.yaw
	c.pitch_trim = value.trim
	c.flap_cmd = clampi(flap_detent, 0, c.flap_detents() - 1)
	c.flaps_powered = true
	c.bank = 0.0  # no wing-levelling aileron: the surfaces show the pilot's hand only
	c.update(dt)
	value.flaps = c.flap_deg / maxf(float(c._flap_detents[-1]), 1.0)


func _lean(dt: float) -> void:
	var k := 1.0 - exp(-TILT_EASE * dt)
	var t := clampf(float(value.trim) / float(tilt.trim_full), -1.0, 1.0)
	att.y = lerpf(att.y, float(tilt.pitch) * float(value.pitch) + float(tilt.trim) * t, k)
	att.z = lerpf(att.z, float(tilt.yaw) * float(value.yaw), k)
	if _levelling:
		att.x = lerpf(att.x, 0.0, k)
		_levelling = absf(att.x) > 0.2 and absf(float(value.roll)) < 0.3
	att.x = clampf(att.x + float(tilt.roll_rate) * float(value.roll) * dt, -float(tilt.roll_max), float(tilt.roll_max))
