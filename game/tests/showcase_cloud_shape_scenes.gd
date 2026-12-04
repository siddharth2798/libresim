extends RefCounted
## Cloud shape scenes for tests/debug_showcase.gd (docs/CLOUD-PLAN.md C0, merged into the scene list there): the same
## cumulus field and decks seen from the side, from below the base, from above at FL100 and FL350, a broken layer at
## dusk, an overcast deck from below and a storm field across 20 km. Free camera, fixed time and weather, so every run
## (tools/bench.sh, before / after a shape change) frames the same sky. Names: cshape_<view>.
## The aircraft starts on the VABB 27 approach (heading west, over the sea and the city); "cam" / "aim" are metres in
## its heading frame [forward, right, up] (tests/showcase_camera.gd), so the views look ahead, away from the aircraft.

const C172 := {"airport": "VABB", "runway": "27", "start": "air", "air_nm": 8.0, "air_kt": 100.0, "time_h": 11.0}
const A320 := {"airport": "VABB", "runway": "27", "start": "air", "air_nm": 30.0, "air_kt": 250.0, "time_h": 11.0, "aircraft": "a320"}

const SCENES := {
	# beside fair-weather cumulus: camera in a gap at the slab's lower third (base 4500 ft = 1372 m, top ~2272 m)
	"cshape_side": {"weather": "Fair", "base": C172, "setup": {"air_ft": 4500.0},
		"cam": [-40.0, 0.0, 250.0], "aim": [6000.0, 0.0, 250.0], "fov": 70.0},
	# control: the side view without cloud; its GPU time subtracted from cshape_side's is the cloud pass's cost
	"cshape_side_clear": {"weather": "Clear", "base": C172, "setup": {"air_ft": 4500.0},
		"cam": [-40.0, 0.0, 250.0], "aim": [6000.0, 0.0, 250.0], "fov": 70.0},
	# under the base: flat bases overhead, looking 25 degrees up
	"cshape_below": {"weather": "Scattered", "base": C172, "setup": {"air_ft": 2000.0},
		"cam": [-40.0, 0.0, 0.0], "aim": [2000.0, 0.0, 930.0], "fov": 70.0},
	# above the tops at FL100 and FL350: the field from altitude, looking down along the heading
	"cshape_fl100": {"weather": "Scattered", "base": A320, "setup": {"air_ft": 10000.0},
		"cam": [-80.0, 0.0, 10.0], "aim": [8000.0, 0.0, -2000.0], "fov": 70.0},
	"cshape_fl350": {"weather": "Scattered", "base": A320, "setup": {"air_ft": 35000.0},
		"cam": [-80.0, 0.0, 10.0], "aim": [30000.0, 0.0, -4500.0], "fov": 70.0},
	# a broken layer at dusk, into the low sun (west), from under the base (2500 ft)
	"cshape_dusk": {"weather": "Broken", "base": C172, "setup": {"air_ft": 2000.0, "time_h": 18.3, "precip": 0.0},
		"cam": [-40.0, 0.0, 0.0], "aim": [5000.0, 0.0, 500.0], "fov": 70.0},
	# an overcast deck (base 1800 ft) from below; dry, so no drops on the lens hide it (also at dusk above)
	"cshape_overcast": {"weather": "Overcast", "base": C172, "setup": {"air_ft": 1100.0, "precip": 0.0},
		"cam": [-40.0, 0.0, 0.0], "aim": [4000.0, 0.0, 600.0], "fov": 70.0},
	# a storm field: storms 0.8 puts a cell in every 10 km square, so a cell, its rain curtain and the darkened deck
	# stand within the 20 km looked across (towers are physics only until C3)
	"cshape_storm": {"weather": "Broken", "base": C172, "setup": {"air_ft": 1800.0, "storms": 0.8, "precip": 0.5, "convection": 0.6},
		"cam": [-40.0, 0.0, 0.0], "aim": [20000.0, 0.0, 300.0], "fov": 70.0},
}


## Scenes with "base" folded into "setup" (the scene's own setup keys win).
static func scenes() -> Dictionary:
	var out := {}
	for k in SCENES:
		var d: Dictionary = SCENES[k].duplicate(true)
		var s: Dictionary = d.get("base", {}).duplicate()
		s.merge(d.get("setup", {}), true)
		d.erase("base")
		d.setup = s
		out[k] = d
	return out
