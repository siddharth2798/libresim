class_name NavDatabase
extends RefCounted
## Radio navaids for the receivers: VOR/VOR-DME and NDB from navaids.json (OurAirports,
## real), ILS from ils.json (real AIP India records where an ILS exists, else SIMULATED ones; see tools/14_ils.py),
## and COM frequencies per airport (OurAirports airport-frequencies, real).
## Positions in world ENU metres. Station elevation used for line-of-sight.
## airways.json (AAI eAIP ENR 3, optional) adds published routes and their fixes; procedures.json (Procedures) the SID / STAR fixes.

## North references (core/mag_field.gd): x, y and ILS course_true are GRID (the world projection), not true.
## A VOR's var_deg is its own declared variation (navaids.json mag_var_deg) or the field's at the station; mag_off_deg is
## the station's grid -> magnetic offset (convergence - var_deg): magnetic radial = grid bearing from the station + mag_off_deg.
var vors: Array = []  # {ident, name, mhz, x, y, h, var_deg, mag_off_deg, dme}
var ndbs: Array = []  # {ident, name, khz, x, y, h}
var ils: Array = []   # {ident, airport, runway, mhz, course_true, loc{x,y,h}, gs{x,y,h}, gs_deg, threshold, simulated, category (0 = unknown)}
var coms: Dictionary = {}  # airport icao -> [{type, desc, mhz}]
var airports: Array = []
var airways: Dictionary = {}  # designator -> {fixes, direction}
var fixes: Dictionary = {}    # ident -> Vector2, when no airport or navaid has it
## Waypoints of the planned route (Session.setup.route), ident -> Vector2: user waypoints clicked on the map, and the
## stored position of any route ident the data no longer has. Static, so every NavDatabase of the flight (GPS, map, MCDU,
## ND) resolves them; core/route_setup.gd refills it at each flight start and after a saved flight is loaded.
static var route_fixes: Dictionary = {}


func _init() -> void:
	var n = Paths.load_json("navaids.json")
	for v in (n if n else []):
		var h: float = v.get("elev_m", 0.0)
		if str(v.type).begins_with("VOR"):
			var ll := Geo.to_latlon(float(v.x), float(v.y))
			var vd := float(v.mag_var_deg) if v.get("mag_var_deg") != null else MagField.variation_deg(ll.x, ll.y)
			vors.append({"ident": v.ident, "name": v.name, "mhz": float(v.khz) / 1000.0, "x": v.x, "y": v.y,
				"h": h + 5.0, "var_deg": vd, "mag_off_deg": MagField.convergence_deg(ll.x, ll.y) - vd,
				"dme": str(v.type).contains("DME")})
		elif str(v.type).begins_with("NDB"):
			ndbs.append({"ident": v.ident, "name": v.name, "khz": float(v.khz), "x": v.x, "y": v.y, "h": h + 10.0})
	var il = Paths.load_json("ils.json")
	for s in (il if il else []):
		ils.append({"ident": s.ident, "airport": s.airport, "runway": s.runway, "mhz": float(s.freq_mhz),
			"course_true": float(s.course_true), "loc": s.loc, "gs": s.gs, "gs_deg": float(s.gs_deg),
			"threshold": s.threshold, "simulated": bool(s.get("simulated", true)), "category": int(s.get("category", 0))})
	var ap = Paths.load_json("airports.json")
	airports = ap if ap else []
	for a in airports:
		coms[a.icao if a.icao != "" else a.ident] = a.get("freqs", [])
	_load_airways()
	var pf := Procedures.fixes()  # SID / STAR fixes (procedures.json, read once per run)
	for id in pf:
		if not fixes.has(id):
			fixes[id] = pf[id]


## Grid -> magnetic offset of a VOR (deg): magnetic radial = grid bearing from the station + this. A station built in code
## without mag_off_deg (test fixtures) uses its var_deg alone.
static func vor_off(s: Dictionary) -> float:
	return float(s.get("mag_off_deg", -float(s.get("var_deg", 0.0))))


## Magnetic course (deg, 0..360) of an ILS entry: its grid course_true with the field at the localizer.
static func ils_course_mag(s: Dictionary) -> float:
	var at := Vector2(float(s.loc.x), float(s.loc.y)) if s.get("loc") is Dictionary else Vector2.ZERO
	return MagField.mag_from_grid(float(s.course_true), at)


## Airport dict (ident, icao, x, y, elev_m, runways) or {}.
func airport(ident: String) -> Dictionary:
	for a in airports:
		if a.ident == ident or a.icao == ident:
			return a
	return {}


## Position (Vector2, ENU metres) of an airport (ICAO or ident), VOR, NDB, airway fix, route waypoint
## (route_fixes) or synthetic runway fix (ICAO + runway + D/F); null if unknown.
func position_of(ident: String) -> Variant:
	for a in airports:
		if a.ident == ident or a.icao == ident:
			return Vector2(a.x, a.y)
	for v in vors:
		if v.ident == ident:
			return Vector2(v.x, v.y)
	for n in ndbs:
		if n.ident == ident:
			return Vector2(n.x, n.y)
	if fixes.has(ident):
		return fixes[ident]
	if route_fixes.has(ident):
		return route_fixes[ident]
	if Procedures.points.has(ident):  # a STAR's vectors point (ProcedureRoute.vectors)
		return Procedures.points[ident]
	return RunwayWaypoints.position(ident, airports)


func _load_airways() -> void:
	if not FileAccess.file_exists(Paths.data("airways.json")):
		return
	var aw = Paths.load_json("airways.json")
	if typeof(aw) != TYPE_DICTIONARY:
		return
	airways = aw.get("airways", {})
	var pts: Dictionary = aw.get("fixes", {})
	for id in pts:
		fixes[id] = Vector2(float(pts[id].x), float(pts[id].y))


## Station on a NAV frequency (VOR or ILS localizer), nearest if several share it.
func nav_station(mhz: float, from: Vector2) -> Dictionary:
	var best := {}
	var bd := INF
	for v in vors:
		if absf(v.mhz - mhz) < 0.004:
			var d := from.distance_to(Vector2(v.x, v.y))
			if d < bd:
				bd = d
				best = {"kind": "VOR", "s": v}
	for s in ils:
		if absf(s.mhz - mhz) < 0.004:
			var d2 := from.distance_to(Vector2(s.loc.x, s.loc.y))
			if d2 < bd:
				bd = d2
				best = {"kind": "ILS", "s": s}
	return best


func ndb_station(khz: float, from: Vector2) -> Dictionary:
	var best := {}
	var bd := INF
	for n in ndbs:
		if absf(n.khz - khz) < 0.6:
			var d := from.distance_to(Vector2(n.x, n.y))
			if d < bd:
				bd = d
				best = n
	return best


## COM frequency -> {airport, type, desc} if any airport uses it.
func com_station(mhz: float) -> Dictionary:
	for icao in coms:
		for f in coms[icao]:
			if f.mhz != null and absf(float(f.mhz) - mhz) < 0.004:
				return {"airport": icao, "type": f.type, "desc": f.desc}
	return {}
