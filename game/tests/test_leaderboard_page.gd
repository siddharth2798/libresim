extends Node
## The Leaderboard page (ui/menu/leaderboard_page.gd, leaderboard_rows.gd), the rank chips on the Challenges page's cards
## (lesson_card.gd, challenges_page.gd) and how the page is reached and left (pilot_flow.gd). Built headless over scratch pilot lists
## under user://_test_leaderboard/; the player's pilots and scores are never touched.

const F := preload("res://tests/leaderboard_fixture.gd")

var _nodes: Array[Node] = []
var _was_skip := false
var _start: Control  # the start screen _open_challenges built


func teardown() -> void:
	for n in _nodes:
		if is_instance_valid(n):
			n.free()
	_nodes.clear()
	Pilots.reset_store()
	Session.skip_menu = _was_skip
	Session.end_lesson()
	F.cleanup()


func _hist(scores: Array) -> Array:
	return scores.map(func(s): return [s, "2026-12-0%d 10:00:00" % (1 + scores.find(s))])


func _store(tag := "page") -> PilotStore:
	return F.store(tag, [
		["Asha", "blue", {"spot_juhu": F.entry(912, "2026-12-08", 5, _hist([640, 720, 701, 848, 912])), "xwind_pune": F.entry(780, "2026-12-07", 2), "xwind_pune@a320": F.entry(655, "2026-12-08", 3)}],
		["Rohan", "amber", {"spot_juhu": F.entry(861, "2026-12-06", 3, _hist([500, 861, 700])), "xwind_pune": F.entry(702, "2026-12-05", 2)}],
		["Meera", "green", {"spot_juhu": F.entry(604, "2026-12-02", 2)}],
		["Kiran", "pink", {"spot_juhu": F.entry(377, "2026-12-01", 1), "xwind_pune@a320": F.entry(640, "2026-12-03", 2)}]])


func _page(st: PilotStore, challenge := "", aircraft := "", width := 0.0) -> LeaderboardPage:
	var p := LeaderboardPage.new()
	p.store = st
	p.viewer = F.id_of(st, "Asha")
	p.challenge_id = challenge
	p.aircraft = aircraft
	if width > 0.0:
		p.size = Vector2(width, 700)
	add_child(p)
	_nodes.append(p)
	return p


## A row's cells: rank, initial, name, tag, stars (lit count), extra columns, score.
func _cells(row: Control) -> Dictionary:
	var h := row.get_child(0) as HBoxContainer
	var who := h.get_child(2) as HBoxContainer
	var extras := []
	for i in range(4, h.get_child_count() - 1):
		extras.append((h.get_child(i) as Label).text)
	return {"rank": (h.get_child(0) as Label).text, "initial": (h.get_child(1).get_child(0) as Label).text, "name": (who.get_child(0) as Label).text,
		"tag": (who.get_child(1) as Label).text if who.get_child_count() > 1 else "", "stars": (h.get_child(3).get_child(0) as Label).text.length(),
		"extras": extras, "score": (h.get_child(h.get_child_count() - 1) as Label).text}


func _names(p: LeaderboardPage) -> Array:
	return p.rows.map(func(r): return _cells(r).name)


# ---- the page --------------------------------------------------------------------------------------

func test_the_challenges_come_from_the_catalog_with_their_score_counts() -> String:
	var p := _page(_store())
	var ids := ChallengeCatalog.load_all().map(func(c): return str(c.id))
	if p.challenge_btns.keys() != ids or ids.size() != 6:  # the five coast challenges and Leh
		return "one button per catalog challenge, in order: %s" % [p.challenge_btns.keys()]
	var sub := func(id: String) -> String: return (p.challenge_btns[id].get_meta("sub") as Label).text
	if sub.call("spot_juhu") != "4 scores" or sub.call("xwind_pune") != "4 scores" or sub.call("ils_mumbai_night") != "No scores yet":
		return "'N scores', over both aircraft, or 'No scores yet': %s / %s / %s" % [sub.call("spot_juhu"), sub.call("xwind_pune"), sub.call("ils_mumbai_night")]
	return "" if p.title_label.text == str(ChallengeCatalog.find(p.challenge_id).title) else "the panel is titled with the chosen challenge"


