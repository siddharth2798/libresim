extends RefCounted
## Cockpit hover note words for the C208 GFC 700 controls (aircraft/c208/aircraft.json cockpit.levers afcs_*), used by
## cockpit_tip_text.gd: names, the keys bound to them, how the knobs are worked and what each reads (mode active or
## armed, as the 2D strip ui/gauges/g1000_afcs_keys.gd shows it; the bug, course and preselect values).

const NAMES := {
	"ap": "Autopilot (AP)", "fd": "Flight director (FD)", "yd": "Yaw damper (YD)", "bank": "Low bank (BANK)",
	"hdg": "Heading mode (HDG)", "nav": "Navigation mode (NAV)", "apr": "Approach mode (APR)", "bc": "Back course (BC)",
	"alt": "Altitude hold (ALT)", "vs": "Vertical speed (VS)", "flc": "Flight level change (FLC)",
	"vnv": "Vertical navigation (VNV)", "nose_up": "Nose up", "nose_dn": "Nose down", "ga": "Go-around (GA)",
	"disc_L": "Captain AP disconnect", "disc_R": "First officer AP disconnect",
	"hdg_knob": "Heading bug (HDG)", "crs_knob": "Course (CRS)", "alt_knob": "Altitude preselect (ALT SEL)",
}
const KNOBS := {"controls/g1000/hdg_bug_deg": ["afcs_hdg_left", "afcs_hdg_right"],
	"controls/g1000/alt_sel_ft": ["afcs_alt_down", "afcs_alt_up"], "controls/afcs/crs_turn": ["afcs_crs_left", "afcs_crs_right"]}


## The name for a lever id afcs_<x>, "" when the id is not one of ours.
static func title(id: String) -> String:
	return str(NAMES.get(id.trim_prefix("afcs_"), "")) if id.begins_with("afcs_") else ""


static func owns(path: String) -> bool:
	return path.begins_with("controls/afcs/") or KNOBS.has(path)


## Key actions that move `path` (ControlActions AFCS), [] when none.
static func actions(path: String) -> Array:
	if KNOBS.has(path):
		return KNOBS[path]
	if path.begins_with("controls/afcs/") and ControlActions.PULSES.has("afcs_" + path.get_file()):
		return ["afcs_" + path.get_file()]
	return []


static func hint(drive: String) -> String:
	if drive == "controls/g1000/hdg_bug_deg":
		return "wheel or drag to turn · click to sync"
	return "wheel or drag to turn" if KNOBS.has(drive) else ""


static func state(path: String, _value: Variant) -> String:
	match path:
		"controls/g1000/hdg_bug_deg":
			return "%03d°" % posmod(roundi(Props.get_f(path)), 360)
		"controls/g1000/alt_sel_ft":
			return "%d ft" % roundi(Props.get_f(path))
		"controls/afcs/crs_turn":
			var src := int(Props.get_v("controls/g1000/cdi_src", 0))
			return "%03d°" % posmod(roundi(Props.get_f("controls/nav%d/obs_deg" % src)), 360) if src > 0 else "GPS course"
	return ["", "Armed", "Active"][G1000AfcsKeys.state(path.get_file())]
