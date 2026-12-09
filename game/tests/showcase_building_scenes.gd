extends RefCounted
## Building look checks (docs/BUILDINGS-PLAN.md B0 baseline, before / after each step): four fixed spots, dense
## Mumbai (VABB 32 final over Kurla and Dharavi), Pune outskirts (VAPO 28 final), Kochi (VOCC, Willingdon Island) and a Konkan
## village (VARG Ratnagiri). Midday sun, clear air, depth of field off; a high oblique view of the skyline and a low
## street-level view per spot. Run with --quality=low / high and the Compatibility renderer for the preset matrix.


static func scenes() -> Dictionary:
	var sharp := {"depth_of_field": false}
	var fly := {"secs": 2.0, "pitch": 0.0, "throttle": 0.6}
	var views := [{"cam": [-40.0, -10.0, 160.0], "aim": [900.0, 0.0, 0.0], "fov": 62.0},
		{"cam": [-20.0, -4.0, 25.0], "aim": [300.0, 0.0, 10.0], "fov": 62.0}]
	var base := {"weather": "Clear", "view": "chase", "options": sharp, "agl": true, "fly": fly, "variants": views}
	return {
		"bld_mumbai_dense": base.merged({"setup": {"airport": "VABB", "runway": "32", "start": "air", "air_ft": 700.0,
			"air_nm": 2.2, "time_h": 11.5, "visibility_m": 30000.0}}, true),
		"bld_pune_outskirts": base.merged({"setup": {"airport": "VAPO", "runway": "28", "start": "air", "air_ft": 900.0,
			"air_nm": 3.0, "time_h": 11.5, "visibility_m": 30000.0}}, true),
		"bld_kochi": base.merged({"setup": {"airport": "VOCC", "start": "air", "air_ft": 800.0, "air_nm": 2.5,
			"time_h": 11.5, "visibility_m": 30000.0}}, true),
		"bld_konkan_village": base.merged({"setup": {"airport": "VARG", "start": "air", "air_ft": 700.0, "air_nm": 3.0,
			"time_h": 11.5, "visibility_m": 30000.0},
			"variants": [{"cam": [-20.0, -10.0, 140.0], "aim": [300.0, -900.0, 0.0], "fov": 62.0},
				{"cam": [-20.0, 10.0, 140.0], "aim": [300.0, 900.0, 0.0], "fov": 62.0}]}, true),
		# B5 researched landmarks (tools/ref/landmarks_reference.json): world ENU camera spots ("enu"), metres above ground
		"bld_lm_mumbai": base.merged({"setup": {"airport": "VABB", "runway": "09", "start": "air", "air_ft": 700.0,
			"air_nm": 3.0, "time_h": 11.0, "visibility_m": 30000.0}, "enu": true, "wait": 8.0,
			"variants": [{"cam": [-58900.0, 18450.0, 140.0], "aim": [-59850.0, 19900.0, 25.0], "fov": 55.0},  # Gateway, Taj, Rajabai
				{"cam": [-63600.0, 24300.0, 110.0], "aim": [-61300.0, 26900.0, 90.0], "fov": 55.0},  # Haji Ali, Antilia, Lower Parel
				{"cam": [-59050.0, 20750.0, 70.0], "aim": [-59460.0, 21110.0, 25.0], "fov": 55.0},  # CSMT, Wankhede behind
				{"cam": [-61850.0, 52500.0, 90.0], "aim": [-62450.0, 53020.0, 45.0], "fov": 55.0}]}, true),  # Vipassana Pagoda
		"bld_lm_goa": base.merged({"setup": {"airport": "VOGO", "start": "air", "air_ft": 800.0, "air_nm": 3.0,
			"time_h": 11.0, "visibility_m": 30000.0}, "enu": true, "wait": 8.0,
			"variants": [{"cam": [55450.0, -359750.0, 70.0], "aim": [54920.0, -359350.0, 15.0], "fov": 55.0}]}, true),
		"bld_lm_pune": base.merged({"setup": {"airport": "VAPO", "runway": "28", "start": "air", "air_ft": 900.0,
			"air_nm": 3.0, "time_h": 11.0, "visibility_m": 30000.0}, "enu": true, "wait": 8.0,
			"variants": [{"cam": [32850.0, -8950.0, 90.0], "aim": [32322.0, -8417.0, 5.0], "fov": 55.0}]}, true),
		"bld_lm_kochi": base.merged({"setup": {"airport": "VOCC", "start": "air", "air_ft": 800.0, "air_nm": 2.5,
			"time_h": 11.0, "visibility_m": 30000.0}, "enu": true, "wait": 8.0,
			"variants": [{"cam": [318750.0, -967550.0, 100.0], "aim": [318207.0, -967049.0, 5.0], "fov": 55.0}]}, true),
	}