func test_best_per_pilot_rows_show_rank_chip_name_stars_tries_date_and_score() -> String:
	var p := _page(_store(), "spot_juhu")
	if _names(p) != ["Asha", "Rohan", "Meera", "Kiran"] or p.empty_label.visible:
		return "the four pilots, best first: %s" % [_names(p)]
	var a := _cells(p.rows[0])
	if a.rank != "1" or a.initial != "A" or a.tag != "you" or a.stars != 3 or a.score != "912" or a.extras != ["5", "8 Dec"]:
		return "Asha's row: %s" % [a]
	var k := _cells(p.rows[3])
	if k.stars != 1 or k.tag != "" or k.extras != ["1", "1 Dec"]:
		return "Kiran's row: %s" % [k]
	var chip := p.rows[1].get_child(0).get_child(1) as Panel
	return "" if (chip.get_theme_stylebox("panel") as StyleBoxFlat).bg_color == PilotStore.color_of("amber") else "the chip has the pilot's colour"


func test_every_attempt_lists_the_top_attempts_of_all_pilots() -> String:
	var p := _page(_store(), "spot_juhu")
	p.view_btns["all"].pressed.emit()
	if p.view != "all" or p.rows.size() != Leaderboard.ATTEMPT_ROWS:
		return "the view changes and shows the top %d attempts: %d rows" % [Leaderboard.ATTEMPT_ROWS, p.rows.size()]
	var got := p.rows.map(func(r): return "%s %s %s" % [_cells(r).name, _cells(r).score, _cells(r).extras[0]])
	if got != ["Asha 912 #5", "Rohan 861 #2", "Asha 848 #4", "Asha 720 #2", "Asha 701 #3"]:
		return "attempts: %s" % [got]
	p.view_btns["best"].pressed.emit()
	return "" if p.rows.size() == 4 and p.foot_label.text.contains("each pilot's best") else "back to the best of each pilot"


func test_an_aircraft_the_challenge_does_not_offer_is_disabled() -> String:
	var p := _page(_store(), "spot_juhu")
	var jet: Button = p.aircraft_btns["a320"]
	if not jet.disabled or not jet.text.ends_with("(not offered)") or p.aircraft_btns["c172"].disabled:
		return "spot_juhu is Cessna-only: '%s' disabled %s" % [jet.text, jet.disabled]
	p.select_aircraft("a320")
	if p.aircraft != "c172":
		return "a disabled aircraft cannot be chosen"
	p.select("xwind_pune")
	if jet.disabled or jet.text.contains("not offered"):
		return "the Pune crosswind offers the A320: '%s'" % jet.text
	p.select_aircraft("a320")
	if p.aircraft != "a320" or _names(p) != ["Asha", "Kiran"]:
		return "the A320 board of the crosswind: %s %s" % [p.aircraft, _names(p)]
	p.select("spot_juhu")
	return "" if p.aircraft == "c172" and _names(p).size() == 4 else "a challenge that does not offer the A320 goes back to the Cessna"


func test_a_challenge_nobody_has_flown_shows_the_empty_note() -> String:
	var p := _page(_store(), "ils_mumbai_night")
	if not p.rows.is_empty() or not p.empty_label.visible or not p.empty_label.text.begins_with("Nobody has flown this challenge in this aircraft yet"):
		return "the empty state names the situation"
	p.select("spot_juhu")
	return "" if not p.empty_label.visible and p.rows.size() == 4 else "the note goes when there are scores"


