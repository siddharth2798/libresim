class_name MagneticCompass
extends Node
## Pendulous magnetic compass. The card hangs along the apparent vertical
## (specific force), so in turns and accelerations it reads the Earth's field
## projected onto a tilted plane -> real northerly-turning and acceleration
## errors. Card motion is a damped 2nd-order system (overshoot / swing).
## The field is the local one at the aircraft (core/mag_field.gd: variation and dip by position, plus the grid
## convergence, since the FDM's north is grid north): Mumbai about 0 deg / 28 deg dip, Kochi 1.5 W / 8, Leh 2.45 E / 53.5.

const WN := 2.5   # rad/s card natural frequency
const ZETA := 0.45
const TICK_HZ := 30.0  # docs/USAGE.md "Tick rates"

var _tick := TickRate.new(TICK_HZ)

var fdm: FDM
var _card := 0.0  # rad, magnetic heading shown
var _rate := 0.0


func _physics_process(dt: float) -> void:
	if SimHold.paused():  # the card holds while paused
		return
	var h := _tick.step(dt)
	if h > 0.0:
		update(h)


## Advances the card by `dt`, the true time since the last run.
func update(dt: float) -> void:
	if fdm == null:
		return
	var r_bn := Basis(fdm.q)
	var sf := r_bn * fdm.accel_b
	var up := sf.normalized() if sf.length() > 1.0 else Vector3(0, 0, -1)  # NED "up" seen by the float
	# Earth field (NED, grid axes): magnetic north lies at grid azimuth -(grid -> magnetic offset), dipping down
	var f := MagField.at(_pos())
	var decl := deg_to_rad(f.x - f.y)
	var dip := deg_to_rad(f.z)
	var b := Vector3(cos(dip) * cos(decl), cos(dip) * sin(decl), sin(dip))
	var b_plane := b - up * b.dot(up)  # field in the card plane
	var nose := r_bn * Vector3(1, 0, 0)
	var nose_plane := nose - up * nose.dot(up)
	var right_plane := up.cross(nose_plane)  # NED: up x fwd = left... use sign below
	var x := b_plane.dot(nose_plane)
	var y := -b_plane.dot(right_plane)
	var target := -atan2(y, x)  # heading of the nose relative to magnetic north
	var err := wrapf(target - _card, -PI, PI)
	_rate += (WN * WN * err - 2.0 * ZETA * WN * _rate) * dt
	_card = wrapf(_card + _rate * dt, 0.0, TAU)
	Props.set_v("instruments/compass_deg", fposmod(rad_to_deg(_card), 360.0))


func settle() -> void:
	if fdm:
		_card = fposmod(fdm.euler().z + deg_to_rad(MagField.grid_to_mag_at(_pos())), TAU)
		_rate = 0.0


## The aircraft's world position (ENU metres, east and north).
func _pos() -> Vector2:
	var p: Vector3 = Props.get_v("fdm/position_enu", Vector3.ZERO)
	return Vector2(p.x, p.y)
