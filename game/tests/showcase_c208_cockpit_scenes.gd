extends RefCounted
## C208 cockpit look checks for tests/debug_showcase.gd (merged into the scene list there): the pilot's view of the
## Caravan G1000 panel at noon, at dusk and at night, a look left at the door and down at the pedestal, and the C172
## cockpit at the same place and time for comparison. Air start over VAPO 28, frozen after a short level run.

const NOON := {"aircraft": "c208", "airport": "VAPO", "runway": "28", "start": "air", "air_ft": 2500.0, "air_nm": 4.0,
	"air_kt": 120.0, "time_h": 12.3, "visibility_m": 30000.0}
const FLY := {"secs": 2.0, "pitch": 0.0, "throttle": 0.6}


static func _at(time_h: float, aircraft := "c208") -> Dictionary:
	var s := NOON.duplicate()
	s.time_h = time_h
	s.aircraft = aircraft
	return s


static func scenes() -> Dictionary:
	return {
		"c208_cockpit_noon": {"weather": "Fair", "view": "cockpit", "prop_deg": 90.0, "setup": _at(12.3), "fly": FLY},
		"c208_cockpit_panel": {"weather": "Fair", "view": "cockpit", "prop_deg": 90.0, "setup": _at(12.3), "fly": FLY,
			"look": [0.0, -18.0]},
		"c208_cockpit_pedestal": {"weather": "Fair", "view": "cockpit", "prop_deg": 90.0, "setup": _at(12.3), "fly": FLY,
			"look": [-25.0, -45.0]},
		"c208_cockpit_ref": {"weather": "Fair", "view": "cockpit", "prop_deg": 90.0, "setup": _at(12.3), "fly": FLY,
			"look": [-15.0, -4.0]},
		"c208_cockpit_overhead": {"weather": "Fair", "view": "cockpit", "prop_deg": 90.0, "setup": _at(12.3), "fly": FLY,
			"look": [-12.0, 32.0]},
		"c208_cockpit_left": {"weather": "Fair", "view": "cockpit", "prop_deg": 90.0, "setup": _at(12.3), "fly": FLY,
			"look": [70.0, -15.0]},
		"c208_cockpit_morning": {"weather": "Scattered", "view": "cockpit", "prop_deg": 90.0, "setup": _at(8.2), "fly": FLY},
		"c208_cockpit_dusk": {"weather": "Fair", "view": "cockpit", "prop_deg": 90.0, "setup": _at(18.6), "fly": FLY},
		"c208_cockpit_night": {"weather": "Clear", "view": "cockpit", "prop_deg": 90.0, "setup": _at(23.0), "fly": FLY,
			"props": {"controls/lights/panel": 0.8}},
		"c172_cockpit_noon": {"weather": "Fair", "view": "cockpit", "prop_deg": 90.0, "setup": _at(12.3, "c172"), "fly": FLY},
	}
