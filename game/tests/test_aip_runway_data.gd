extends RefCounted
## The generated runway, ILS and airport data against the eAIP (tools/ref/aerodromes_aip.json, tools/09_runways.py,
## 14_ils.py, 05_airports_navaids.py; docs/knowledge/airports/FINDINGS.md R1-R5, R7, R9). Needs data/processed.

var _rw := []
var _ils := []
var _apt := {}


func _init() -> void:
	_rw = Paths.load_json("runways.json").runways
	_ils = Paths.load_json("ils.json")
	for a in Paths.load_json("airports.json"):
		_apt[str(a.icao) if str(a.icao) != "" else str(a.ident)] = a


## [runway record, end index] of ident at icao, or [] when there is none.
func _end(icao: String, ident: String) -> Array:
	for r in _rw:
		if r.airport == icao:
			for i in 2:
				if str(r.ends[i].ident) == ident:
					return [r, i]
	return []


## Landing thresholds and extremities in metres from the paved ends, as the eAIP AD 2.13 / 2.24 coordinates put them
## (FINDINGS R1, R3, R4): [icao, ident, thr, rex, tolerance].
const OFFSETS := [["VABB", "27", 483.0, 0.0, 15.0], ["VABB", "14", 398.0, 0.0, 15.0], ["VABB", "32", 200.0, 0.0, 15.0],
	["VAJJ", "26", 484.0, 0.0, 15.0], ["VANM", "26", 599.0, 0.0, 15.0], ["VAPO", "28", 169.0, 169.0, 15.0],
	["VAPO", "10", 164.0, 164.0, 15.0], ["VOGO", "08", 260.0, 110.0, 15.0], ["VILH", "25", 400.0, 0.0, 15.0]]


func test_thresholds_and_extremities_match_the_eaip() -> String:
	for o in OFFSETS:
		var f := _end(o[0], o[1])
		if f.is_empty():
			return "no runway %s at %s" % [o[1], o[0]]
		var thr := RunwayInfo.thr(f[0], f[1])
		var rex := RunwayInfo.rex(f[0], f[1])
		if absf(thr - o[2]) > o[4] or absf(rex - o[3]) > o[4]:
			return "%s %s: threshold %.0f m and extremity %.0f m in, the eAIP puts them at %.0f and %.0f" % [o[0], o[1], thr, rex, o[2], o[3]]
	for want in [["VAPO", 2873.0], ["VOGO", 3658.0]]:  # VAPO: stopways not added; VOGO: moved out to END 26
		var f := _end(want[0], "28" if want[0] == "VAPO" else "08")
		if absf(float(f[0].length) - want[1]) > 20.0:
			return "%s paved length %.0f m, want about %.0f" % [want[0], f[0].length, want[1]]
	return ""


func test_leh_is_one_runway_landing_07_departing_25() -> String:
	var n := _rw.filter(func(r): return r.airport == "VILH").size()
	if n != 1:
		return "Leh has %d runways; the eAIP publishes one (07/25)" % n
	var f := _end("VILH", "07")
	var g := _end("VILH", "25")
	if f.is_empty() or g.is_empty():
		return "Leh's runway must be 07/25 (not 07R/25L)"
	if RunwayInfo.can_take_off(f[0], f[1]) or not RunwayInfo.can_land(f[0], f[1]) or RunwayInfo.can_land(g[0], g[1]):
		return "Leh: 07 is for landing only, 25 for take-off only"
	if str(RunwayInfo.lights(f[0], f[1]).get("papi", "")) != "right":
		return "Leh 07 has a right-hand PAPI (AD 2.14)"
	return ""


func test_widths_match_the_eaip() -> String:
	for want in [["VAJJ", "08", 30.0], ["VAJJ", "16", 20.0], ["VABB", "09", 60.0], ["VABB", "14", 45.0]]:
		var f := _end(want[0], want[1])
		if f.is_empty() or absf(float(f[0].width) - want[2]) > 1.0:
			return "%s %s is %s m wide, the eAIP says %.0f" % [want[0], want[1], "?" if f.is_empty() else str(f[0].width), want[2]]
	return ""


