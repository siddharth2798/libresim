class_name RunwayInfo
extends RefCounted
## The eAIP facts of a runways.json record (tools/09_runways.py, tools/ref/aerodromes_aip.json), with the defaults that
## keep older data files and runways the AIP does not list working: per end i (0 = ends[0]) the landing threshold "thr"
## and the runway extremity "rex" (metres in from the paved end; pavement before rex is stopway or blast pad, between
## rex and thr a displaced threshold), the declared "lda" / "tora", whether the end is open for landing / take-off, and
## the AD 2.14 "lights" facts ({} = rules of thumb, AirportLights). Pure: no nodes, no files.


## Metres from the paved end of end i to its landing threshold (0 = at the paved end).
static func thr(rw: Dictionary, i: int) -> float:
	return float(rw.ends[i].get("thr", 0.0))


## Metres from the paved end of end i to the runway extremity there.
static func rex(rw: Dictionary, i: int) -> float:
	return float(rw.ends[i].get("rex", 0.0))


## ENU position (Vector2) of the landing threshold of end i.
static func threshold(rw: Dictionary, i: int) -> Vector2:
	var a := Vector2(rw.ends[i].x, rw.ends[i].y)
	var b := Vector2(rw.ends[1 - i].x, rw.ends[1 - i].y)
	return a + (b - a).normalized() * thr(rw, i)


## Landing distance over end i (m): the declared LDA, else threshold to the far runway extremity.
static func landing_length(rw: Dictionary, i: int) -> float:
	if rw.ends[i].has("lda"):
		return float(rw.ends[i].lda)
	return float(rw.length) - thr(rw, i) - rex(rw, 1 - i)


static func can_land(rw: Dictionary, i: int) -> bool:
	return bool(rw.ends[i].get("landing", true))


static func can_take_off(rw: Dictionary, i: int) -> bool:
	return bool(rw.ends[i].get("takeoff", true))


## AD 2.14 lighting facts of end i ({} when the data gives none): approach ("cat2", "cat1", "sals", "none") and
## approach_m, papi ("none", "left", "right", "both"), papi_deg, papi_m (from the threshold), edge_m (lit length from the
## threshold), centreline and centre_m (spacing), tdz, wing (wing bars), threshold (bars), end (red end bar ahead),
## stopway (red stopway lights beyond this end). Keys the AIP does not give fall back to the rules of thumb.
static func lights(rw: Dictionary, i: int) -> Dictionary:
	return rw.ends[i].get("lights", {})


## True when AD 2.14 says NIL for every light of both ends (VAJJ, VOSH): the runway is not lit at all.
static func dark(rw: Dictionary) -> bool:
	for i in 2:
		var l := lights(rw, i)
		if l.is_empty() or float(l.get("edge_m", -1.0)) != 0.0 or bool(l.get("threshold", true)) \
				or str(l.get("approach", "")) != "none" or str(l.get("papi", "")) != "none":
			return false
	return true
