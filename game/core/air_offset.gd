class_name AirOffset
extends RefCounted
## Where an airborne start begins when it is not on the extended centreline: setup.air_offset (a challenge's own, e.g. the
## Indus valley into Leh, where terrain rises above a straight-in 3 degree path from 3 nm out).
##   {}                                       on the extended centreline, air_nm out, on the runway heading (the default)
##   {"deg": 26, "side": "left", "join_nm": 1.2}
##       the start lies air_nm from the threshold on a line `deg` degrees off the extended centreline, on the `side` of the
##       final as the pilot flying it sees it, and heads for the point join_nm out on the extended centreline
##       (default 1.5); the height stays air_ft above the threshold.
## Pure: no nodes, tested in tests/test_air_offset.gd. Angles are in the world (grid) frame, like the runway heading.

const NM := 1852.0
const JOIN_NM := 1.5
const CLEAR_M := 30.0
const LIFT_M := 150.0


## {pos: Vector2 (east, north m), hdg: degrees} of the start. thr: the threshold, hdg: the runway heading (degrees).
static func place(thr: Vector2, hdg: float, nm: float, offset: Dictionary) -> Dictionary:
	var back := hdg + 180.0
	if offset.is_empty():
		return {"pos": thr + _dir(back) * nm * NM, "hdg": hdg}
	var side := -1.0 if str(offset.get("side", "left")) == "right" else 1.0  # left of the final = clockwise from the back course
	var b := back + side * float(offset.get("deg", 0.0))
	var pos := thr + _dir(b) * nm * NM
	var join := thr + _dir(back) * float(offset.get("join_nm", JOIN_NM)) * NM
	var to := join - pos
	return {"pos": pos, "hdg": fposmod(rad_to_deg(atan2(to.x, to.y)), 360.0)}


## The start height `alt` (m), or LIFT_M above the ground when the first kilometre ahead of the start `q` (place()) rises to
## within CLEAR_M of it: straight in to Leh's runway 25 the start lay inside the mountain. ground: Callable(east, north) -> m.
static func clear_alt(alt: float, q: Dictionary, ground: Callable) -> float:
	var top := -INF
	for d: float in [0.0, 250.0, 500.0, 750.0, 1000.0]:
		var at: Vector2 = q.pos + _dir(q.hdg) * d
		top = maxf(top, float(ground.call(at.x, at.y)))
	return alt if alt - top >= CLEAR_M else top + LIFT_M


## The parts of an offset that are wrong ("" = fine): for the challenge checks.
static func error(offset: Variant) -> String:
	if not offset is Dictionary:
		return "air_offset must be an object"
	for k in offset:
		if not k in ["deg", "side", "join_nm"]:
			return "air_offset: unknown key '%s' (deg, side, join_nm)" % k
	if offset.is_empty():
		return ""
	if not str(offset.get("side", "left")) in ["left", "right"]:
		return "air_offset.side must be left or right"
	if absf(float(offset.get("deg", 0.0))) > 90.0 or float(offset.get("join_nm", JOIN_NM)) < 0.0:
		return "air_offset: deg within 90, join_nm 0 or more"
	return ""


static func _dir(deg: float) -> Vector2:
	return Vector2(sin(deg_to_rad(deg)), cos(deg_to_rad(deg)))
