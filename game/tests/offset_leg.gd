extends RefCounted
## The track a scripted pilot flies from an offset air start (setup.air_offset, core/air_offset.gd: the Indus valley into Leh):
## straight for the join point on the extended centreline, then a rate-limited turn onto the line that starts a turn's lead
## before it, sized from the ground speed and a 20 degree bank. NAN once lined up (or with no offset): the pilot's own
## centreline loops fly from there. A rule from the setup's geometry, no challenge ids. Test-only (the probe pilots).

const NM := 1852.0
const BANK_DEG := 20.0
const LINED_UP_M := 25.0  # this close to the line and the centreline loops take over
const NEAR_M := 600.0  # no leg this close to the threshold: the pilots' flare and de-crab own it


## Track (degrees) for the aircraft at `along` / `cross` (m, cross + = right of the line, runway frame), or NAN.
static func track(offset: Dictionary, rwy_hdg: float, along: float, cross: float, gs_mps: float) -> float:
	if offset.is_empty() or along > -NEAR_M or absf(cross) < LINED_UP_M:
		return NAN
	var join := -float(offset.get("join_nm", AirOffset.JOIN_NM)) * NM
	var to_join := Vector2(join - along, -cross)  # (along, cross) to the join point
	var leg := rad_to_deg(atan2(to_join.y, to_join.x))  # the leg's angle to the runway heading (+ = right)
	var r := gs_mps * gs_mps / (9.81 * tan(deg_to_rad(BANK_DEG)))
	var lead := r * tan(deg_to_rad(absf(leg)) * 0.5)
	if along < join - lead and to_join.x > 0.0:
		return rwy_hdg + leg
	var cut := clampf(absf(cross) / maxf(r, 1.0) * 60.0, 3.0, clampf(absf(leg), 3.0, 45.0))  # the turn onto the line, easing off as it closes
	return rwy_hdg - signf(cross) * cut
