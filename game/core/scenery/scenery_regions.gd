class_name SceneryRegions
extends RefCounted
## The regions of the scenery (regions.json, shared with tools/package/scenery_pack.py) and which of them a place, a route or
## a flight setup needs. Pure: whether a region is installed is SceneryStore's to say.

const PATH := "res://core/scenery/regions.json"
const STEP_M := 5000.0  # a route is looked at every 5 km

static var _data := {}


static func data() -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	return _data


static func all() -> Array:
	return data().regions


static func ids() -> Array:
	return all().map(func(r): return str(r.id))


## An add-on region (Ladakh, Gujarat) is not offered on the first start: it comes when a flight that needs it is chosen.
static func addon(id: String) -> bool:
	return bool(region(id).get("addon", false))


## The regions the first start offers, north to south: all but the add-ons.
static func offered() -> Array:
	return ids().filter(func(id): return not addon(id))


static func starter() -> String:
	return str(all().filter(func(r): return r.get("starter", false))[0].id)


static func region(id: String) -> Dictionary:
	for r in all():
		if r.id == id:
			return r
	return {}


static func label(id: String) -> String:
	return str(region(id).get("label", id))


## "Goa", "Goa, Karnataka"
static func labels(list: Array) -> String:
	return ", ".join(list.map(func(id): return label(str(id))))


## The region a place (metres east and north of the origin) is in: the first with a box round it, else by the south_m lines.
## The packer (tools/package/scenery_pack.py region_at) cuts the tiles the same way.
static func at(e: float, n: float) -> String:
	for r in all():
		for b in r.get("boxes", []):
			if e >= float(b[0]) and n >= float(b[1]) and e < float(b[2]) and n < float(b[3]):
				return str(r.id)
	for r in all():  # from north to south
		if r.has("south_m") and n >= float(r.south_m):
			return str(r.id)
	return starter()


## The region of an airport (ICAO or the sim's own id), "" when it is not in the data.
static func of_airport(icao: String) -> String:
	var p := place(icao)
	return at(p.x, p.y) if p.is_finite() else ""


static func place(icao: String) -> Vector2:
	for r in SetupChecks.runways():
		if r.airport == icao:
			return Vector2(float(r.ends[0].x), float(r.ends[0].y))
	return Vector2.INF


## The regions a free flight with this setup starts in and flies over by its planned route, the start first.
static func of_setup(setup: Dictionary) -> Array:
	var from := place(str(setup.get("airport", "")))
	if not from.is_finite():
		return []
	var pts := [from]
	var r := RouteSetup.repair(setup.get("route", {}))
	for w in r.get("wps", []):
		pts.append(Vector2(float(w.x), float(w.y)))
	var to := place(str(r.get("dest", "")))
	if to.is_finite():
		pts.append(to)
	return along(pts)


## The regions a line of points flies over, in order, each once.
static func along(points: Array) -> Array:
	var out := []
	for i in points.size():
		var a: Vector2 = points[i]
		var b: Vector2 = points[mini(i + 1, points.size() - 1)]
		var steps := maxi(1, ceili(a.distance_to(b) / STEP_M))
		for s in steps + 1:
			var p := a.lerp(b, float(s) / steps)
			var r := at(p.x, p.y)
			if not r in out:
				out.append(r)
	return out
