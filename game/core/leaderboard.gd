class_name Leaderboard
extends RefCounted
## The local leaderboard (docs/USAGE.md "Leaderboard and result card"): the scores of every pilot on this computer, read from each
## pilot's own challenges.json (ChallengeScore: {key: {best, stars, date, attempts, history}}, key = ChallengeScore.best_key(id,
## aircraft)). Nothing here talks to anything outside the machine, and there is no export. Pure functions over a list of boards:
##   var boards := Leaderboard.load_all(Pilots.store)   read once when a page opens or a card is built, never per frame
##   Leaderboard.best_rows(boards, id, aircraft)         each pilot's best, ranked
##   Leaderboard.attempt_rows(boards, id, aircraft)      the best attempts of everyone, ranked (a pilot may appear more than once)
## A board is {id, name, color, bests}. A pilot with no file, or a damaged one, has no scores (no error); a deleted pilot is not in
## the store and so not on the board. A store with no pilot (a fresh install, a test) gives one board for the plain user:// file.
## Ranking: higher score first; a tie shares the rank (1, 1, 3) and the earlier date is listed first, then the pilot list's order.
## `over` of load_all(): {pilot id: bests} used instead of the file, for a run that has just finished and may not have been written.

const FILE := ChallengeScore.SAVE_FILE
const ATTEMPT_ROWS := 5  # rows of the "Every attempt" view
const MONTHS := ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]


## Every pilot's board, in the pilot list's order.
static func load_all(store: PilotStore, over := {}) -> Array:
	var out := []
	var pilots: Array = store.pilots
	if pilots.is_empty():
		pilots = [{"id": "", "name": "Pilot", "color": PilotStore.COLORS[0][0]}]
	for p in pilots:
		var id := str(p.id)
		out.append({"id": id, "name": str(p.name), "color": str(p.color),
			"bests": over[id] if over.has(id) else read_file(file_of(store, id))})
	return out


## The file of pilot `id`'s scores (tests redirect the current pilot's: ChallengeScore.save_path).
static func file_of(store: PilotStore, id: String) -> String:
	if ChallengeScore.save_path != "" and id == store.current_id():
		return ChallengeScore.save_path
	return store.path_of(id, FILE)


## The entries of a challenges.json that have a score; {} for a missing, empty or damaged file.
static func read_file(path: String) -> Dictionary:
	var out := {}
	if not FileAccess.file_exists(path):
		return out
	var json := JSON.new()  # a damaged file is a code here; parse_string() would also log an engine error
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary:
		return out
	for k in json.data:
		var e = json.data[k]
		if e is Dictionary and (e.get("best") is float or e.get("best") is int) and int(e.best) > 0:
			out[str(k)] = e
	return out


## Each pilot's best of the challenge in the aircraft, ranked: [{rank, pilot, name, color, score, stars, tries, date, you}].
static func best_rows(boards: Array, id: String, aircraft: String, viewer := "") -> Array:
	var rows := []
	var key := ChallengeScore.best_key(id, aircraft)
	for i in boards.size():
		var e = boards[i].bests.get(key)
		if e is Dictionary:
			rows.append(_row(boards[i], i, int(e.best), maxi(int(e.get("attempts", 1)), 1), str(e.get("date", "")), viewer))
	return _ranked(rows)


## The best attempts of every pilot (not only their best one), at most `limit`, ranked; "tries" is the attempt number (0: an entry
## saved before attempts were kept, only its best is known).
static func attempt_rows(boards: Array, id: String, aircraft: String, viewer := "", limit := ATTEMPT_ROWS) -> Array:
	var rows := []
	var key := ChallengeScore.best_key(id, aircraft)
	for i in boards.size():
		var e = boards[i].bests.get(key)
		if not e is Dictionary:
			continue
		var best := int(e.best)
		var seen := false
		for a in ChallengeHistory.clean(e.get("history")):
			seen = seen or int(a.s) == best
			rows.append(_row(boards[i], i, int(a.s), int(a.n), str(a.d), viewer))
		if not seen:  # the best fell out of the history, or there is none (an old file)
			rows.append(_row(boards[i], i, best, 0, str(e.get("date", "")), viewer))
	return _ranked(rows).slice(0, limit)