## Scores of the Mumbai ILS: Asha and Rohan flew it in the Cessna before it became the A320's alone; Asha and Meera in the A320.
func _ils_store(tag: String) -> PilotStore:
	return F.store(tag, [
		["Asha", "blue", {"ils_mumbai_night": F.entry(950, "2026-12-01", 3), "ils_mumbai_night@a320": F.entry(700, "2026-12-08", 2)}],
		["Rohan", "amber", {"ils_mumbai_night": F.entry(880, "2026-12-02", 1)}],
		["Meera", "green", {"ils_mumbai_night@a320": F.entry(650, "2026-12-03", 1)}]])


func test_the_mumbai_ils_opens_on_the_a320_and_ignores_the_old_cessna_scores() -> String:
	var st := _ils_store("ils")
	var p := _page(st, "ils_mumbai_night", "c172")  # a Cessna asked for: the challenge does not offer it
	if p.aircraft != "a320":
		return "opens on the A320, not the Cessna: '%s'" % p.aircraft
	var cess: Button = p.aircraft_btns["c172"]
	if not cess.disabled or not cess.text.ends_with("(not offered)") or p.aircraft_btns["a320"].disabled or p.aircraft_btns["a320"].text.contains("not offered"):
		return "the Cessna toggle is '(not offered)' and off, the A320 is on: '%s' / '%s'" % [cess.text, p.aircraft_btns["a320"].text]
	if _names(p) != ["Asha", "Meera"] or p.empty_label.visible:
		return "the A320 board only (the Cessna 950 and 880 are not shown): %s" % [_names(p)]
	var sub := (p.challenge_btns["ils_mumbai_night"].get_meta("sub") as Label).text
	if sub != "2 scores":
		return "the count is the A320's two scores, not the file's four: '%s'" % sub
	p.select_aircraft("c172")
	if p.aircraft != "a320":
		return "the Cessna cannot be chosen"
	p.select("spot_juhu")
	p.select("ils_mumbai_night")
	if p.aircraft != "a320" or _names(p) != ["Asha", "Meera"]:
		return "back on the Mumbai ILS it is the A320 again: %s %s" % [p.aircraft, _names(p)]
	var kept := Leaderboard.read_file(st.path_of(F.id_of(st, "Rohan"), ChallengeScore.SAVE_FILE))
	return "" if kept.has("ils_mumbai_night") else "the old Cessna score is not deleted"


func test_the_mumbai_ils_tile_and_start_belong_to_the_a320() -> String:
	var lm := _open_challenges(_ils_store("ils_tile"))
	var page = lm.pages[0]
	var i := -1
	for k in page._list.size():
		if page._list[k].id == "ils_mumbai_night":
			i = k
	page._select(i)
	var card: LessonCard = page._cards[i]
	if card.chip_text != "1st of 2":  # Asha 700 and Meera 650 in the A320; the Cessna 950 / 880 are not ranked
		return "the rank chip is the A320 board's: '%s'" % card.chip_text
	var labels := card.find_children("*", "Label", true, false).map(func(l): return (l as Label).text)
	if not "·  best 700" in labels or not "★★☆" in labels:
		return "the tile shows the A320 best 700 and two stars, not the Cessna's 950: %s" % [labels]
	if not page._best.text.contains("700 / 1000") or page.pick_of(page._list[i]) != "a320":
		return "the best line is the A320's: '%s' / %s" % [page._best.text, page.pick_of(page._list[i])]
	if page._aircraft._seg.visible or not page._badge.visible or not page._badge.text.contains("A320"):
		return "one aircraft: the badge names the A320 and there is no row"
	if page._aircraft._note.text.contains("A320") or not page._aircraft._note.text.contains("Not yet written for this aircraft"):
		return "the note says the Cessna is not offered: '%s'" % page._aircraft._note.text
	var asked := []
	page.leaderboard_requested.connect(func(id: String, ac: String): asked.append([id, ac]))
	page.open_leaderboard()
	if asked != [["ils_mumbai_night", "a320"]]:
		return "the Leaderboard button opens on the A320: %s" % [asked]
	for c in page.start_requested.get_connections():  # the real handler would load the flight scene
		page.start_requested.disconnect(c.callable)
	var keep: Dictionary = Session.setup.duplicate(true)
	var keep_backup: Dictionary = Session._lesson_backup.duplicate(true)
	Session._lesson_backup = {}
	Session.setup.aircraft = "c172"  # the Free-flight aircraft is the Cessna: the challenge still flies the A320
	page.start()
	var err := "" if Session.setup.aircraft == "a320" and Session.training == "ils_mumbai_night" else "START flies the A320: %s %s" % [Session.setup.aircraft, Session.training]
	Session.end_lesson()
	Session.setup = keep
	Session._lesson_backup = keep_backup
	return err


