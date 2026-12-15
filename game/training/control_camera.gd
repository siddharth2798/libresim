class_name ControlCamera
extends RefCounted
## The controls lesson's camera (training/control_lesson.gd): the best seat for each control, eased from one to the next, and
## turned by a drag. It drives the flight's own CameraRig node (clouds and sun glare hang on it) while the rig's own code is
## switched off. A seat is the control's look block: from / at in render metres from the CG on the aircraft's heading (not its
## tilt, or a tilt would not be seen), and the half height that must stay in view. The aircraft is kept in the middle of the
## part of the screen the panels leave free. Pure maths in the statics.

const FOV := 30.0
const EASE := 3.2  # 1/s
const WIDE := 1.95  # half width wanted, in half heights
const PITCH := [0.15, PI - 0.5]  # the drag stays off straight up and down
const DRAG := Vector2(0.008, 0.006)  # rad per unit

var orbit := Vector2.ZERO  # dragged yaw, pitch (rad)
var _from := Vector3.ZERO
var _at := Vector3.ZERO
var _half := 3.5
var _set := false


func jump() -> void:
	_set = false


func drag(relative: Vector2) -> void:
	orbit = Vector2(orbit.x - relative.x * DRAG.x, clampf(orbit.y - relative.y * DRAG.y, -1.4, 1.4))


## Move toward `look`'s seat and place `cam`. `free`: the screen rectangle the panels leave, of a screen `vs`.
func update(cam: Camera3D, look: Dictionary, origin: Vector3, heading: Basis, vs: Vector2, free: Rect2, dt: float) -> void:
	var k := 1.0 - exp(-EASE * dt) if _set and not Motion.reduced() else 1.0
	_set = true
	_from = _from.lerp(_v(look.from), k)
	_at = _at.lerp(_v(look.at), k)
	_half = lerpf(_half, float(look.half), k)
	var d := distance(_half, vs, free)
	var dir := turned(_from - _at, orbit)
	var target := origin + heading * _at
	var place := target + heading * dir * d
	cam.fov = FOV
	cam.look_at_from_position(place, target)
	cam.global_position -= cam.global_transform.basis * offset(d, vs, free)


static func _v(a: Array) -> Vector3:
	return Vector3(float(a[0]), float(a[1]), float(a[2]))


## How far back the camera must be to keep `half` metres up and down, and WIDE times that sideways, inside `free`.
static func distance(half: float, vs: Vector2, free: Rect2) -> float:
	var f := free.size.max(Vector2(80.0, 80.0))
	var units := maxf(half * vs.y / f.y, half * WIDE * vs.y / f.x)
	return units / tan(deg_to_rad(FOV) * 0.5)


## The unit direction of `v` turned by the drag: yaw about up, then pitch within PITCH.
static func turned(v: Vector3, by: Vector2) -> Vector3:
	var polar := clampf(acos(clampf(v.normalized().y, -1.0, 1.0)) + by.y, PITCH[0], PITCH[1])
	var azimuth := atan2(v.x, v.z) + by.x
	return Vector3(sin(azimuth) * sin(polar), cos(polar), cos(azimuth) * sin(polar))


## Camera-frame shift (m) that puts the target in the middle of `free` instead of the screen's.
static func offset(d: float, vs: Vector2, free: Rect2) -> Vector3:
	var per := 2.0 * d * tan(deg_to_rad(FOV) * 0.5) / vs.y
	var c := free.get_center() - vs * 0.5
	return Vector3(c.x * per, -c.y * per, 0.0)
