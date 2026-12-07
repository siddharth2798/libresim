class_name ChallengeScore
extends RefCounted
## A finished challenge's score out of 1000 and the saved best (pure functions, no nodes).
## Each grade item scores 0..1: 1 inside `good`; outside it, falling linearly to EDGE at the edge of `ok`; 0 beyond `ok` or
## when the value never happened (NaN). A continuous score separates two good runs, which 2 / 1 / 0 points cannot.
## Total = 1000 * sum(weight * item) / sum(weight), weight from the grade (default 1). Stars: 3 at STAR3, 2 at STAR2, else 1.
## Bests: user://challenges.json {id: {best, stars, date, attempts}}, written only in an interactive game (Session.interactive()).

const SAVE := "user://challenges.json"
static var save_path := SAVE  # tests redirect it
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


## Score a finished run (TrainingLogic.new_run / step): {total, stars, time (s flown), items: [{label, value, unit, frac, weight}]}.
static func score(run: Dictionary) -> Dictionary:
	var items := []
	var sum := 0.0
	var wsum := 0.0
	for g in run.lesson.get("grades", []):
		var v := TrainingLogic.result(run, g.source, g.name)
		var w := float(g.get("weight", 1.0))
		var f := item(v, g.good, g.ok)
		items.append({"label": g.label, "value": v, "unit": g.get("unit", ""), "frac": f, "weight": w})
		sum += w * f
		wsum += w
	var total := roundi(1000.0 * sum / wsum) if wsum > 0.0 else 0
	return {"total": total, "stars": stars_for(total), "time": float(run.get("t", 0.0)), "items": items}


static func load_bests() -> Dictionary:
	if FileAccess.file_exists(save_path):
		var d = JSON.parse_string(FileAccess.get_file_as_string(save_path))
		if d is Dictionary:
			return d
	return {}


static func best_of(id: String) -> int:
	return int((load_bests().get(id, {}) as Dictionary).get("best", 0))


## Record a finished attempt; the best only ever goes up. Returns {best, new_best, attempts} (new_best: this run beat it).
static func save_best(id: String, total: int, stars: int) -> Dictionary:
	var d := load_bests()
	var e: Dictionary = d.get(id, {"best": 0, "stars": 0, "date": "", "attempts": 0})
	var beat := total > int(e.best)
	e.attempts = int(e.attempts) + 1
	if beat:
		e.best = total
		e.stars = stars
		e.date = Time.get_date_string_from_system()
	d[id] = e
	if Session.interactive():  # a probe or command-line run must not touch the player's bests
		var f := FileAccess.open(save_path, FileAccess.WRITE)
		if f:
			f.store_string(JSON.stringify(d))
	return {"best": int(e.best), "new_best": beat, "attempts": int(e.attempts)}
