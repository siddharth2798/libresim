extends RefCounted
## The local leaderboard (core/leaderboard.gd, training/challenge_history.gd): reading every pilot's scores, ranking with ties, the
## words of a rank and of the gap, the attempt history and its cap. Scratch pilot lists under user://_test_leaderboard/ (see
## leaderboard_fixture.gd); the player's pilots and scores are never touched.

const F := preload("res://tests/leaderboard_fixture.gd")
const J := "spot_juhu"


func teardown() -> void:
	F.cleanup()


func _names(rows: Array) -> Array:
	return rows.map(func(r): return r.name)


func _ranks(rows: Array) -> Array:
	return rows.map(func(r): return r.rank)


# ---- reading ---------------------------------------------------------------------------------------

func test_every_pilots_own_file_is_read_and_ranked_best_first() -> String:
	var st := F.store("read", [["Asha", "blue", {J: F.entry(912, "2026-12-08", 5)}], ["Rohan", "amber", {J: F.entry(861, "2026-12-06", 3)}],
		["Meera", "green", {J: F.entry(604, "2026-12-02", 2)}]])
	var rows := Leaderboard.best_rows(Leaderboard.load_all(st), J, "c172", F.id_of(st, "Meera"))
	if _names(rows) != ["Asha", "Rohan", "Meera"] or _ranks(rows) != [1, 2, 3]:
		return "best first: %s %s" % [_names(rows), _ranks(rows)]
	var r: Dictionary = rows[0]
	if r.score != 912 or r.stars != 3 or r.tries != 5 or r.date != "2026-12-08" or r.color != "blue" or r.you:
		return "a row carries score, stars, tries, date and colour: %s" % [r]
	return "" if rows[2].you and not rows[1].you else "only the viewer's row is 'you'"


func test_a_pilot_with_no_file_has_no_row_and_no_error() -> String:
	var st := F.store("nofile", [["Asha", "blue", {J: F.entry(700, "2026-12-01", 1)}], ["Rohan", "amber"]])
	var boards := Leaderboard.load_all(st)
	var rows := Leaderboard.best_rows(boards, J, "c172")
	if boards.size() != 2 or rows.size() != 1 or rows[0].name != "Asha":
		return "both pilots are boards, only Asha has a score: %d boards, %s" % [boards.size(), _names(rows)]
	return "" if Leaderboard.count_scores(boards, J) == 1 and Leaderboard.tile(boards, J, "c172", F.id_of(st, "Rohan")).is_empty() else "a pilot who has not flown it has no tile"


func test_a_damaged_or_partial_file_is_skipped_not_fatal() -> String:
	var st := F.store("bad", [["Asha", "blue", {J: F.entry(700, "2026-12-01", 1)}], ["Rohan", "amber"], ["Meera", "green"], ["Kiran", "pink"], ["Zed", "teal"]])
	F.write_text(st, F.id_of(st, "Rohan"), "{\"spot_juhu\": {\"best\": 8")  # cut off in the middle
	F.write_text(st, F.id_of(st, "Meera"), "[1, 2, 3]")  # valid JSON, not a table
	F.write_text(st, F.id_of(st, "Kiran"), "not json at all")
	F.write(st, F.id_of(st, "Zed"), {J: {"stars": 2}, "xwind_pune": "oops", "ils_mumbai_night": {"best": 0}})  # entries without a usable best
	var boards := Leaderboard.load_all(st)
	var rows := Leaderboard.best_rows(boards, J, "c172")
	if _names(rows) != ["Asha"]:
		return "only the sound entry counts: %s" % [_names(rows)]
	var n := 0
	for b in boards:
		n += (b.bests as Dictionary).size()
	return "" if n == 1 else "the damaged files give no entries at all (%d)" % n


func test_a_deleted_pilot_is_gone_from_the_board() -> String:
	var st := F.store("deleted", [["Asha", "blue", {J: F.entry(900, "2026-12-01", 2)}], ["Rohan", "amber", {J: F.entry(800, "2026-12-02", 2)}]])
	var rohan := F.id_of(st, "Rohan")
	if not st.delete(rohan):
		return "the scratch pilot should delete"
	var rows := Leaderboard.best_rows(Leaderboard.load_all(st), J, "c172")
	if _names(rows) != ["Asha"] or FileAccess.file_exists(st.path_of(rohan, ChallengeScore.SAVE_FILE)):
		return "Rohan's scores go with his folder: %s" % [_names(rows)]
	return ""


