extends RefCounted
## Hover notes of the circuit breakers (cockpit levers "brk_<id>", controls/electrical/breakers/<id>: 1 in, 0 out).

const PATH := "controls/electrical/breakers/"
const NAMES := {
	"alt_fld": "Alternator field", "flap": "Flaps", "pitot_ht": "Pitot heat", "inst": "Instruments", "int_lt": "Interior lights",
	"nav_lt": "Nav lights", "ldg_lt": "Landing and taxi lights", "bcn_lt": "Beacon", "strb_lt": "Strobes",
	"turn_coord": "Turn coordinator", "radio_1": "COM1 and NAV1", "radio_2": "COM2 and NAV2", "radio_3": "GPS",
	"radio_4": "ADF and DME", "radio_5": "Transponder", "auto_pilot": "Autopilot (not fitted)",
}


static func title(id: String) -> String:
	if not id.begins_with("brk_"):
		return ""
	var k := id.trim_prefix("brk_")
	return "%s breaker" % NAMES.get(k, k.replace("_", " ").capitalize())


static func owns(path: String) -> bool:
	return path.begins_with(PATH)


static func state(value: Variant) -> String:
	return "In" if value == null or float(value) >= 0.5 else "Out (no power)"