## Every real ILS: its threshold is the landing threshold and the 3-degree path crosses it 13 to 20 m up (the reference
## datum height; FINDINGS R2 found 8 to 11 m at the displaced thresholds of VABB and VAPO).
func test_ils_reference_height_at_the_landing_threshold() -> String:
	for s in _ils:
		if s.simulated:
			continue
		var g := Vector3(s.gs.x, s.gs.y, s.gs.h)
		var t := Vector3(s.threshold.x, s.threshold.y, s.threshold.h)
		var rdh := g.z + tan(deg_to_rad(float(s.gs_deg))) * Vector2(g.x - t.x, g.y - t.y).length() - t.z
		if rdh < 13.0 or rdh > 20.0:
			return "%s %s: the glide path crosses the threshold %.1f m up" % [s.airport, s.runway, rdh]
		var f := _end(s.airport, s.runway)
		if not f.is_empty() and RunwayInfo.threshold(f[0], f[1]).distance_to(Vector2(t.x, t.y)) > 2.0:
			return "%s %s: the ILS threshold is not the runway's landing threshold" % [s.airport, s.runway]
	return ""


func test_aerodrome_elevations_are_the_eaip_ones() -> String:
	for want in [["VANM", 10.1], ["VILH", 3303.7], ["VOGO", 57.3], ["VOSH", 630.6], ["VABB", 12.2]]:
		var a: Dictionary = _apt.get(want[0], {})
		if a.is_empty() or absf(float(a.elev_m) - want[1]) > 0.5:
			return "%s elevation %s m, the eAIP (AD 2.2) says %.1f" % [want[0], a.get("elev_m", "?"), want[1]]
	return ""


## AD 2.14 / 2.15 lighting facts reach runways.json, and every airport has a windsock (FINDINGS_visual.md V1-V9).
func test_lights_and_aerodrome_facts_match_the_eaip() -> String:
	for want in [["VABB", "27", "cat2", 900.0, 408.0], ["VABB", "14", "cat1", 740.0, 410.0], ["VABB", "09", "cat1", 540.0, 475.0],
			["VAPO", "10", "sals", 420.0, -1.0]]:
		var f := _end(want[0], want[1])
		var l := RunwayInfo.lights(f[0], f[1]) if not f.is_empty() else {}
		if str(l.get("approach", "")) != want[2] or float(l.get("approach_m", 0)) != want[3] \
				or (want[4] > 0.0 and float(l.get("papi_m", 0)) != want[4]):
			return "%s %s lights %s, the eAIP says %s %.0f m, PAPI %.0f m" % [want[0], want[1], l, want[2], want[3], want[4]]
	for icao in ["VAJJ", "VOSH"]:
		for r in _rw.filter(func(x): return x.airport == icao):
			if not RunwayInfo.dark(r):
				return "%s runway %s is lit; AD 2.14 says NIL" % [icao, r.ends[0].ident]
	var aero: Dictionary = Paths.load_json("runways.json").get("aerodromes", {})
	if aero.get("VAJJ", {}).get("beacon", 0) != null or float(aero.get("VABB", {}).get("beacon", {}).get("fpm", 0)) != 20.0:
		return "beacons: none at VAJJ, 20 flashes a minute at VABB (AD 2.15)"
	if not aero.get("VOCI", {}).get("ldi", {}).has("x"):
		return "VOCI's lit landing T has a position (AD 2.15)"
	var ops: Dictionary = Paths.load_json("airport_ops.json")
	for icao in ops:
		if ops[icao].get("windsocks", []).is_empty() and not _rw.filter(func(x): return x.airport == icao).is_empty():
			return "%s has a runway but no windsock" % icao
	return ""