func test_a_list_with_no_pilot_reads_the_plain_file_as_one_pilot() -> String:
	F.cleanup()
	var st := PilotStore.new(F.ROOT + "empty/")
	var keep := ChallengeScore.save_path
	ChallengeScore.save_path = F.ROOT + "plain.json"
	DirAccess.make_dir_recursive_absolute(F.ROOT)
	FileAccess.open(ChallengeScore.save_path, FileAccess.WRITE).store_string(JSON.stringify({J: F.entry(640, "2026-12-01", 1)}))
	var boards := Leaderboard.load_all(st)
	ChallengeScore.save_path = keep
	var rows := Leaderboard.best_rows(boards, J, "c172", "")
	return "" if boards.size() == 1 and rows.size() == 1 and rows[0].you else "no pilot: one board for the plain file (%d boards)" % boards.size()


func test_the_aircraft_have_their_own_boards() -> String:
	var st := F.store("aircraft", [["Asha", "blue", {"xwind_pune": F.entry(700, "2026-12-01", 1), "xwind_pune@a320": F.entry(500, "2026-12-02", 1)}],
		["Rohan", "amber", {"xwind_pune@a320": F.entry(650, "2026-12-03", 2)}]])
	var b := Leaderboard.load_all(st)
	var cess := Leaderboard.best_rows(b, "xwind_pune", "c172")
	var jet := Leaderboard.best_rows(b, "xwind_pune", "a320")
	if _names(cess) != ["Asha"] or _names(jet) != ["Rohan", "Asha"]:
		return "Cessna %s, A320 %s" % [_names(cess), _names(jet)]
	return "" if Leaderboard.count_scores(b, "xwind_pune") == 3 else "a challenge counts the scores of every aircraft (%d)" % Leaderboard.count_scores(b, "xwind_pune")


## The Mumbai ILS is the A320's alone: a score saved in the Cessna before that stays in the file but is not counted, not ranked and
## not the home card's best.
func test_scores_in_an_aircraft_the_challenge_dropped_are_ignored_not_deleted() -> String:
	var ils := "ils_mumbai_night"
	var st := F.store("dropped", [["Asha", "blue", {ils: F.entry(900, "2026-12-01", 3), ils + "@a320": F.entry(700, "2026-12-02", 1)}],
		["Rohan", "amber", {ils: F.entry(800, "2026-12-03", 2)}]])
	var b := Leaderboard.load_all(st)
	var offered: Array = ChallengeFit.candidates(ChallengeCatalog.find(ils))
	if offered != ["a320"]:
		return "the Mumbai ILS is offered in the A320 only: %s" % [offered]
	if Leaderboard.count_scores(b, ils) != 3 or Leaderboard.count_scores(b, ils, offered) != 1:
		return "3 saved scores, 1 in the offered aircraft: %d / %d" % [Leaderboard.count_scores(b, ils), Leaderboard.count_scores(b, ils, offered)]
	if Leaderboard.count_scores(b, ils, ["a320", "a320"]) != 1 or Leaderboard.count_scores(b, "xwind_pune", offered) != 0:
		return "a listed aircraft counts once; another challenge's keys do not count"
	var asha: Dictionary = b[0].bests
	if int(ChallengeScore.entry_any(asha, ils).best) != 900 or int(ChallengeScore.entry_any(asha, ils, offered).best) != 700:
		return "the home card's best is over the offered aircraft only: %s / %s" % [ChallengeScore.entry_any(asha, ils).get("best"), ChallengeScore.entry_any(asha, ils, offered).get("best")]
	if not ChallengeScore.entry_any(b[1].bests, ils, offered).is_empty():
		return "Rohan flew only the dropped Cessna version: not flown"
	var info := HomeShortcuts.challenge_info(ChallengeCatalog.load_all(), b[1].bests)
	if not info.is_empty():
		return "the Challenges card does not count a dropped aircraft's best: %s" % [info]
	var kept := Leaderboard.read_file(st.path_of(F.id_of(st, "Rohan"), ChallengeScore.SAVE_FILE))
	return "" if kept.has(ils) and Leaderboard.best_rows(b, ils, "a320").size() == 1 else "nothing is deleted, the A320 board has Asha alone"


func test_a_finished_run_that_was_not_written_is_still_on_the_board() -> String:
	var st := F.store("over", [["Asha", "blue", {J: F.entry(700, "2026-12-01", 1)}]])
	var asha := F.id_of(st, "Asha")
	var boards := Leaderboard.load_all(st, {asha: {J: F.entry(880, "2026-12-08", 2)}})
	return "" if Leaderboard.best_rows(boards, J, "c172")[0].score == 880 else "`over` replaces the file's entries (a probe writes nothing)"