func test_the_footer_names_the_star_thresholds() -> String:
	var p := _page(_store(), "spot_juhu")
	return "" if p.foot_label.text.contains("3 from %d points, 2 from %d" % [ChallengeScore.STAR3, ChallengeScore.STAR2]) else "footer: %s" % p.foot_label.text


func test_a_pilot_flying_alone_sees_only_their_own_row() -> String:
	var st := F.store("alone", [["Asha", "blue", {"spot_juhu": F.entry(500, "2026-12-01", 1)}]])
	var p := _page(st, "spot_juhu")
	return "" if _names(p) == ["Asha"] and _cells(p.rows[0]).tag == "you" else "one pilot, one row"


func test_a_narrow_page_stacks_and_drops_the_date_column() -> String:
	var wide := _page(_store(), "spot_juhu", "", 1000.0)
	var narrow := _page(_store("narrow"), "spot_juhu", "", 500.0)
	if wide._root.vertical or not narrow._root.vertical:
		return "the list is beside the panel when wide, above it when narrow"
	return "" if _cells(wide.rows[0]).extras.size() == 2 and _cells(narrow.rows[0]).extras.is_empty() else "the narrow rows have no tries / date columns"


## The page in a sheet (as on the start screen): the Tab ring is the shown buttons, each once, then Back.
func test_the_tab_ring_has_every_enabled_button_once_and_back_last() -> String:
	var st := _store()
	var sheet := SheetFrame.new("Leaderboard", "")
	var p := LeaderboardPage.new()
	p.store = st
	p.viewer = F.id_of(st, "Asha")
	p.challenge_id = "spot_juhu"
	sheet.add_page(p)
	add_child(sheet)
	_nodes.append(sheet)
	var flying: Array = p.aircraft_btns.values().filter(func(b): return not (b as Button).disabled)  # spot_juhu: the C172 and the Caravan
	if not p.aircraft_btns["c172"] in flying or p.aircraft_btns["a320"] in flying:
		return "spot_juhu is flown in the light aircraft, not the A320"
	var want: Array = p.challenge_btns.values() + flying + p.view_btns.values() + [sheet.back_btn]
	var first: Control = p.challenge_btns[p.challenge_btns.keys()[0]]
	var seen: Array[Control] = [first]
	var c := first
	for _i in 30:
		c = c.find_next_valid_focus()
		if c == first or seen.has(c):
			break
		seen.append(c)
	if p.aircraft_btns["a320"] in seen:
		return "a disabled aircraft is not in the ring"
	for w in want:
		if not w in seen:
			return "Tab never reaches %s" % [(w as Control).get_class() + str((w as Button).text)]
	return "" if seen.back() == sheet.back_btn and seen.size() == want.size() else "ring of %d, want %d ending on Back" % [seen.size(), want.size()]


# ---- the Challenges page's tiles --------------------------------------------------------------------

func _open_challenges(st: PilotStore) -> LessonMapPage:
	Pilots.use_store(st)
	_was_skip = Session.skip_menu
	Session.skip_menu = false
	var s: Control = load("res://ui/menu/start_screen.tscn").instantiate()
	add_child(s)
	_nodes.append(s)
	_start = s
	s.go("challenges")
	return s.screen("challenges")


