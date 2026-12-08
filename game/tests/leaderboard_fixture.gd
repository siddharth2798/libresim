class_name LeaderboardFixture
extends RefCounted
## Scratch pilot lists with challenge scores for the leaderboard tests (test_leaderboard*.gd, test_challenge_card.gd): a PilotStore
## over user://_test_leaderboard/<tag>/ whose pilots have a challenges.json each. Nothing of the player's is read or written.

const ROOT := "user://_test_leaderboard/"


## A pilot list: pilots = [[name, colour key, {challenge key: entry}], ...] (the entries may be left out); the store is returned.
static func store(tag: String, pilots: Array) -> PilotStore:
	PilotLegacy._remove((ROOT + tag).trim_suffix("/"))
	var st := PilotStore.new(ROOT + tag + "/")
	for p in pilots:
		var r := st.create(p[0], p[1])
		if p.size() > 2 and not (p[2] as Dictionary).is_empty():
			write(st, r.id, p[2])
	return st


static func write(st: PilotStore, id: String, bests: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(st.pilot_dir(id))
	var f := FileAccess.open(st.path_of(id, ChallengeScore.SAVE_FILE), FileAccess.WRITE)
	f.store_string(JSON.stringify(bests))


static func write_text(st: PilotStore, id: String, text: String) -> void:
	DirAccess.make_dir_recursive_absolute(st.pilot_dir(id))
	var f := FileAccess.open(st.path_of(id, ChallengeScore.SAVE_FILE), FileAccess.WRITE)
	f.store_string(text)


## One saved entry: best score, the date of the best, attempts and (optional) the history [[score, "date time"], ...].
static func entry(best: int, date: String, attempts: int, history := []) -> Dictionary:
	var h := []
	for i in history.size():
		h.append({"s": history[i][0], "d": history[i][1], "n": i + 1})
	return {"best": best, "stars": ChallengeScore.stars_for(best), "date": date, "attempts": attempts, "history": h}


static func cleanup() -> void:
	PilotLegacy._remove(ROOT.trim_suffix("/"))


## The id of the pilot called `name` in `st`.
static func id_of(st: PilotStore, name: String) -> String:
	for p in st.pilots:
		if p.name == name:
			return str(p.id)
	return ""