static func _row(b: Dictionary, order: int, score: int, tries: int, date: String, viewer: String) -> Dictionary:
	return {"rank": 0, "pilot": b.id, "name": b.name, "color": b.color, "score": score, "stars": ChallengeScore.stars_for(score),
		"tries": tries, "date": date, "you": str(b.id) == viewer, "order": order}


## Sorted (score down, earlier date, pilot order) with ranks; equal scores share the rank of the first of them.
static func _ranked(rows: Array) -> Array:
	rows.sort_custom(func(a, b):
		if a.score != b.score:
			return a.score > b.score
		var da: String = a.date if a.date != "" else "9999"
		var db: String = b.date if b.date != "" else "9999"
		if da != db:
			return da < db
		return a.order < b.order)
	for i in rows.size():
		rows[i].rank = rows[i - 1].rank if i > 0 and rows[i - 1].score == rows[i].score else i + 1
	return rows


## "1st", "2nd", "3rd", "4th", "11th", "22nd".
static func ordinal(n: int) -> String:
	var tail := n % 100
	if tail < 11 or tail > 13:
		match n % 10:
			1: return "%dst" % n
			2: return "%dnd" % n
			3: return "%drd" % n
	return "%dth" % n


## "1st of 4".
static func rank_text(rank: int, of: int) -> String:
	return "%s of %d" % [ordinal(rank), of]


## {rank, of} of the viewer on a best_rows list; {} when the viewer has no score there.
static func standing(rows: Array, viewer: String) -> Dictionary:
	for r in rows:
		if r.you or r.pilot == viewer:
			return {"rank": int(r.rank), "of": rows.size()}
	return {}


## "You are 51 points ahead of Rohan." / "... behind ..." / "You are level with Meera." ("" with nobody to compare to), from a
## best_rows list.
static func gap_text(rows: Array, viewer: String) -> String:
	var mine := -1
	for i in rows.size():
		if rows[i].pilot == viewer:
			mine = i
			break
	if mine < 0 or rows.size() < 2:
		return ""
	var s: int = rows[mine].score
	var above = null
	var below = null
	for r in rows:
		if r.pilot == viewer:
			continue
		if r.score == s:
			return "You are level with %s." % r.name
		if r.score > s:
			above = r  # the last one above is the nearest
		elif below == null:
			below = r
	if rows[mine].rank == 1 and below != null:
		return "You are %s ahead of %s." % [points(s - int(below.score)), below.name]
	return "You are %s behind %s." % [points(int(above.score) - s), above.name] if above != null else ""


## "1 point", "51 points".
static func points(n: int) -> String:
	return "%d point%s" % [n, "" if n == 1 else "s"]


## How many scores (a pilot's best in an aircraft) the challenge has, over the aircraft `offered` (its "aircraft" list: a score
## saved in an aircraft it is no longer flown in is not counted), or over every aircraft when `offered` is empty.
static func count_scores(boards: Array, id: String, offered: Array = []) -> int:
	var n := 0
	for b in boards:
		if offered.is_empty():
			for k in b.bests:
				if str(k) == id or str(k).begins_with(id + "@"):
					n += 1
		else:
			var keys := {}  # a key once, whatever the list says
			for a in offered:
				keys[ChallengeScore.best_key(id, str(a))] = true
			for k in keys:
				if b.bests.has(k):
					n += 1
	return n


## "8 Dec" for "2026-12-08" or "2026-12-08 14:03:11"; the text itself when it is not a date.
static func short_date(d: String) -> String:
	var day := d.left(10).split("-")
	if day.size() != 3 or int(day[1]) < 1 or int(day[1]) > 12:
		return d if d != "" else "-"
	return "%d %s" % [int(day[2]), MONTHS[int(day[1]) - 1]]


## The viewer's tile on the Challenges page: {best, stars, rank, of} for the aircraft ({} when not flown there).
static func tile(boards: Array, id: String, aircraft: String, viewer: String) -> Dictionary:
	var rows := best_rows(boards, id, aircraft, viewer)
	for r in rows:
		if r.pilot == viewer:
			return {"best": int(r.score), "stars": int(r.stars), "rank": int(r.rank), "of": rows.size()}
	return {}
