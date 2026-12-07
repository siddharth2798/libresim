class_name SpanGust
extends RefCounted
## Gusts that differ across the span. The weather used to sample thermals and storm drafts only at the aircraft's centre, so a
## thermal edge lifted both wings alike. Now Weather samples the vertical air at each wingtip (CloudPhysics.up_at, the same
## field) and turns the difference into a rotary gust: an updraft stronger under the right wing is, to the wing, what rolling
## right is (the right wing meets air coming up), so the aerodynamics see p_aero = p - p_g with
##   p_g = -(w_up_right - w_up_left) / span
## and Clp rolls the aircraft away from the stronger lift (left), as a glider pilot feels at a thermal edge. Bank is ignored
## (the field varies over tens of metres, the tips move a metre or two). Added to the Dryden rotary gust p_g of
## world/turbulence.gd, which models the random part; this is the part the weather field knows.


## Right wingtip offset (ENU m) at heading psi (rad, from north, clockwise) for a span (m).
static func right_tip(psi: float, span: float) -> Vector3:
	return Vector3(cos(psi), -sin(psi), 0.0) * (0.5 * span)


## Roll gust (rad/s, body p) from the vertical air of `cloud` (CloudPhysics.up_at, or anything with up_at(p, agl, dens))
## at the two tips. No allocation: Weather calls this every physics tick.
static func roll_rate(cloud: Object, pos: Vector3, agl: float, dens: float, psi: float, span: float) -> float:
	if span <= 0.5 or cloud == null:
		return 0.0
	var r := right_tip(psi, span)
	return -(float(cloud.up_at(pos + r, agl, dens)) - float(cloud.up_at(pos - r, agl, dens))) / span