# ---- ranking ---------------------------------------------------------------------------------------

func test_ties_share_a_rank_and_the_earlier_date_goes_first() -> String:
	var st := F.store("ties", [["Asha", "blue", {J: F.entry(800, "2026-12-05", 2)}], ["Rohan", "amber", {J: F.entry(800, "2026-12-03", 2)}],
		["Meera", "green", {J: F.entry(900, "2026-12-08", 1)}], ["Kiran", "pink", {J: F.entry(500, "2026-12-01", 1)}], ["Zed", "teal", {J: F.entry(800, "2026-12-03", 4)}]])
	var rows := Leaderboard.best_rows(Leaderboard.load_all(st), J, "c172")
	if _names(rows) != ["Meera", "Rohan", "Zed", "Asha", "Kiran"]:
		return "900, then the 800s earliest date first (same day: the pilot list's order), then 500: %s" % [_names(rows)]
	return "" if _ranks(rows) == [1, 2, 2, 2, 5] else "ties share the rank and the next is skipped: %s" % [_ranks(rows)]


func test_stars_follow_the_thresholds_of_the_score() -> String:
	var st := F.store("stars", [["A", "blue", {J: F.entry(800, "2026-12-01", 1)}], ["B", "blue", {J: F.entry(799, "2026-12-01", 1)}],
		["C", "blue", {J: F.entry(550, "2026-12-01", 1)}], ["D", "blue", {J: F.entry(549, "2026-12-01", 1)}]])
	var s := Leaderboard.best_rows(Leaderboard.load_all(st), J, "c172").map(func(r): return r.stars)
	return "" if s == [3, 2, 2, 1] else "3 stars from 800, 2 from 550: %s" % [s]


func test_attempt_rows_are_the_best_attempts_of_everybody() -> String:
	var st := F.store("attempts", [["Asha", "blue", {J: F.entry(912, "2026-12-08", 5, [[640, "2026-12-01 10:00:00"], [720, "2026-12-02 10:00:00"], [701, "2026-12-03 10:00:00"], [848, "2026-12-04 10:00:00"], [912, "2026-12-08 10:00:00"]])}],
		["Rohan", "amber", {J: F.entry(861, "2026-12-06", 3, [[500, "2026-12-05 09:00:00"], [861, "2026-12-06 09:00:00"], [700, "2026-12-07 09:00:00"]])}]])
	var rows := Leaderboard.attempt_rows(Leaderboard.load_all(st), J, "c172", F.id_of(st, "Asha"))
	if rows.size() != Leaderboard.ATTEMPT_ROWS:
		return "the top %d attempts of all pilots, got %d" % [Leaderboard.ATTEMPT_ROWS, rows.size()]
	var got := rows.map(func(r): return "%s %d #%d" % [r.name, r.score, r.tries])
	if got != ["Asha 912 #5", "Rohan 861 #2", "Asha 848 #4", "Asha 720 #2", "Asha 701 #3"]:
		return "attempts ranked across pilots: %s" % [got]
	return "" if rows[0].you and rows[2].you and not rows[1].you else "the viewer's attempts are marked"


func test_an_old_entry_without_history_still_shows_its_best() -> String:
	var st := F.store("legacy", [["Asha", "blue", {J: {"best": 777, "stars": 3, "date": "2026-11-30", "attempts": 4}}]])
	var rows := Leaderboard.attempt_rows(Leaderboard.load_all(st), J, "c172")
	return "" if rows.size() == 1 and rows[0].score == 777 and rows[0].tries == 0 and rows[0].date == "2026-11-30" else "the best is the one attempt known: %s" % [rows]


# ---- the words -------------------------------------------------------------------------------------

func test_ordinals_and_rank_text() -> String:
	var want := {1: "1st", 2: "2nd", 3: "3rd", 4: "4th", 10: "10th", 11: "11th", 12: "12th", 13: "13th", 21: "21st", 22: "22nd", 23: "23rd", 101: "101st", 111: "111th", 112: "112th"}
	for n in want:
		if Leaderboard.ordinal(n) != want[n]:
			return "%d is '%s', got '%s'" % [n, want[n], Leaderboard.ordinal(n)]
	return "" if Leaderboard.rank_text(1, 4) == "1st of 4" and Leaderboard.rank_text(2, 3) == "2nd of 3" else "rank text: %s" % Leaderboard.rank_text(1, 4)


