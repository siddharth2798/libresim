class_name Adirs
extends Node
## Air data inertial reference system of an airliner: the attitude and heading source of the PFD / ND,
## separate from the C172's vacuum gyros (gyro_instruments.gd) and perfect unless failed.
## In: fdm/{pitch_rad, roll_rad, heading_rad, track_rad, accel_body}; failures/adirs (an air data failure, adr_*, leaves attitude and heading).
## Out: instruments/adirs/{pitch_rad, roll_rad, heading_deg (magnetic), track_deg (magnetic),
## slip (-1..1, + = ball right of centre, 1 = a quarter g sideways), valid}.

const G := 9.80665  # magnetic = the FDM's grid heading + the local field's offset (core/mag_field.gd)
const TICK_HZ := 30.0  # docs/USAGE.md "Tick rates"

var _tick := TickRate.new(TICK_HZ)


func _physics_process(dt: float) -> void:
	if _tick.step(dt) > 0.0:
		publish()


## Slip ball from the body-axes specific force (y right): the ball rolls toward the low side.
static func slip_of(accel_body: Vector3) -> float:
	return clampf(-accel_body.y / G / 0.25, -1.0, 1.0)


func publish() -> void:
	var ok := not Props.get_b("failures/adirs")
	Props.set_v("instruments/adirs/valid", ok)
	Props.set_v("instruments/adirs/pitch_rad", Props.get_f("fdm/pitch_rad") if ok else 0.0)
	Props.set_v("instruments/adirs/roll_rad", Props.get_f("fdm/roll_rad") if ok else 0.0)
	var off := MagField.aircraft_offset()
	Props.set_v("instruments/adirs/heading_deg", fposmod(rad_to_deg(Props.get_f("fdm/heading_rad")) + off, 360.0) if ok else 0.0)
	Props.set_v("instruments/adirs/track_deg", fposmod(rad_to_deg(Props.get_f("fdm/track_rad")) + off, 360.0) if ok else 0.0)
	Props.set_v("instruments/adirs/slip", slip_of(Props.get_v("fdm/accel_body", Vector3.ZERO)) if ok else 0.0)
