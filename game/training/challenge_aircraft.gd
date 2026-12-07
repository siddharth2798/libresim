class_name ChallengeAircraft
extends RefCounted
## The aircraft's own reference numbers that a challenge scales to (names usable in challenges.json expressions and texts):
##   vso   stall speed, landing configuration (KIAS)      aircraft.json performance.vso_kias
##   vref  approach speed, landing configuration (KIAS)   performance.vref_kias
##   roll  book landing ground roll (m)                    performance.landing_roll_m
##   ld    book landing distance from 50 ft (m)            performance.landing_distance_m (sea level, ISA, calm, dry)
## The performance block belongs to the aircraft (game/aircraft/<id>/aircraft.json, docs/USAGE.md "Aircraft data"). An aircraft
## without one gives no value for the names it lacks, and a challenge that uses them reports it (ChallengeResolve).
## Fallback for the C172 ONLY, used when its aircraft.json has no performance block (the POH numbers the block carries:
## C172S POH section 5, 2,550 lb, sea level; Vso 40, approach 65 KIAS flaps 30, 575 ft roll, 1,335 ft over 50 ft).

const KEYS := {"vso": "vso_kias", "vref": "vref_kias", "roll": "landing_roll_m", "ld": "landing_distance_m"}
const C172_FALLBACK := {"vso": 40.0, "vref": 65.0, "roll": 175.0, "ld": 407.0}

static var _cache := {}


## {vso, vref, roll, ld} the aircraft has (a name it lacks is absent).
static func refs(aircraft_id: String) -> Dictionary:
	if not _cache.has(aircraft_id):
		var perf := {}
		if aircraft_id in AircraftDef.list_ids():
			perf = AircraftDef.load_def(aircraft_id).section("performance")
		_cache[aircraft_id] = from_block(perf, aircraft_id)
	return _cache[aircraft_id]


## The same from a performance block (tests, tools).
static func from_block(perf: Dictionary, aircraft_id: String) -> Dictionary:
	var out := {}
	for k in KEYS:
		var v = perf.get(KEYS[k], null)
		if v == null and aircraft_id == AircraftDef.DEFAULT_ID and C172_FALLBACK.has(k):
			v = C172_FALLBACK[k]
		if (v is float or v is int) and float(v) > 0.0:
			out[k] = float(v)
	return out


static func clear_cache() -> void:
	_cache.clear()
