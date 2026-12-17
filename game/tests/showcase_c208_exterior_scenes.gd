extends RefCounted
## Exterior look checks for tests/debug_showcase.gd (merged into the scene list there): the C208 (and the C172 for
## comparison, ext_c172_*) on runway 27 at VABB (heading west) at noon, in the golden hour lit from the front and
## against the sun, at night with every light on, in monsoon rain, and airborne at noon (self-shadowing from above).
## Names: ext_<aircraft>_<look>. Positions: cam / aim [forward, right, up] m from the aircraft ("agl": above the ground).
## Run per preset and renderer (--quality=low --rendering-method mobile, --quality=high, --rendering-method
## gl_compatibility) to check paint, glass, shadows and lights in each graphics form.

const GROUND := {"airport": "VABB", "runway": "27", "start": "runway", "visibility_m": 30000.0}
const AIR := {"airport": "VABB", "runway": "27", "start": "air", "air_ft": 2500.0, "air_nm": 8.0, "visibility_m": 30000.0}
const ALL_ON := {"nav": true, "beacon": true, "strobe": true, "landing": true, "taxi": true}
## look -> [weather, time_h, cam, aim, fov, extra]
const LOOKS := {
	"noon": ["Fair", 12.3, [13.0, -10.0, 3.0], [0.0, 0.0, 1.5], 50.0, {}],
	"noon_side": ["Fair", 12.3, [-2.0, -17.0, 2.2], [-1.0, 0.0, 1.7], 55.0, {}],
	"noon_top": ["Fair", 12.3, [-14.0, -9.0, 9.0], [0.0, 0.0, 1.5], 55.0, {}],
	"golden": ["Fair", 18.2, [15.0, -7.0, 2.4], [0.0, 0.0, 1.6], 50.0, {}],
	"golden_back": ["Fair", 18.2, [-15.0, 7.0, 3.0], [0.0, 0.0, 1.8], 50.0, {}],
	"dusk": ["Clear", 18.75, [13.0, -10.0, 3.0], [0.0, 0.0, 1.5], 50.0, {"lights": ALL_ON}],
	"night": ["Clear", 21.0, [13.0, -10.0, 3.0], [0.0, 0.0, 1.5], 50.0, {"lights": ALL_ON, "props": {"debug/lights_steady": true}}],
	"night_rear": ["Clear", 21.0, [-16.0, 8.0, 3.5], [0.0, 0.0, 1.8], 50.0, {"lights": ALL_ON, "props": {"debug/lights_steady": true}}],
	"rain": ["Monsoon", 15.0, [13.0, -10.0, 3.0], [0.0, 0.0, 1.5], 50.0, {}],
	"overcast": ["Overcast", 11.0, [13.0, -10.0, 3.0], [0.0, 0.0, 1.5], 50.0, {}],
	"air": ["Fair", 12.3, [9.0, -13.0, -2.5], [0.0, 0.0, 0.0], 50.0, {"air": true}],
	# propeller turning (no fixed blade angle) at night: idle, take-off power on the brakes, lights off, from the cockpit
	"prop_idle": ["Clear", 21.0, [7.0, -5.0, 1.8], [0.0, 0.0, 1.5], 50.0, {"lights": ALL_ON, "spin": true,
		"props": {"debug/lights_steady": true}}],
	"prop_power": ["Clear", 21.0, [7.0, -5.0, 1.8], [0.0, 0.0, 1.5], 50.0, {"lights": ALL_ON, "spin": true, "power": 0.7,
		"props": {"debug/lights_steady": true}}],
	"prop_day": ["Fair", 12.3, [7.0, -5.0, 1.8], [0.0, 0.0, 1.5], 50.0, {"spin": true, "power": 0.7}],
	"prop_dark":["Clear", 21.0, [7.0, -5.0, 1.8], [0.0, 0.0, 1.5], 50.0, {"lights": {"nav": true}, "spin": true, "power": 0.7}],
	"prop_cockpit": ["Clear", 21.0, [0.0, 0.0, 0.0], [0.0, 0.0, 0.0], 60.0, {"lights": ALL_ON, "spin": true, "power": 0.7,
		"view": "cockpit", "props": {"debug/lights_steady": true}}],
}


static func scenes() -> Dictionary:
	var out := {}
	for ac in ["c208", "c172"]:
		var k := 0.72 if ac == "c172" else 1.0  # the C172 is smaller: the camera comes closer
		for look in LOOKS:
			var l: Array = LOOKS[look]
			var extra: Dictionary = l[5]
			var air := bool(extra.get("air", false))
			var s: Dictionary = (AIR if air else GROUND).duplicate()
			s.aircraft = ac
			s.time_h = l[1]
			if air:
				s.air_kt = 110.0
			var cam: Array = l[2]
			var d := {"weather": l[0], "view": "chase", "setup": s, "agl": not air, "fov": l[4], "prop_deg": 30.0,
				"options": {"depth_of_field": false, "motion_blur": false},  # the free camera's focus blurs the aircraft
				"cam": [cam[0] * k, cam[1] * k, cam[2] if not air else cam[2] * k], "aim": l[3]}
			if air:
				d.fly = {"secs": 2.0, "pitch": 0.0, "throttle": 0.6}
			if extra.get("spin", false):
				d.erase("prop_deg")
			if extra.has("power"):  # spool up on the parking brake before the shot
				d.fly = {"secs": 6.0, "pitch": 0.0, "throttle": float(extra.power)}
			if extra.has("view"):
				d.view = extra.view
				d.erase("cam")
				d.erase("aim")
				d.erase("agl")
			for key in ["lights", "props"]:
				if extra.has(key):
					d[key] = extra[key].duplicate()
			if extra.has("power"):
				d.props = d.get("props", {})
				d.props["controls/brake_left"] = 1.0
				d.props["controls/brake_right"] = 1.0
			out["ext_%s_%s" % [ac, look]] = d
	return out
