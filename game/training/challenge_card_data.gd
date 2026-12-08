class_name ChallengeCardData
extends RefCounted
## What the challenge result card says (training/challenge_card.gd draws it), as plain data, so the words and numbers are tested
## without a node. Built once when the flight ends, from the finished run (`s`: ChallengeScore.score() merged with save_best()'s
## {best, new_best, prev_best, attempts, bests} and TrainingSession's same_weather) and every pilot's scores (core/leaderboard.gd).
##   kind  "best": a new personal best (the leaderboard, the last five attempts)
##         "landed": landed, not a best (points below the best, the weakest part, the rank that stays)
## The two endings without a score (not completed, crashed) have no data to compute: the card shows the run's own text.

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
		"sub": "", "note": "", "weakest": weakest(items), "chart": [], "rows": _top(rows, pilot_id),
		"standing": Leaderboard.standing(rows, pilot_id), "gap": Leaderboard.gap_text(rows, pilot_id), "best": best,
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
	else:
		d.note = below_text(total, best, d.weakest)
	return d


## "New personal best, 63 points above your last best." (the first score of a pilot has no last best).
static func new_best_text(total: int, prev: int) -> String:
	if prev <= 0:
		return "New personal best: your first score on this challenge."
	return "New personal best, %s above your last best." % Leaderboard.points(total - prev)


## "211 points below your best (912). Weakest part: distance from the bar, 31 m."
static func below_text(total: int, best: int, weak: Dictionary) -> String:
	var s := "Level with your best (%d)." % best if total >= best else "%s below your best (%d)." % [Leaderboard.points(best - total), best]
	return s + (" Weakest part: %s." % weak.text if not weak.is_empty() else "")


## The scored part with the lowest mark, as {text: "distance from the bar, 31 m", frac}; {} when every part is full marks (or none).
static func weakest(items: Array) -> Dictionary:
	var w: Dictionary = {}
	for it in items:
		if float(it.frac) < 0.999 and (w.is_empty() or float(it.frac) < float(w.frac)):
			w = it
	if w.is_empty():
		return {}
	var label := str(w.label)
	if label.length() > 1 and label[1] == label[1].to_lower():  # "Distance ..." -> "distance ..."; "ILS ..." stays
		label = label[0].to_lower() + label.substr(1)
	return {"text": label if w.value_text == "-" else "%s, %s" % [label, w.value_text], "frac": float(w.frac)}


## [{label, value_text ("4.2 m", "-" when it never happened), pct, frac}].
static func _items(raw: Array) -> Array:
	var out := []
	for it in raw:
		var f := float(it.get("frac", 0.0))
		var unit := str(it.get("unit", "")).get_slice(" ", 0)
		var v := float(it.get("value", NAN))
		var text := "-" if is_nan(v) else ("%.1f" % v if absf(v) < 10.0 else "%.0f" % v) + (" " + unit if unit != "" else "")
		out.append({"label": str(it.get("label", "")), "value_text": text, "pct": roundi(f * 100.0), "frac": f})
	return out


## The first TOP rows; a viewer further down takes the last place (their rank number stays true).
static func _top(rows: Array, viewer: String) -> Array:
	var top: Array = rows.slice(0, TOP)
	if rows.size() > TOP and not top.any(func(r): return r.pilot == viewer):
		for r in rows:
			if r.pilot == viewer:
				top[TOP - 1] = r
				break
	return top