func test_the_gap_line_says_ahead_behind_or_level() -> String:
	var st := F.store("gap", [["Asha", "blue", {J: F.entry(912, "2026-12-08", 5)}], ["Rohan", "amber", {J: F.entry(861, "2026-12-06", 3)}],
		["Meera", "green", {J: F.entry(604, "2026-12-02", 2)}], ["Kiran", "pink", {J: F.entry(377, "2026-12-01", 1)}]])
	var b := Leaderboard.load_all(st)
	var rows := Leaderboard.best_rows(b, J, "c172")
	var say := func(who: String) -> String: return Leaderboard.gap_text(rows, F.id_of(st, who))
	if say.call("Asha") != "You are 51 points ahead of Rohan.":
		return "first: ahead of the runner-up: '%s'" % say.call("Asha")
	if say.call("Meera") != "You are 257 points behind Rohan.":
		return "behind the one just above: '%s'" % say.call("Meera")
	var one := F.store("gap1", [["Asha", "blue", {J: F.entry(861, "2026-12-06", 3)}], ["Rohan", "amber", {J: F.entry(860, "2026-12-06", 3)}], ["Meera", "green", {J: F.entry(861, "2026-12-07", 3)}]])
	var r1 := Leaderboard.best_rows(Leaderboard.load_all(one), J, "c172")
	if Leaderboard.gap_text(r1, F.id_of(one, "Rohan")) != "You are 1 point behind Meera.":
		return "one point is singular: '%s'" % Leaderboard.gap_text(r1, F.id_of(one, "Rohan"))
	if Leaderboard.gap_text(r1, F.id_of(one, "Asha")) != "You are level with Meera.":
		return "equal scores are level: '%s'" % Leaderboard.gap_text(r1, F.id_of(one, "Asha"))
	if Leaderboard.gap_text(Leaderboard.best_rows(Leaderboard.load_all(F.store("gap0", [["Asha", "blue", {J: F.entry(5, "2026-12-06", 1)}]])), J, "c172"), "x") != "":
		return "nobody to compare to: no line"
	return ""


func test_short_dates() -> String:
	if Leaderboard.short_date("2026-12-08") != "8 Dec" or Leaderboard.short_date("2026-01-31 14:03:11") != "31 Jan":
		return "'8 Dec' / '31 Jan'"
	return "" if Leaderboard.short_date("") == "-" and Leaderboard.short_date("later") == "later" else "no date: a dash"


# ---- the history of attempts -----------------------------------------------------------------------

func test_the_history_keeps_the_last_attempts_and_the_best() -> String:
	var h := []
	for i in ChallengeHistory.MAX + 8:
		h = ChallengeHistory.add(h, 300 + i, i + 1, "2026-12-%02d 10:00:00" % (1 + i % 28))
	if h.size() != ChallengeHistory.MAX or int(h[-1].s) != 300 + ChallengeHistory.MAX + 7 or int(h[0].s) != 300 + 8:
		return "capped at %d, oldest first, newest last (%d entries, first %s)" % [ChallengeHistory.MAX, h.size(), h[0]]
	var g := []
	g = ChallengeHistory.add(g, 990, 1, "2026-12-01 10:00:00")  # the best is the oldest, and must stay
	for i in ChallengeHistory.MAX + 5:
		g = ChallengeHistory.add(g, 100 + i, i + 2, "2026-12-02 10:00:00")
	return "" if g.size() == ChallengeHistory.MAX and int(g[0].s) == 990 else "the best attempt is never dropped by the cap: %s" % [g.slice(0, 3)]


func test_the_history_ignores_damage() -> String:
	var h := ChallengeHistory.clean([{"s": 700, "d": "x", "n": 1}, "junk", {"s": "high"}, {"s": 0}, {"s": -4}, {"d": "no score"}, {"s": 610.0}])
	if h.size() != 2 or int(h[0].s) != 700 or int(h[1].s) != 610:
		return "only well-formed attempts with a positive score stay: %s" % [h]
	if ChallengeHistory.clean(null) != [] or ChallengeHistory.clean({"a": 1}) != []:
		return "anything that is not a list is no history"
	return "" if ChallengeHistory.last_scores({"history": [{"s": 1}, {"s": 2}, {"s": 3}, {"s": 4}]}, 3) == [2, 3, 4] else "the last three, oldest first"
