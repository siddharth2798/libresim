class_name ChallengeHistory
extends RefCounted
## One pilot's scored attempts of one challenge in one aircraft: the "history" list of a challenges.json entry
## ({best, stars, date, attempts, history: [{s: score, d: "2026-12-08 14:03:11", n: attempt number}]}), oldest first. It feeds the
## result card's last-five chart and the leaderboard's "Every attempt" view (core/leaderboard.gd). Capped at MAX, so the file
## stays small: the oldest attempt goes first, except the best one, which stays (a pilot's best always shows on the leaderboard).
## An entry saved before the history existed has none: readers cope (Leaderboard adds the best as one attempt). Pure functions.

const MAX := 30


## `history` (anything: a damaged file may hold anything) with the new attempt added and the cap kept.
static func add(history: Variant, score: int, attempt: int, stamp: String) -> Array:
	var out := clean(history)
	out.append({"s": score, "d": stamp, "n": attempt})
	while out.size() > MAX:
		var drop := 0
		if int(out[0].s) >= _top(out):  # the oldest is the best (the first one reaching it): keep it, drop the next oldest
			drop = 1
		out.remove_at(drop)
	return out


## Only the well-formed attempts: a dictionary with a positive integer score.
static func clean(history: Variant) -> Array:
	var out := []
	if history is Array:
		for h in history:
			if h is Dictionary and (h.get("s") is float or h.get("s") is int) and int(h.s) > 0:
				out.append({"s": int(h.s), "d": str(h.get("d", "")), "n": int(h.get("n", 0))})
	return out


## The scores of the last `count` attempts, oldest first.
static func last_scores(entry: Dictionary, count := 5) -> Array:
	var h := clean(entry.get("history"))
	return h.slice(maxi(h.size() - count, 0)).map(func(a): return int(a.s))


static func _top(h: Array) -> int:
	var t := 0
	for a in h:
		t = maxi(t, int(a.s))
	return t
