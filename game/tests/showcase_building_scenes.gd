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
	# landmark spots: the camera stands far from the flying aircraft, so motion blur would smear the whole frame
	var still := base.merged({"options": {"depth_of_field": false, "motion_blur": false}}, true)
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
		"bld_lm_mumbai": still.merged({"setup": {"airport": "VABB", "runway": "09", "start": "air", "air_ft": 700.0,
			"air_nm": 3.0, "time_h": 11.0, "visibility_m": 30000.0}, "enu": true, "wait": 8.0,
			"variants": [{"cam": [-59250.0, 18650.0, 90.0], "aim": [-59650.0, 19150.0, 30.0], "fov": 55.0},  # Gateway, Taj
				{"cam": [-63600.0, 24300.0, 110.0], "aim": [-61300.0, 26900.0, 90.0], "fov": 55.0},  # Haji Ali, Antilia, Lower Parel
				{"cam": [-61000.0, 20300.0, 120.0], "aim": [-60300.0, 20500.0, 20.0], "fov": 55.0},  # Wankhede, Rajabai
				{"cam": [-61850.0, 52500.0, 90.0], "aim": [-62450.0, 53020.0, 45.0], "fov": 55.0}]}, true),  # Vipassana Pagoda
		"bld_lm_goa": still.merged({"setup": {"airport": "VOGO", "start": "air", "air_ft": 800.0, "air_nm": 3.0,
			"time_h": 11.0, "visibility_m": 30000.0}, "enu": true, "wait": 8.0,
			"variants": [{"cam": [55200.0, -359620.0, 55.0], "aim": [54930.0, -359360.0, 12.0], "fov": 55.0}]}, true),
		"bld_lm_pune": still.merged({"setup": {"airport": "VAPO", "runway": "28", "start": "air", "air_ft": 900.0,
			"air_nm": 3.0, "time_h": 11.0, "visibility_m": 30000.0}, "enu": true, "wait": 8.0,
			"variants": [{"cam": [32650.0, -8700.0, 80.0], "aim": [32322.0, -8417.0, 0.0], "fov": 55.0}]}, true),
		"bld_lm_kochi": still.merged({"setup": {"airport": "VOCC", "start": "air", "air_ft": 800.0, "air_nm": 2.5,
			"time_h": 11.0, "visibility_m": 30000.0}, "enu": true, "wait": 8.0,
			"variants": [{"cam": [318750.0, -967550.0, 100.0], "aim": [318207.0, -967049.0, 5.0], "fov": 55.0},  # stadium
				{"cam": [312150.0, -970950.0, 70.0], "aim": [311740.0, -970630.0, 15.0], "fov": 55.0},  # Santa Cruz, St. Francis
				{"cam": [313450.0, -971650.0, 60.0], "aim": [313660.0, -971420.0, 5.0], "fov": 55.0},  # Mattancherry, synagogue
				{"cam": [315650.0, -968900.0, 50.0], "aim": [315440.0, -968653.0, 10.0], "fov": 55.0},  # St. Mary's
				{"cam": [318850.0, -964550.0, 60.0], "aim": [318580.0, -964308.0, 15.0], "fov": 55.0}]}, true),  # St. George's
	}
