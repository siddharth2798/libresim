class_name SkySite
extends RefCounted
## Where the sky is computed: the sun and moon (SkyTime, NightSky), the cockpit lights (LightLogic) and the cloud
## heating (CloudPhysics) follow the aircraft, not a fixed point. Time is IST all over India, so only latitude and
## longitude matter (at Kochi the sun is 9 degrees of latitude and 11 minutes of solar time away from Mumbai's).
## In flight the site is the aircraft's position (fdm/position_enu), refreshed only after it has moved MOVE_M (5 km is
## 0.045 degrees of sun travel, below SkyTime.SUN_STEP_H, so the sky never steps), published as environment/site_lat,
## site_lon (degrees) and site_enu (the ENU point they were taken at). No position (terrain viewer, free camera
## scenes, start screen) = the old defaults, Mumbai-Pune (SkyTime.LAT / LON).
## The start screen asks of_airport() for the chosen airport and passes the result to DayMath.

const MOVE_M := 5000.0
const KEY_LAT := "environment/site_lat"
const KEY_LON := "environment/site_lon"
const KEY_ENU := "environment/site_enu"

static var _airports := {}  # ICAO -> Vector2(lat, lon), parsed from airports.json once


## Latitude, longitude (degrees) the sky is computed for.
static func latlon() -> Vector2:
	return Vector2(Props.get_f(KEY_LAT, SkyTime.LAT), Props.get_f(KEY_LON, SkyTime.LON))


## The flight starts (or restarts) at `pos` (ENU, as fdm/position_enu): publishes that position, which the flight model only
## does after its first physics tick, and takes the site from it, so the first frame has the right sky.
static func start_at(pos: Vector3) -> void:
	Props.set_v("fdm/position_enu", pos)
	_take(Vector2(pos.x, pos.y))


## Every frame in flight: takes a new site when the aircraft is MOVE_M from the last one. True when it did.
static func follow() -> bool:
	var p: Variant = Props.get_v("fdm/position_enu")
	if not p is Vector3:
		return false
	var en := Vector2(p.x, p.y)
	var at: Variant = Props.get_v(KEY_ENU)
	if at is Vector2 and en.distance_squared_to(at) < MOVE_M * MOVE_M:
		return false
	_take(en)
	return true


static func _take(en: Vector2) -> void:
	var ll := Geo.to_latlon(en.x, en.y)
	Props.set_v(KEY_ENU, en)
	Props.set_v(KEY_LAT, ll.x)
	Props.set_v(KEY_LON, ll.y)


## Back to the default site (Mumbai-Pune): drops the published site (tests restore their Props through this).
static func clear() -> void:
	for k in [KEY_ENU, KEY_LAT, KEY_LON]:
		Props.erase(k)


## Vector2(lat, lon) of the airport a Session.setup chose (the default site when it names none).
static func of_setup(setup: Dictionary) -> Vector2:
	return of_airport(str(setup.get("airport", "")))


## Vector2(lat, lon) of an airport by ICAO (airports.json, read once); the default site for an unknown one.
static func of_airport(icao: String) -> Vector2:
	if _airports.is_empty():
		var list: Variant = Paths.load_json("airports.json")
		for a in (list if list is Array else []):
			var code := str(a.icao) if str(a.get("icao", "")) != "" else str(a.get("ident", ""))
			_airports[code] = Geo.to_latlon(float(a.x), float(a.y))
		if _airports.is_empty():
			_airports["-"] = Vector2(SkyTime.LAT, SkyTime.LON)
	return _airports.get(icao, Vector2(SkyTime.LAT, SkyTime.LON))
