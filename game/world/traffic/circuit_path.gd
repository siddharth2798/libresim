class_name CircuitPath
extends RefCounted
## The left-hand aerodrome circuit of one runway as a closed line, in the runway's own frame: x along the landing
## direction from the threshold, y to the left (m). Pure geometry, no allocation per call: at() fills the fields.
##   s = 0 at the threshold, along the runway and the upwind leg, crosswind, downwind, base, final, and total(ext) is the
##   threshold again. `ext` (m) stretches the downwind leg: how an aircraft waits for the one ahead.
## Circuit height 1000 ft above the field, downwind 1400 m abeam, turns of 350 m radius (23 deg of bank at 75 kt).

const HEIGHT := 304.8       # m above the field
const ABEAM := 1400.0       # downwind leg from the centreline
const R := 350.0            # turn radius
const BASE_X := -1700.0     # base leg, behind the threshold
const UPWIND_MIN := 2100.0  # the crosswind turn is not before this (500 ft reached)
const JOIN_M := 6000.0   # a newcomer starts this far outside the downwind leg
const TOUCH_X := 250.0      # aiming point past the threshold
const GLIDE := 0.0752       # tan(4.3 deg)
const ARC := R * PI / 2.0

var length: float           # runway length
var turn_x: float           # crosswind leg
var s_cross: float          # start of each part (without ext)
var s_down: float
var s_base: float           # where the turn to base starts: an aircraft that must wait holds s here and grows ext
var s_final: float          # rolled out on final
var _s0: float

# filled by at()
var x := 0.0
var y := 0.0
var th := 0.0               # track, rad to the left of the runway direction
var turning := false


func _init(runway_m: float) -> void:
	length = runway_m
	turn_x = maxf(runway_m + 150.0, UPWIND_MIN)
	s_cross = turn_x - R
	s_down = s_cross + ARC + (ABEAM - 2.0 * R) + ARC
	s_base = s_down + (turn_x - BASE_X - 2.0 * R)
	s_final = s_base + ARC + (ABEAM - 2.0 * R) + ARC
	_s0 = s_final - BASE_X - R


## Once round, threshold to threshold.
func total(ext := 0.0) -> float:
	return _s0 + ext


func at(s: float, ext := 0.0) -> void:
	turning = false
	if s < s_cross:
		_put(s, 0.0, 0.0)
	elif s < s_cross + ARC:
		_arc(turn_x - R, R, s - s_cross, 0.0)
	elif s < s_down - ARC:
		_put(turn_x, R + s - s_cross - ARC, PI / 2.0)
	elif s < s_down:
		_arc(turn_x - R, ABEAM - R, s - s_down + ARC, PI / 2.0)
	elif s <= s_base:  # the stretch is flown with s held at s_base
		_put(turn_x - R - (s - s_down) - (ext if s == s_base else 0.0), ABEAM, PI)
	elif s < s_base + ARC:
		_arc(BASE_X + R - ext, ABEAM - R, s - s_base, PI)
	elif s < s_final - ARC:
		_put(BASE_X - ext, ABEAM - R - (s - s_base - ARC), PI * 1.5)
	elif s < s_final:
		_arc(BASE_X + R - ext, R, s - s_final + ARC, PI * 1.5)
	else:
		_put(BASE_X + R - ext + s - s_final, 0.0, TAU)


## Joining from outside: `d` metres flown from JOIN_M out, straight at the field abeam its middle, then a right turn onto
## downwind; returns s there once it is on downwind, else -1.
func join(d: float) -> float:
	var x0 := length * 0.5 + R
	var turn := (d - JOIN_M) / R
	turning = turn > 0.0
	if turn <= 0.0:
		x = x0
		y = ABEAM + R + JOIN_M - d
		th = -PI * 0.5
		return -1.0
	turn = minf(turn, PI * 0.5)
	x = x0 - R + R * cos(turn)
	y = ABEAM + R - R * sin(turn)
	th = -PI * 0.5 - turn
	if turn < PI * 0.5:
		return -1.0
	return s_down + turn_x - R - x


## Height (m above the field) of the approach at s: the glide path to the aiming point, at most the circuit height.
func approach_height(s: float, ext: float) -> float:
	return clampf((total(ext) + TOUCH_X - s) * GLIDE, 0.0, HEIGHT)


## The leg as a pilot or a controller names it.
func leg(s: float) -> String:
	if s < s_cross + ARC * 0.5:
		return "upwind"
	if s < s_down - ARC * 0.5:
		return "crosswind"
	if s < s_base + ARC * 0.5:
		return "downwind"
	return "base" if s < s_final - ARC * 0.5 else "final"


func _put(px: float, py: float, track: float) -> void:
	x = px
	y = py
	th = track


## A left turn about (cx, cy), `d` metres after the track was `from`.
func _arc(cx: float, cy: float, d: float, from: float) -> void:
	th = from + d / R
	x = cx + R * sin(th)
	y = cy - R * cos(th)
	turning = true
