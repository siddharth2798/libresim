class_name AirDataSource
extends RefCounted
## Which air data reference (ADR) of an airliner still works, from the failure list: failures/adr_1, adr_2, adr_3
## (failures/adr = all three). Shared by the PFD's air data, the control law, the autoflight and the E/WD.
## One lost: the PFD reads the next one (1, then the spare 3, then 2). A simplification: in the real aircraft the pilot
## does that with the AIR DATA selector, which this cockpit does not have. Two lost: alternate law, autopilots and
## autothrust off (docs/knowledge/aircraft/a320_fbw.md). Three lost: no speed, altitude or V/S either; the inertial part
## (attitude, heading) is separate, failures/adirs.

const ORDER := [1, 3, 2]


## Numbers of the lost references, ascending.
static func lost() -> Array:
	var all := Props.get_b("failures/adr")
	return [1, 2, 3].filter(func(n: int) -> bool: return all or Props.get_b("failures/adr_%d" % n))


## The reference the PFD shows, 0 when none is left.
static func selected() -> int:
	var gone := lost()
	for n: int in ORDER:
		if not n in gone:
			return n
	return 0


static func ok() -> bool:
	return selected() != 0
