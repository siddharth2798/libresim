class_name ChallengeScore
extends RefCounted
## A finished challenge's score out of 1000 and the saved best (pure functions, no nodes).
## Each grade item scores 0..1: 1 inside `good`; outside it, falling linearly to EDGE at the edge of `ok`; 0 beyond `ok` or
## when the value never happened (NaN). A continuous score separates two good runs, which 2 / 1 / 0 points cannot.
## Total = 1000 * sum(weight * item) / sum(weight), weight from the grade (default 1). Stars: 3 at STAR3, 2 at STAR2, else 1.
## Bests: the pilot's challenges.json {key: {best, stars, date, attempts, history}}, key = best_key(id, aircraft): the id for the Cessna,
## "id@a320" for another aircraft; history = the last scored attempts (challenge_history.gd). Written only in an interactive game
## (Session.interactive()). Every pilot's file is read by the leaderboard (core/leaderboard.gd).

const SAVE_FILE := "challenges.json"  # in the current pilot's folder (Pilots.path)
static var save_path := ""  # tests redirect it; "" = the current pilot's file (bests_path())
const EDGE := 0.4
const STAR3 := 800
const STAR2 := 550


## Item score of value `v` against `good` [lo, hi] and `ok` [lo, hi].
static func item(v: float, good: Array, ok: Array) -> float:
	if is_nan(v):
		return 0.0
	var glo := float(good[0])
	var ghi := float(good[1])
	var olo := float(ok[0])
	var ohi := float(ok[1])
	if v >= glo and v <= ghi:
		return 1.0
	if v < glo:
		if v < olo or glo <= olo:
			return 0.0
		return 1.0 - (1.0 - EDGE) * (glo - v) / (glo - olo)
	if v > ohi or ohi <= ghi:
		return 0.0
	return 1.0 - (1.0 - EDGE) * (v - ghi) / (ohi - ghi)


static func stars_for(total: int) -> int:
	return 3 if total >= STAR3 else (2 if total >= STAR2 else 1)


## Score a finished run (TrainingLogic.new_run / step): {total, base (the part marks before the faults), deductions [{reason, tip,
## severity, points}], go_arounds, stars, time (s flown), items: [{label, value, unit, frac, weight, good}]}. total = base after every
## fault the run kept (ChallengeFaults.apply); a part that never happened (value NaN) scores 0.
static func score(run: Dictionary) -> Dictionary:
	var items := []
	var sum := 0.0
	var wsum := 0.0
	for g in run.lesson.get("grades", []):
		var v := TrainingLogic.result(run, g.source, g.name)
		var w := float(g.get("weight", 1.0))
		var f := item(v, g.good, g.ok)
		items.append({"label": g.label, "value": v, "unit": g.get("unit", ""), "frac": f, "weight": w, "good": g.good})
		sum += w * f
		wsum += w
	var base := roundi(1000.0 * sum / wsum) if wsum > 0.0 else 0
	var cut := ChallengeFaults.apply(base, run.get("faults", []))
	return {"total": cut.total, "base": base, "deductions": cut.deductions, "go_arounds": int(run.get("go_arounds", 0)),
		"stars": stars_for(cut.total), "time": float(run.get("t", 0.0)), "items": items}


static func bests_path() -> String:
	return Pilots.resolve(save_path, SAVE_FILE)


static func load_bests() -> Dictionary:
	if FileAccess.file_exists(bests_path()):
		var d = JSON.parse_string(FileAccess.get_file_as_string(bests_path()))
		if d is Dictionary:
			return d
	return {}


## The key of a best: the challenge id for the default aircraft (the Cessna: the bests saved before there was a choice stay
## valid), "id@aircraft" for any other, so two aircraft never share or compare a best.
static func best_key(id: String, aircraft := "") -> String:
	return id if aircraft in ["", AircraftDef.DEFAULT_ID] else "%s@%s" % [id, aircraft]


## The saved entry {best, stars, date, attempts} of a challenge flown in `aircraft` ({} when not flown); `bests`: load_bests().
static func entry(bests: Dictionary, id: String, aircraft := "") -> Dictionary:
	var e = bests.get(best_key(id, aircraft), {})
	return e if e is Dictionary else {}


## The highest saved entry of a challenge over every aircraft ({} when not flown): the home card's "best". `offered`: the aircraft
## the challenge is flown in now (its "aircraft" list); a best saved in another one (the Cessna's of the Mumbai ILS, dropped) is
## ignored, not deleted. Empty = every aircraft.
static func entry_any(bests: Dictionary, id: String, offered: Array = []) -> Dictionary:
	var top := {}
	var seen := {}
	for a in (offered if not offered.is_empty() else [AircraftDef.DEFAULT_ID] + _flown_in(bests, id)):
		var k := best_key(id, str(a))
		if seen.has(k):
			continue
		seen[k] = true
		var e := entry(bests, id, str(a))
		if not e.is_empty() and (top.is_empty() or int(e.get("best", 0)) > int(top.get("best", 0))):
			top = e
	return top


## The aircraft ids with a saved "id@aircraft" entry of the challenge.
static func _flown_in(bests: Dictionary, id: String) -> Array:
	var out := []
	for k in bests:
		if str(k).begins_with(id + "@"):
			out.append(str(k).substr(id.length() + 1))
	return out


static func best_of(id: String, aircraft := "") -> int:
	return int(entry(load_bests(), id, aircraft).get("best", 0))


## Record a finished attempt (in `aircraft`: "" = the default); the best only ever goes up, and the attempt joins the entry's
## history (challenge_history.gd; the leaderboard and the result card read it). Returns {best, new_best, attempts, prev_best (the
## best before this run, 0 on a first score), bests (every entry of the pilot's file with this run in it, written or not)}.
static func save_best(id: String, total: int, stars: int, aircraft := "") -> Dictionary:
	var d := load_bests()
	var key := best_key(id, aircraft)
	var e: Dictionary = {"best": 0, "stars": 0, "date": "", "attempts": 0}
	if d.get(key) is Dictionary:
		e.merge(d[key], true)
	var prev := int(e.best)
	var beat := total > prev
	e.attempts = int(e.attempts) + 1
	if beat:
		e.best = total
		e.stars = stars
		e.date = Time.get_date_string_from_system()
	e["history"] = ChallengeHistory.add(e.get("history"), total, int(e.attempts), Time.get_datetime_string_from_system(false, true))
	d[key] = e
	if Session.interactive():  # a probe or command-line run must not touch the player's bests
		var f := FileAccess.open(bests_path(), FileAccess.WRITE)
		if f:
			f.store_string(JSON.stringify(d))
	return {"best": int(e.best), "new_best": beat, "attempts": int(e.attempts), "prev_best": prev, "bests": d}