func test_the_tiles_show_the_pilots_best_stars_and_rank() -> String:
	var lm := _open_challenges(_store("tiles"))
	var page = lm.pages[0]
	var chips := {}
	for i in page._cards.size():
		chips[str(page._list[i].id)] = (page._cards[i] as LessonCard).chip_text
	if chips != {"xwind_pune": "1st of 2", "ils_mumbai_night": "No scores yet", "spot_juhu": "1st of 4", "short_konkan": "No scores yet", "strip_aamby": "No scores yet", "valley_leh": "No scores yet"}:
		return "rank chips: %s" % [chips]
	var juhu := -1
	for i in page._list.size():
		if page._list[i].id == "spot_juhu":
			juhu = i
	var card: LessonCard = page._cards[juhu]
	var labels := card.find_children("*", "Label", true, false).map(func(l): return (l as Label).text)
	if not "★★★" in labels or not "·  best 912" in labels:
		return "stars and best on the card: %s" % [labels]
	var green := card.find_children("*", "Label", true, false).filter(func(l): return (l as Label).text == "1st of 4")
	return "" if green.size() == 1 and (green[0] as Label).get_theme_color("font_color") == MenuTheme.OK else "1st is green"


func test_the_tile_ranks_belong_to_the_current_pilot() -> String:
	var st := _store("tiles2")
	st.switch_to(F.id_of(st, "Meera"))  # Meera flew spot_juhu (3rd of 4) and not the crosswind
	var page = _open_challenges(st).pages[0]
	var chips := {}
	for i in page._cards.size():
		chips[str(page._list[i].id)] = (page._cards[i] as LessonCard).chip_text
	return "" if chips.spot_juhu == "3rd of 4" and chips.xwind_pune == "2 scores" else "Meera: %s" % [chips]


# ---- the row itself ---------------------------------------------------------------------------------

## A clipped label asks for no width at all, and a row of the card (and the page) showed a chip and no name until the name asked for its own.
func test_a_row_keeps_room_for_the_pilots_name() -> String:
	var r := {"rank": 1, "name": "Asha", "color": "blue", "stars": 2, "score": 700, "you": false}
	var row := LeaderboardRows.row(r, "this run", [], true)
	_nodes.append(row)
	var who := row.get_child(0).get_child(2) as HBoxContainer
	var nm := who.get_child(0) as Label
	var long := LeaderboardRows.row({"rank": 2, "name": "Bartholomew-Alexa", "color": "amber", "stars": 1, "score": 5, "you": false})
	_nodes.append(long)
	var long_nm := (long.get_child(0).get_child(2) as HBoxContainer).get_child(0) as Label
	if nm.get_combined_minimum_size().x < 30.0:
		return "the name asks for its width: %s" % nm.get_combined_minimum_size()
	return "" if long_nm.get_combined_minimum_size().x <= 150.0 else "a long name is capped (and ellipsised): %s" % long_nm.get_combined_minimum_size()


# ---- reaching and leaving it ------------------------------------------------------------------------

func test_the_leaderboard_button_opens_the_sheet_on_the_chosen_challenge_and_back_returns() -> String:
	var lm := _open_challenges(_store("flow"))
	var page = lm.pages[0]
	var s := _start
	page._select(2)  # the spot landing
	page.leaderboard_btn.pressed.emit()
	if s.cur != "leaderboard":
		return "the Leaderboard button shows the sheet (on %s)" % s.cur
	var sheet: SheetFrame = s.screen("leaderboard")
	var board: LeaderboardPage = sheet.pages[0]
	if board.challenge_id != "spot_juhu" or board.aircraft != "c172":
		return "the sheet opens on the chosen challenge and aircraft: %s %s" % [board.challenge_id, board.aircraft]
	sheet.back_btn.pressed.emit()
	if s.cur != "challenges":
		return "Back returns to where it came from (%s)" % s.cur
	s.pilot_flow.open_leaderboard("xwind_pune", "a320")
	var again: LeaderboardPage = s.screen("leaderboard").pages[0]
	return "" if again.challenge_id == "xwind_pune" and again.aircraft == "a320" and s.cur == "leaderboard" else "reopened on the new choice: %s %s" % [again.challenge_id, again.aircraft]
