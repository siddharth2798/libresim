extends RefCounted
## Cockpit hover note words for the C208 G1000 bezel controls (aircraft/c208/aircraft.json cockpit.levers g1000_*), used
## by cockpit_tip_text.gd: the NAV and COM dual knobs and their transfer keys, BARO and the map RANGE knob.

const NAMES := {
	"nav_outer": "NAV 1 standby, MHz (outer knob)", "nav_inner": "NAV 1 standby, kHz (inner knob)",
	"nav_swap": "NAV 1 transfer (active and standby trade)", "com_outer": "COM 1 standby, MHz (outer knob)",
	"com_inner": "COM 1 standby, kHz (inner knob)", "com_swap": "COM 1 transfer (active and standby trade)",
	"baro": "Altimeter setting (BARO)", "crs": "Course (CRS)", "range": "Map range",
}
const DRIVES := ["controls/nav1/standby_mhz", "controls/com1/standby_mhz", "controls/nav1/freq_mhz",
	"controls/com1/freq_mhz", "instruments/altimeter/kollsman_inhg", "controls/g1000/map_range_nm"]


## The name for a lever id g1000_<x>_<L|R|mfd>, "" when the id is not one of ours.
static func title(id: String) -> String:
	if not id.begins_with("g1000_"):
		return ""
	var key := id.trim_prefix("g1000_")
	key = key.substr(0, key.rfind("_"))
	return str(NAMES.get(key, ""))


static func owns(path: String) -> bool:
	return path in DRIVES


static func hint(drive: String) -> String:
	if drive == "instruments/altimeter/kollsman_inhg":
		return "wheel or drag to turn · click for STD 29.92"
	if drive.ends_with("/freq_mhz"):
		return "Click"
	return "wheel or drag to turn" if owns(drive) else ""


static func state(path: String, value: Variant) -> String:
	var v := 0.0 if value == null else float(value)
	match path:
		"controls/nav1/standby_mhz", "controls/nav1/freq_mhz":
			return "%.2f standby · %.2f active" % [Props.get_f("controls/nav1/standby_mhz"), Props.get_f("controls/nav1/freq_mhz")]
		"controls/com1/standby_mhz", "controls/com1/freq_mhz":
			return "%.3f standby · %.3f active" % [Props.get_f("controls/com1/standby_mhz"), Props.get_f("controls/com1/freq_mhz")]
		"instruments/altimeter/kollsman_inhg":
			return "%.2f inHg (%d hPa)" % [v, roundi(v * Units.INHG / 100.0)]
		"controls/g1000/map_range_nm":
			return "%s nm" % ("%d" % roundi(v) if v >= 1.0 else "%.1f" % v)
	return ""
