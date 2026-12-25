class_name TerrainAhead
extends RefCounted
## The look-ahead of the EGPWS: does the path of the next minute meet the ground? Pure: the terrain comes in as a Callable.
## CAUTION when the conflict is within about 60 s (TERRAIN AHEAD), WARNING within about 30 s (TERRAIN AHEAD, PULL UP)
## (Honeywell EGPWS Pilot Guide 060-4241-000, "Terrain Look Ahead Alerting"). The guide leaves the ribbon's shape to the
## unit; here the path is the present vertical speed and turn, and the clearance asked for grows with the distance from the nearest
## aerodrome (100 ft within 5 NM, 300 ft to 15 NM, 500 ft beyond, the descending figures of FAA TSO-C151). Near an aerodrome
## the ground at field level is the runway, not a conflict.

enum { CLEAR, CAUTION, WARNING }

const STEP_S := 5.0
const CAUTION_S := 60.0
const WARNING_S := 30.0
const NM := 1852.0
const FT := 0.3048
const NEAR_NM := 5.0
const FIELD_ABOVE_M := 60.0  # within NEAR_NM only ground this far above the field counts


## Clearance (m) wanted `nm` from the nearest aerodrome.
static func clearance_m(nm: float) -> float:
	if nm <= NEAR_NM:
		return 100.0 * FT
	if nm <= 15.0:
		return remap(nm, NEAR_NM, 15.0, 100.0, 300.0) * FT
	return remap(minf(nm, 20.0), 15.0, 20.0, 300.0, 500.0) * FT


## The nearest aerodrome (x, y, elevation) to `p`; NAN x when there is none.
static func nearest(fields: PackedVector3Array, p: Vector2) -> Vector3:
	var best := Vector3(NAN, NAN, 0.0)
	var d := INF
	for f in fields:
		var e := p.distance_squared_to(Vector2(f.x, f.y))
		if e < d:
			d = e
			best = f
	return best


## `pos` ENU m (z above sea level), ground speed m/s, track and turn rate rad(/s), vertical speed m/s, `height` func(e, n) -> m.
static func look(pos: Vector3, gs: float, track: float, turn: float, vs: float, height: Callable, field: Vector3) -> int:
	var p := Vector2(pos.x, pos.y)
	var t := 0.0
	while t < CAUTION_S:
		t += STEP_S
		var hdg := track + turn * minf(t, 20.0)  # a turn is not held for ever
		p += Vector2(sin(hdg), cos(hdg)) * gs * STEP_S
		var g := float(height.call(p.x, p.y))
		var nm := INF if is_nan(field.x) else p.distance_to(Vector2(field.x, field.y)) / NM
		if nm <= NEAR_NM and g < field.z + FIELD_ABOVE_M:
			continue
		if g > pos.z + vs * t - clearance_m(nm):
			return WARNING if t <= WARNING_S else CAUTION
	return CLEAR
