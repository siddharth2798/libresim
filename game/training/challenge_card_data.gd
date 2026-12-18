class_name ChallengeCardData
extends RefCounted
## What the challenge result card says (training/challenge_card.gd draws it), as plain data, so the words and numbers are tested
## without a node. Built once when the flight ends, from the finished run (`s`: ChallengeScore.score() merged with save_best()'s
## {best, new_best, prev_best, attempts, bests} and TrainingSession's same_weather) and every pilot's scores (core/leaderboard.gd).
##   kind  "best": a new personal best (the leaderboard, the last five attempts)
##         "landed": landed, not a best (the score, the stars and the dropdown, nothing else)
## Both carry the "Why this score?" data (challenge_card_why.gd): `deductions` [{reason, tip, severity, points}] (ChallengeFaults), `items`
## (each scored part with the value flown and its target) and `go_arounds`. The ending without a score (a crash or a gear failure)
## has no data to compute: the card shows the run's own text.

const TOP := 5  # leaderboard rows on the card


static func build(lesson: Dictionary, s: Dictionary, aircraft: String, store: PilotStore, pilot_id: String) -> Dictionary:
	var id := str(lesson.get("id", ""))
	var total := int(s.get("total", 0))
	var best := int(s.get("best", total))
	var prev := int(s.get("prev_best", 0))
	var pilot: Dictionary = store.get_pilot(pilot_id)
	var over := {pilot_id: s.bests} if s.get("bests") is Dictionary else {}
	var boards := Leaderboard.load_all(store, over)
	var rows := Leaderboard.best_rows(boards, id, aircraft, pilot_id)
	var items := _items(s.get("items", []))
	var kind := "best" if bool(s.get("new_best", false)) else "landed"
	var d := {
		"kind": kind, "title": str(lesson.get("title", "")), "total": total, "stars": int(s.get("stars", ChallengeScore.stars_for(total))),
		"items": items, "pilot": pilot_id, "pilot_name": str(pilot.get("name", "Pilot")), "aircraft": aircraft,
		"aircraft_name": LogbookRows.aircraft_name(aircraft), "same_weather": bool(s.get("same_weather", false)),
		"sub": "", "note": "", "chart": [], "rows": _top(rows, pilot_id), "standing": Leaderboard.standing(rows, pilot_id),
		"gap": Leaderboard.gap_text(rows, pilot_id), "best": best, "deductions": s.get("deductions", []), "go_arounds": int(s.get("go_arounds", 0)),
	}
	d.standing_text = Leaderboard.rank_text(d.standing.rank, d.standing.of) if not d.standing.is_empty() else ""
	var bits: Array[String] = [d.aircraft_name]
	var rwy := str((lesson.get("setup", {}) as Dictionary).get("runway", ""))
	if rwy != "":
		bits.append("runway " + rwy)
	bits.append("%s flown" % ChallengeReport.clock(float(s.get("time", 0.0))))
	bits.append(d.pilot_name)
	d.sub = "  ·  ".join(bits)
	if kind == "best":
		d.note = new_best_text(total, prev)
		d.chart = ChallengeHistory.last_scores(ChallengeScore.entry(s.get("bests", {}), id, aircraft), 5)
	return d


## "New personal best, 63 points above your last best." (the first score of a pilot has no last best).
static func new_best_text(total: int, prev: int) -> String:
	if prev <= 0:
		return "New personal best: your first score on this challenge."
	return "New personal best, %s above your last best." % Leaderboard.points(total - prev)


## [{label, value_text ("4.2 m", "-" when it never happened), reached, target ("aim up to 750 m"), pct, frac}].
static func _items(raw: Array) -> Array:
	var out := []
	for it in raw:
		var f := float(it.get("frac", 0.0))
		var unit := str(it.get("unit", "")).get_slice(" ", 0)
		var v := float(it.get("value", NAN))
		var text := "-" if is_nan(v) else ("%.1f" % v if absf(v) < 10.0 else "%.0f" % v) + _unit(unit)
		var good = it.get("good", [])
		out.append({"label": str(it.get("label", "")), "value_text": text, "reached": not is_nan(v), "pct": roundi(f * 100.0), "frac": f,
			"target": target_text(good, unit) if good is Array and good.size() == 2 else ""})
	return out


## What a part aims for, from its good band [low, high]: "aim within 2.5 m" (centred on 0), "aim up to 750 m" (from about 0),
## "aim 150 to 400 m".
static func target_text(good: Array, unit: String) -> String:
	var lo := float(good[0])
	var hi := float(good[1])
	if hi > 0.0 and absf(lo + hi) < 0.001:
		return "aim within %s%s" % [_num(hi), _unit(unit)]
	if lo <= 0.0 and absf(lo) <= 0.1 * hi:
		return "aim up to %s%s" % [_num(hi), _unit(unit)]
	return "aim %s to %s%s" % [_num(lo), _num(hi), _unit(unit)]


static func _num(v: float) -> String:
	return "%d" % roundi(v) if is_equal_approx(v, roundf(v)) and absf(v) >= 1.0 else ("%.1f" % v if absf(v) < 10.0 else "%.0f" % v)


static func _unit(unit: String) -> String:
	return "" if unit == "" else (unit if unit in ["°", "%"] else " " + unit)


## The first TOP rows; a viewer further down takes the last place (their rank number stays true).
static func _top(rows: Array, viewer: String) -> Array:
	var top: Array = rows.slice(0, TOP)
	if rows.size() > TOP and not top.any(func(r): return r.pilot == viewer):
		for r in rows:
			if r.pilot == viewer:
				top[TOP - 1] = r
				break
	return top
