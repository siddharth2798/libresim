extends RefCounted
## Loader films (ui/loader_film.gd), one per aircraft and place: a clear morning over the Western Ghats, and parked at a Kochi
## gate in the first sun (jet bridge docked for the A320, ramp vehicles out). The aircraft lives on (flies, or stands with its
## ramp crew at work) while the camera drifts from cam to cam_end (debug_showcase.gd _follow). cam / aim: [forward, right,
## up] m from the aircraft.
## The aircraft stays in the left third: the loading screen's briefing card (ui/loader_briefing.gd) covers the right third.
## Scene names are film_<aircraft>_<place> (README scenes such as a320_gate keep theirs); the clip folder drops the
## prefix. Shoot them: tools/shoot_loader_films.sh (writes game/ui/loader/<aircraft>_<place>/NNN.jpg), then look for blur and
## glitches: tools/check_loader_films.py.

const PLACES := ["ghats", "gate"]
const LEFT := 0.34 # of the frame's width: where the aircraft's middle sits
const FOV := 50.0
## Off the lakes near Aamby Valley on a clear morning, the sun's glint on the water behind the aircraft. Not earlier: before
## about 8 h the haze takes the detail out of the hills and the check calls the clip soft.
const LAKES := {"airport": "VAAV", "start": "air", "time_h": 9.0, "visibility_m": 70000.0,"cloud_cover": 0.12, "cloud_base_ft": 8000.0}
## The low sun behind the camera: it lights the aircraft and the terminal (in the evening both stand in their own shadow).
const MORNING := {"airport": "VOCI", "start": "stand", "stand": "B5", "cold": true, "time_h": 7.6, "visibility_m": 25000.0}
const SHARP := {"motion_blur": false, "depth_of_field": false}


static func scenes() -> Dictionary:
	return {
		"film_c172_ghats": _flying({"air_ft": 2200.0, "air_nm": 5.0}, [18.0, -14.0, 3.0], [14.5, -16.5, 2.2], -2.0),
		"film_c208_ghats": _flying({"aircraft": "c208", "air_ft": 2200.0, "air_nm": 5.0}, [25.0, -19.5, 4.2], [20.0, -23.0, 3.0], -2.8),
		"film_a320_ghats": _flying({"aircraft": "a320", "air_ft": 3200.0, "air_nm": 5.5, "air_kt": 220.0}, [36.0, -29.0, 6.3], [30.0, -33.5, 4.6], -4.0),
		"film_c172_gate": _parked({}, [8.0, 9.5, 2.1], [10.0, 7.2, 1.8], 1.7),
		"film_c208_gate": _parked({"aircraft": "c208"}, [13.0, 15.0, 3.2], [16.0, 11.5, 2.7], 2.4),
		"film_a320_gate": _parked({"aircraft": "a320"}, [34.0, 34.0, 8.0], [40.0, 26.0, 6.5], 5.0),
	}


static func _flying(setup: Dictionary, cam: Array, cam_end: Array, aim_up: float) -> Dictionary:
	return {"weather": "Clear", "view": "chase", "setup": setup.merged(LAKES), "options": SHARP, "cam": cam, "aim": aim_left(cam, aim_up),
		"cam_end": cam_end, "aim_end": aim_left(cam_end, aim_up), "fov": FOV}


static func _parked(setup: Dictionary, cam: Array, cam_end: Array, aim_up: float) -> Dictionary:
	return {"weather": "Clear", "view": "chase", "agl": true, "setup": setup.merged(MORNING), "options": SHARP, "cam": cam, "aim": aim_left(cam, aim_up),
		"props": {"controls/parking_brake": true},  # a latching hardware switch (off) would release it: no ramp crew
		"cam_end": cam_end, "aim_end": aim_left(cam_end, aim_up), "fov": FOV}


## Where to aim from `cam` so that the aircraft (at 0, 0) stands LEFT across a 16:9 frame: to the camera's right of it.
static func aim_left(cam: Array, up: float) -> Array:
	var to := -Vector2(cam[0], cam[1])  # [forward, right]
	var half := to.length() * tan(deg_to_rad(FOV) * 0.5) * 16.0 / 9.0
	var right := Vector2(-to.y, to.x).normalized()
	var at := right * half * (1.0 - 2.0 * LEFT)
	return [at.x, at.y, up]
