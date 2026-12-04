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
## The file is parsed once and shared (PERFORMANCE-RULES 7).

const PATH := "res://training/challenges.json"

static var _cache: Array = []
static var _loaded := false


static func load_all() -> Array:
	if not _loaded:
		_loaded = true
		var j = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		_cache = j.challenges if j is Dictionary and j.has("challenges") else []
	return _cache


static func find(id: String) -> Dictionary:
	for c in load_all():
		if c.id == id:
			return c
	return {}


## The challenges written for this aircraft, in order (none listed: all of them, as the Training page does).
static func for_aircraft(aircraft_id: String) -> Array:
	var mine := load_all().filter(func(c): return TrainingLogic.suits(c, aircraft_id))
	return mine if not mine.is_empty() else load_all()


## Start a challenge: the lesson path with no coaching, in challenge mode.
static func begin(ch: Dictionary) -> void:
	TrainingLogic.begin(ch, "off", "challenge")
