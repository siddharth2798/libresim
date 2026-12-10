class_name Gfc700Servos
extends RefCounted
## The GFC 700 servos: pitch, roll and yaw servos move the pilot's controls (controls/pitch, roll, yaw: the yoke and pedals move
## in the cockpit, like a real servo driving the cables) and the pitch-trim servo runs the trim (controls/pitch_trim), so the
## autopilot flies through the same elevator, trim and ailerons the pilot does: an out-of-trim start, a power change or a speed
## change is flown out by the elevator first and then trimmed off, as the real autotrim offloads the pitch servo.
## The pilot's own input still arrives: whatever an input device wrote into controls/<axis> since our last write is the pilot's
## stick (a keyboard at rest writes 0), and it ADDS to the servo: as on the real GFC 700 the pilot overpowers the torque-limited
## servo (it slips) and the AP stays engaged. The autotrim keeps offloading the elevator servo, so a sustained force runs the
## trim against the pilot and the aircraft ends up out of trim; let go, the servo flies back to the target and the trim runs
## back. Elevator servo held off neutral for MISTRIM_S: mistrim ("UP" / "DN", ap/mistrim: amber ELE on the PFD). Any manual
## trim (the trim prop moved by someone else) is reported as `override` (the node drops the AP, like the MEPT switch).

const KP_TH := 2.6  # elevator per rad of pitch error
const KI_TH := 1.2  # 1/s
const KQ := 0.9  # elevator per rad/s of pitch rate
const KP_PHI := 1.6  # aileron per rad of bank error
const KI_PHI := 0.4
const KR_P := 1.0  # aileron per rad/s of roll rate
const K_YD := 0.9  # rudder per rad/s of uncoordinated yaw rate
const SERVO_MAX := 0.6  # the servos' authority (torque limited), stick units
const YD_MAX := 0.3
const TRIM_RATE := 0.045  # trim units per second (the trim servo; the pilot's trim switch is 0.15)
const K_TRIM := 0.6  # 1/s: trim rate per unit of elevator servo offset
const TRIM_DEAD := 0.015
const MISTRIM := 0.18
const MISTRIM_S := 2.0
const AXES := ["pitch", "roll", "yaw"]

var pilot := {"pitch": 0.0, "roll": 0.0, "yaw": 0.0}  # the pilot's own stick and pedals
var servo := {"pitch": 0.0, "roll": 0.0, "yaw": 0.0}  # what the servos add
var _written := {}  # axis -> the value we last wrote (absent: we do not drive it)
var _trim_written := NAN
var _i_th := 0.0
var _i_phi := 0.0
var _mistrim_t := 0.0
var override := false  # the pilot trimmed (manual electric trim) while the autopilot flew (this tick)
var mistrim := ""  # "", "UP", "DN"


## The pilot's stick: what an input wrote since our last write (else it has not changed).
func read_pilot() -> void:
	for a in AXES:
		var v := Props.get_f("controls/" + a)
		if not _written.has(a) or absf(v - float(_written[a])) > 1e-6:
			pilot[a] = v


## One tick. pitch_cmd / bank_cmd in rad, `ap` = pitch and roll servos engaged, `yd` = yaw damper engaged, `cws` = servos
## released (control wheel steering). Writes controls/{pitch, roll, yaw, pitch_trim}.
func update(i: Gfc700Inputs, ap: bool, yd: bool, cws: bool, pitch_cmd: float, bank_cmd: float) -> void:
	read_pilot()
	override = false
	var flying := ap and not cws
	_trim(i, flying)
	if flying:
		var e := pitch_cmd - i.pitch
		_i_th = clampf(_i_th + KI_TH * e * i.dt, -0.4, 0.4)
		servo.pitch = clampf(KP_TH * e + _i_th - KQ * i.q, -SERVO_MAX, SERVO_MAX)
		var b := bank_cmd - i.roll
		if absf(b) < deg_to_rad(4.0):  # the integrator trims out a steady rolling moment, not the roll-in itself
			_i_phi = clampf(_i_phi + KI_PHI * b * i.dt, -0.15, 0.15)
		servo.roll = clampf(KP_PHI * b + _i_phi - KR_P * i.p, -SERVO_MAX, SERVO_MAX)
		_put("pitch", pilot.pitch + servo.pitch)  # the servo slips: the pilot's force adds, the servo holds at most SERVO_MAX
		_put("roll", pilot.roll + servo.roll)
		_mistrim(i)
	else:
		_release("pitch")
		_release("roll")
		_i_th = 0.0
		_i_phi = 0.0
		_mistrim_t = 0.0
		mistrim = ""
	if yd:
		var coord := Gfc700Inputs.G * tan(i.roll) / maxf(i.tas, 25.0)  # the yaw rate of a coordinated turn
		servo.yaw = clampf(-K_YD * (i.r - coord * cos(i.roll)), -YD_MAX, YD_MAX)
		_put("yaw", pilot.yaw + servo.yaw)
	else:
		_release("yaw")


## The trim servo offloads the elevator servo; a trim moved by anyone else is the pilot's trim switch (an override).
func _trim(i: Gfc700Inputs, flying: bool) -> void:
	var t := Props.get_f("controls/pitch_trim")
	if not is_nan(_trim_written) and absf(t - _trim_written) > 1e-6:
		override = true  # manual electric trim / trim wheel while the autopilot flies
	if not flying or i.trim_jammed:
		_trim_written = NAN if not flying else t
		return
	var off: float = servo.pitch
	var rate := 0.0
	if absf(off) > TRIM_DEAD:
		rate = clampf(K_TRIM * off, -TRIM_RATE, TRIM_RATE)
	t = clampf(t + rate * i.dt, -1.0, 1.0)
	_i_th = clampf(_i_th - rate * i.dt, -0.4, 0.4)  # the trim takes over what the integrator held: no bump
	Props.set_v("controls/pitch_trim", t)
	_trim_written = t


func _mistrim(i: Gfc700Inputs) -> void:
	if absf(servo.pitch) > MISTRIM:
		_mistrim_t += i.dt
	else:
		_mistrim_t = 0.0
	mistrim = ("UP" if servo.pitch > 0.0 else "DN") if _mistrim_t > MISTRIM_S else ""


func _put(a: String, v: float) -> void:
	v = clampf(v, -1.0, 1.0)
	Props.set_v("controls/" + a, v)
	_written[a] = v


## The servo lets go: the control goes back to where the pilot holds it.
func _release(a: String) -> void:
	servo[a] = 0.0
	if _written.has(a):
		_written.erase(a)
		Props.set_v("controls/" + a, pilot[a])


## A new engagement: the stick as the pilot holds it now, no trim history.
func engage_reset() -> void:
	read_pilot()
	_trim_written = NAN
