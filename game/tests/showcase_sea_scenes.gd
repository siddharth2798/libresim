extends RefCounted
## Sea-state checks for tests/debug_showcase.gd (merged into the scene list there): the same views over the Arabian
## Sea off Juhu (VABB), the Kochi backwaters (VOCI) and a dusk glint path, at 0, 8 (the default), 15, 25 and 40 kt of wind,
## plus a gusty and a rainy case. Names: sea_<view>_<kt>, sea_<view>_gust, sea_<view>_rain.
## The sea follows the wind (world/sea_state.gd): 8 kt is the old look, calmer below, rougher above. Clear sky and a frozen
## clock (time_rate 0), so two runs differ only by the shader under test.

const WINDS := [0, 8, 15, 25, 40]
const VIEWS := {
	# 500 ft off Juhu, looking along the coast and out to sea
	"vabb_high": {"weather": "Clear", "view": "chase",
		"setup": {"airport": "VABB", "runway": "09", "start": "air", "air_ft": 500.0, "air_nm": 1.7, "time_h": 16.0, "visibility_m": 30000.0},
		"fly": {"secs": 2.0, "pitch": 0.0, "throttle": 0.6},
		"cam": [-26.0, -10.0, 8.0], "aim": [60.0, 0.0, -10.0], "fov": 66.0},
	# 120 ft: the waves, ripples and foam lines close up
	"vabb_low": {"weather": "Clear", "view": "chase",
		"setup": {"airport": "VABB", "runway": "09", "start": "air", "air_ft": 120.0, "air_nm": 1.45, "time_h": 16.0, "visibility_m": 30000.0},
		"fly": {"secs": 2.0, "pitch": 0.0, "throttle": 0.5},
		"cam": [-16.0, -4.0, 2.5], "aim": [120.0, 0.0, -4.0], "fov": 66.0},
	# 3000 ft: the open sea out to the horizon (glint spread, far foam)
	"vabb_far": {"weather": "Clear", "view": "chase",
		"setup": {"airport": "VABB", "runway": "09", "start": "air", "air_ft": 3000.0, "air_nm": 9.0, "time_h": 16.0, "visibility_m": 30000.0},
		"fly": {"secs": 2.0, "pitch": 0.0, "throttle": 0.6},
		"cam": [-30.0, -12.0, 10.0], "aim": [-400.0, -900.0, -250.0], "fov": 70.0},
	# the sun low over the sea astern: the glint path
	"vabb_dusk": {"weather": "Clear", "view": "chase",
		"setup": {"airport": "VABB", "runway": "09", "start": "air", "air_ft": 900.0, "air_nm": 4.0, "time_h": 18.2, "visibility_m": 30000.0},
		"fly": {"secs": 2.0, "pitch": 0.0, "throttle": 0.6},
		"cam": [30.0, 0.0, 6.0], "aim": [-500.0, 0.0, -25.0], "fov": 70.0},
	# Kochi: sheltered backwaters and the open sea beyond must keep their own calm
	"voci": {"weather": "Clear", "view": "chase",
		"setup": {"airport": "VOCI", "runway": "09", "start": "air", "air_ft": 700.0, "air_nm": 3.0, "time_h": 16.0, "visibility_m": 30000.0},
		"fly": {"secs": 2.0, "pitch": 0.0, "throttle": 0.6},
		"cam": [-26.0, -10.0, 8.0], "aim": [80.0, 0.0, -10.0], "fov": 66.0},
}


## The same sea from the A320 (checks the sea state does not depend on the aircraft): cockpit looking down at the water
## and an outside chase view, 500 ft offshore at 160 kt.
const A320 := {
	"a320_cock": {"weather": "Clear", "view": "cockpit", "look": [0.0, -14.0], "fov": 70.0,
		"setup": {"aircraft": "a320", "airport": "VABB", "runway": "09", "start": "air", "air_ft": 700.0, "air_nm": 3.0, "air_kt": 160.0, "time_h": 16.0, "visibility_m": 30000.0},
		"props": {"controls/gear": 1.0, "controls/flaps": 4}},
	"a320_out": {"weather": "Clear", "view": "chase",
		"setup": {"aircraft": "a320", "airport": "VABB", "runway": "09", "start": "air", "air_ft": 700.0, "air_nm": 3.0, "air_kt": 160.0, "time_h": 16.0, "visibility_m": 30000.0},
		"props": {"controls/gear": 1.0, "controls/flaps": 4},
		"cam": [-45.0, -22.0, 9.0], "aim": [0.0, 0.0, 0.0], "fov": 50.0},
}


static func scenes() -> Dictionary:
	var out := {}
	for v in A320:
		for kt in [0, 8, 40]:
			out["sea_%s_%d" % [v, kt]] = _with(A320[v], {"wind_kt": float(kt)}, "Clear")
		out["sea_%s_gust" % v] = _with(A320[v], {"wind_kt": 8.0, "gust_kt": 30.0}, "Clear")
	for v in VIEWS:
		for kt in WINDS:
			out["sea_%s_%d" % [v, kt]] = _with(VIEWS[v], {"wind_kt": float(kt)}, "Clear")
		out["sea_%s_gust" % v] = _with(VIEWS[v], {"wind_kt": 8.0, "gust_kt": 30.0}, "Clear")
		out["sea_%s_rain" % v] = _with(VIEWS[v], {"wind_kt": 15.0, "precip": 0.7}, "Overcast")
	return out


static func _with(view: Dictionary, wx: Dictionary, weather: String) -> Dictionary:
	var d: Dictionary = view.duplicate(true)
	d.weather = weather
	d.options = {"depth_of_field": false}  # the whole view sharp
	d.erase("fly")  # placed and frozen at once: the camera is then the same in every run (a timed flight moves it by metres)
	d.att = [0.0, 0.0]
	d.setup.time_rate = 0.0
	d.setup.merge(wx, true)
	return d
