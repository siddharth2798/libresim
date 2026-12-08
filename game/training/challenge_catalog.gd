class_name ChallengeCatalog
extends RefCounted
## Challenges (training/challenges.json): scored situations flown with no coaching. A challenge uses the lesson
## schema (training/lessons.json "_doc") and runs on the same engine (training_logic.gd, training_session.gd), plus:
##   goal      one line for the goal card
##   setup.radios  radio setup at the start, e.g. {"nav1": {"ils": ["VABB", "27"]}} (core/setup_radios.gd; lessons may use it too)
##   marks     ground marks that are part of the task, shown at every assist level: "spot" (bar at mark_m), "stop_line"
##             (red bar at stop_m) (training/challenge_marks.gd)
##   mark_m    target point, m past the threshold (the "mark" metric is along - mark_m)
##   stop_m    stop line, m past the threshold
##   grades    as lessons, plus an optional "weight" (default 1) for the score out of 1000 (challenge_score.gd)
## The file is parsed once and shared (PERFORMANCE-RULES 7). What load_all() and find() return is the RESOLVED challenge
## (ChallengeResolve: derived wind and temperature, scaled speeds and lengths, filled texts, shared rules and grades expanded)
## for the aircraft it was written for (the first of its "aircraft" list); find(id, aircraft) resolves it for another aircraft.
## A challenge with any error (ChallengeValidate) is left out and its messages are in errors().

const PATH := "res://training/challenges.json"

static var _cache: Array = []
static var _raw: Array = []
static var _shared := {}
static var _errors: Array = []
static var _other := {}  # "id|aircraft" -> resolved for an aircraft the challenge was not written for
static var _loaded := false


static func load_all() -> Array:
	if not _loaded:
		_loaded = true
		var j = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		_raw = j.challenges if j is Dictionary and j.has("challenges") else []
		_shared = j.get("shared", {}) if j is Dictionary else {}
		var seen := []
		for r in _raw:
			if str(r.get("id", "")) in seen:
				_errors.append("%s: the id is used twice" % r.get("id", "?"))
				continue
			seen.append(str(r.get("id", "")))
			var res := resolve_raw(r, written_for(r))
			for aid in (r.get("per_aircraft", {}) as Dictionary):  # a variant must be sound too, whoever flies it
				if str(aid) != written_for(r):
					var v := resolve_raw(r, str(aid))
					_errors.append_array(v.errors)
					_other["%s|%s" % [r.get("id", ""), aid]] = v.entry if v.errors.is_empty() else {}  # find() reuses it
			_errors.append_array(res.errors)
			if res.errors.is_empty():
				_cache.append(res.entry)
		for e in _errors:
			push_error("challenges.json: " + str(e))
	return _cache


## The aircraft a raw challenge was written for (first of its "aircraft" list).
static func written_for(raw: Dictionary) -> String:
	var ids: Array = raw.get("aircraft", [])
	return str(ids[0]) if not ids.is_empty() else AircraftDef.DEFAULT_ID


## {entry, errors} of a raw challenge for an aircraft (ChallengeResolve with the file's shared blocks and the runway data).
static func resolve_raw(raw: Dictionary, aircraft_id: String) -> Dictionary:
	return ChallengeResolve.resolve(raw, aircraft_id, _shared, SetupChecks.runways())


## The validation messages of every challenge that failed to load (none when the file is sound).
static func errors() -> Array:
	load_all()
	return _errors


## The challenge `id`, resolved; for `aircraft` (not the one it was written for) its numbers scaled to that aircraft, with its
## per_aircraft changes. {} when there is none, or when it does not resolve for that aircraft (a stop line past the runway).
static func find(id: String, aircraft := "") -> Dictionary:
	load_all()
	for c in _cache:
		if c.id == id:
			if aircraft == "" or aircraft == written_for(_raw_of(id)):
				return c
			var key := "%s|%s" % [id, aircraft]
			if not _other.has(key):
				var res := resolve_raw(_raw_of(id), aircraft)
				_other[key] = res.entry if res.errors.is_empty() else {}
			return _other[key]
	return {}


static func _raw_of(id: String) -> Dictionary:
	for r in _raw:
		if r.get("id", "") == id:
			return r
	return {}


## The challenges this aircraft may fly, in order: it is one of the challenge's candidates ("aircraft") and the runway is big
## enough for it (ChallengeFit.check). No fallback to "all": an aircraft with none gets none.
static func for_aircraft(aircraft_id: String) -> Array:
	return load_all().filter(func(c): return ChallengeFit.check(c, aircraft_id).ok)


## Setup keys written for the challenge's own (first candidate) aircraft: another aircraft gets its own defaults instead,
## unless its per_aircraft patch states the key itself (the A320's payload and air start).
const OWN_AIRCRAFT_KEYS := ["fuel_gal", "copilot_kg", "rear_kg", "baggage_kg", "cabin_kg", "cargo_kg", "air_ft", "air_nm", "air_kt"]
const PAYLOAD_KEYS := ["fuel_gal", "copilot_kg", "rear_kg", "baggage_kg", "cabin_kg", "cargo_kg"]


## Has challenge `id` a per_aircraft patch for `aircraft`? Its numbers are then the patch's own (the A320's payload, weight and
## measured landing distance), also when the aircraft is the first candidate (ils_mumbai_night is written for the A320 only,
## its base entry is the old Cessna text that the patch replaces).
static func has_variant(id: String, aircraft: String) -> bool:
	load_all()
	return (_raw_of(id).get("per_aircraft", {}) as Dictionary).has(aircraft)


## The setup keys the per_aircraft patch of `aircraft` states for challenge `id` (what that aircraft has of its own).
static func variant_setup_keys(id: String, aircraft: String) -> Array:
	var patch = _raw_of(id).get("per_aircraft", {}).get(aircraft, {})
	var s = patch.get("setup", {}) if patch is Dictionary else {}
	return (s as Dictionary).keys() if s is Dictionary else []


## Start a challenge: the lesson path with no coaching, in challenge mode. `aircraft` flies it for this challenge only
## (Session.end_lesson gives the Free-flight setup back); "" = the Free-flight aircraft if it is eligible, else the first
## eligible one (ChallengeFit.choices). Another aircraft than the first candidate flies the challenge as resolved for it
## (find(id, aircraft): its own bands, texts and weather); the payload and air-start numbers written for the first candidate are
## dropped (its own defaults apply) unless the aircraft's per_aircraft patch states them.
static func begin(ch: Dictionary, aircraft := "") -> void:
	if aircraft == "":
		aircraft = str(ChallengeFit.choices(ch, str(Session.setup.get("aircraft", AircraftDef.DEFAULT_ID))).default)
	var own: bool = aircraft == str(ChallengeFit.candidates(ch)[0])
	var base := ch
	var given := []
	if not own:
		var v := find(str(ch.get("id", "")), aircraft)  # {} for a challenge not in the file
		if not v.is_empty():
			base = v
		given = variant_setup_keys(str(ch.get("id", "")), aircraft)
	var c := base.duplicate()  # the cached challenge is shared: never written to
	var setup: Dictionary = base.setup.duplicate()
	setup.aircraft = aircraft
	if not own:
		for k in OWN_AIRCRAFT_KEYS:
			if not k in given:
				setup.erase(k)
	c.setup = setup
	TrainingLogic.begin(c, "off", "challenge")
	if not own:
		var keep := {}
		for k in PAYLOAD_KEYS:
			if setup.has(k):
				keep[k] = setup[k]
		Session.apply_payload_defaults(AircraftDef.load_def(aircraft))
		for k in keep:
			Session.setup[k] = keep[k]
