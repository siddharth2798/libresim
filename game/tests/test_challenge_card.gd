extends Node
## The challenge result card (training/challenge_card.gd, challenge_card_data.gd, challenge_hud.gd): the words and numbers of a new
## personal best, of a landing that is not a best and of a flight with no score; the leaderboard on the card; the buttons (and that
## there is no way to save or share the card); the layout in a wide and a narrow window. Scratch pilot lists under
## user://_test_leaderboard/; the player's pilots and scores are never touched.

const F := preload("res://tests/leaderboard_fixture.gd")
const J := "spot_juhu"
const ITEMS := [{"label": "Distance from the bar", "value": 4.2, "unit": "m past the bar", "frac": 0.92},
	{"label": "Touchdown on centreline", "value": 0.8, "unit": "m", "frac": 1.0}, {"label": "Touchdown sink rate", "value": 212.0, "unit": "fpm", "frac": 1.0}]

var _nodes: Array[Node] = []


func teardown() -> void:
	for n in _nodes:
		if is_instance_valid(n):
			n.free()
	_nodes.clear()
	Pilots.reset_store()
	F.cleanup()


## A pilot list where Asha (the current pilot) is first of four with 912 (history 640, 720, 701, 848, 912).
func _store() -> PilotStore:
	var asha := F.entry(912, "2026-12-08", 5, [[640, "2026-12-01 10:00:00"], [720, "2026-12-02 10:00:00"], [701, "2026-12-03 10:00:00"], [848, "2026-12-04 10:00:00"], [912, "2026-12-08 10:00:00"]])
	var st := F.store("card", [["Asha", "blue", {J: asha}], ["Rohan", "amber", {J: F.entry(861, "2026-12-06", 3)}], ["Meera", "green", {J: F.entry(604, "2026-12-02", 2)}],
		["Kiran", "pink", {J: F.entry(377, "2026-12-01", 1)}]])
	return st


func _score(st: PilotStore, total: int, new_best: bool, extra := {}) -> Dictionary:
	var asha := F.id_of(st, "Asha")
	var bests: Dictionary = Leaderboard.read_file(st.path_of(asha, ChallengeScore.SAVE_FILE))
	var s := {"total": total, "stars": ChallengeScore.stars_for(total), "items": ITEMS, "time": 187.0, "best": 912 if not new_best else total,
		"new_best": new_best, "prev_best": 848 if new_best else 912, "attempts": 5, "bests": bests, "same_weather": false}
	s.merge(extra, true)
	return s


func _data(total := 912, new_best := true, extra := {}) -> Dictionary:
	var st := _store()
	return ChallengeCardData.build(ChallengeCatalog.find(J), _score(st, total, new_best, extra), "c172", st, F.id_of(st, "Asha"))


func _card(d: Dictionary, window := Vector2(1280, 720)) -> ChallengeCard:
	var c := ChallengeCard.new()
	c.window_units = window
	add_child(c)
	_nodes.append(c)
	c.show_complete(d)
	return c


func _texts(n: Node) -> Array:
	return n.find_children("*", "Label", true, false).map(func(l): return (l as Label).text)


## The buttons of the card (not the "Why this score?" header of the dropdown, which has its own test).
func _buttons(n: Node) -> Array:
	return n.find_children("*", "Button", true, false).map(func(b): return (b as Button).text).filter(func(t): return t != "Why this score?")


# ---- the data --------------------------------------------------------------------------------------

func test_a_new_best_reads_new_personal_best_with_the_gap_to_the_last_best() -> String:
	var d := _data()
	if d.kind != "best" or d.note != "New personal best, 64 points above your last best.":
		return "kind %s, note '%s'" % [d.kind, d.note]
	if d.chart != [640, 720, 701, 848, 912] or d.standing_text != "1st of 4" or d.gap != "You are 51 points ahead of Rohan.":
		return "chart %s, rank '%s', gap '%s'" % [d.chart, d.standing_text, d.gap]
	if not str(d.sub).begins_with("Cessna 172S") or not str(d.sub).contains("3:07 flown") or not str(d.sub).ends_with("Asha"):
		return "the line under the title: '%s'" % d.sub
	return "" if ChallengeCardData.new_best_text(700, 0) == "New personal best: your first score on this challenge." else "a first score has no last best to beat"


const CUTS := [{"reason": "Not stable by 500 ft: sinking faster than 1,000 ft a minute. This is a go-around.", "tip": "Hold 700 ft a minute.", "severity": "moderate", "points": 150},
	{"reason": "You left the runway during the roll-out.", "tip": "Keep straight with the rudder.", "severity": "major", "points": 240}]


func test_a_landing_that_is_not_a_best_has_only_the_score_and_the_why_data() -> String:
	var items := [ITEMS[1], {"label": "Distance from the bar", "value": 31.0, "unit": "m past the bar", "frac": 0.41, "good": [-3.0, 6.0]},
		{"label": "Touchdown sink rate", "value": NAN, "unit": "fpm", "frac": 0.0, "good": [0.0, 250.0]}]
	var d := _data(701, false, {"items": items, "deductions": CUTS, "go_arounds": 1})
	if d.kind != "landed" or d.note != "" or d.has("weakest"):
		return "kind %s, note '%s': no 'points below your best' and no weakest part any more" % [d.kind, d.note]
	if d.standing_text != "1st of 4" or d.stars != 2 or d.deductions.size() != 2 or d.go_arounds != 1:
		return "701 is two stars and the deductions come along: '%s' %d %s" % [d.standing_text, d.stars, d.deductions]
	var parts: Array = d["items"]
	if parts[1].value_text != "31 m" or parts[1].target != "aim -3 to 6 m" or not parts[1].reached:
		return "a part says the value flown and what to aim for: %s" % [parts[1]]
	if parts[2].reached or ChallengeCardWhy.detail(parts[2]) != "not reached" or parts[2].value_text != "-":
		return "a part that never happened says so: %s" % [parts[2]]
	var t := ChallengeCardData.target_text
	return "" if t.call([-2.5, 2.5], "m") == "aim within 2.5 m" and t.call([0.0, 250.0], "fpm") == "aim up to 250 fpm" and t.call([150.0, 400.0], "m") == "aim 150 to 400 m" \
			else "target texts: %s %s %s" % [t.call([-2.5, 2.5], "m"), t.call([0.0, 250.0], "fpm"), t.call([150.0, 400.0], "m")]


func test_the_leaderboard_on_the_card_shows_the_top_five_and_the_viewer() -> String:
	var rows := []  # more pilots than the game allows, so the cut is tested on its own
	for i in 7:
		rows.append({"pilot": "p%d" % i, "name": "P%d" % i, "rank": i + 1, "you": i == 6})
	var top := ChallengeCardData._top(rows, "p6")
	if top.size() != 5 or top[4].pilot != "p6" or top[4].rank != 7 or top[3].name != "P3":
		return "the top four and then the viewer, with their true rank: %s" % [top.map(func(r): return "%s %d" % [r.name, r.rank])]
	if ChallengeCardData._top(rows, "p2").map(func(r): return r.pilot) != ["p0", "p1", "p2", "p3", "p4"]:
		return "a viewer inside the top five keeps the plain top five"
	var st := _store()  # four pilots, all on the card
	var kiran := F.id_of(st, "Kiran")
	var own := Leaderboard.read_file(st.path_of(kiran, ChallengeScore.SAVE_FILE))  # the bests of the viewer, as save_best() reports them
	var d := ChallengeCardData.build(ChallengeCatalog.find(J), _score(st, 377, true, {"bests": own}), "c172", st, kiran)
	return "" if d.rows.size() == 4 and d.standing_text == "4th of 4" and d.gap == "You are 227 points behind Meera." else "Kiran: %s '%s' '%s'" % [d.rows.size(), d.standing_text, d.gap]


# ---- the card ---------------------------------------------------------------------------------------

func test_a_new_best_card_has_the_score_the_bars_the_chart_and_the_leaderboard() -> String:
	var c := _card(_data())
	var t := _texts(c)
	for w in ["CHALLENGE COMPLETE", "Spot landing at Juhu", "912", "/ 1000", "Distance from the bar", "92 %", "4.2 m", "Your attempts on this challenge", "640", "848",
			"Leaderboard", "Cessna 172S  ·  best per pilot", "Rohan", "Kiran", "this run", "You are 51 points ahead of Rohan."]:
		if not w in t:
			return "'%s' missing from the card: %s" % [w, t]
	if c.state != "best" or c.body.vertical or c.right == null:
		return "a new best is two columns in a 1280 window"
	var rows := c.find_children("*", "PanelContainer", true, false).filter(func(p): return p.get_child_count() == 1 and p.get_child(0) is HBoxContainer and p.get_child(0).get_child_count() >= 5)
	return "" if rows.size() == 4 else "four leaderboard rows (%d)" % rows.size()


func test_the_buttons_are_try_again_full_leaderboard_and_menu_and_nothing_saves_the_card() -> String:
	var c := _card(_data())
	var b := _buttons(c)
	if b != ["Try again", "Full leaderboard", "Menu"]:
		return "the buttons of a new best: %s" % [b]
	var got := {"retry": 0, "board": 0, "menu": 0}
	c.retry.connect(func(): got.retry += 1)
	c.leaderboard.connect(func(): got.board += 1)
	c.to_menu.connect(func(): got.menu += 1)
	for btn in c.buttons:
		btn.pressed.emit()
	if got.retry != 1 or got.board != 1 or got.menu != 1:
		return "each button emits its signal once: %s" % [got]
	var landed := _card(_data(701, false))
	if _buttons(landed) != ["Try again", "Menu"]:
		return "landed, not a best: %s" % [_buttons(landed)]
	for card in [c, landed]:
		for text in _buttons(card) + _texts(card):
			for banned in ["save", "share", "export", "copy", "picture", "image", "screenshot"]:
				if str(text).to_lower().contains(banned):
					return "the card cannot be saved, shared or exported: '%s'" % text
	return ""


func test_a_landing_that_is_not_a_best_card_is_the_score_the_stars_and_the_closed_dropdown() -> String:
	var items := [ITEMS[1], {"label": "Distance from the bar", "value": 31.0, "unit": "m past the bar", "frac": 0.41}]
	var c := _card(_data(701, false, {"items": items, "deductions": CUTS}))
	var t := _texts(c)
	for w in ["Spot landing at Juhu", "701", "/ 1000"]:
		if not w in t:
			return "'%s' missing: %s" % [w, t]
	if c.why == null or c.why.header.text != "Why this score?":
		return "the dropdown header says 'Why this score?'"
	for gone in ["LANDED, NOT A BEST", "Rank stays 1st of 4."]:
		if gone in t:
			return "'%s' is not on the card any more" % gone
	if t.any(func(x): return str(x).contains("points below your best") or str(x).contains("Weakest part") or str(x).contains("Part marks") or str(x).contains("deductions")):
		return "no 'points below', weakest part or part marks summary line under the score: %s" % [t]
	return "" if c.state == "landed" and c.right == null and not "Leaderboard" in t else "a card for a landing that is not a best has no leaderboard column"


## The dropdown is closed when the card appears, opens on a press, and lists each deduction (points and tip) before the part marks.
func test_the_why_dropdown_is_closed_opens_and_lists_deductions_then_part_marks() -> String:
	for d in [_data(701, false, {"deductions": CUTS}), _data(912, true, {"deductions": CUTS})]:
		var c := _card(d)
		var w := c.why as ChallengeCardWhy
		if w == null or w.open or w.body.get_parent().visible:
			return "%s card: the dropdown starts closed" % c.state
		w.header.pressed.emit()
		if not w.open or not w.body.get_parent().visible:
			return "%s card: a press opens it" % c.state
		var t := _texts(w)
		for s in ["DEDUCTIONS", "−150", "−240", "Hold 700 ft a minute.", "You left the runway during the roll-out.", "PART MARKS", "Distance from the bar", "92 %"]:
			if not s in t:
				return "'%s' missing from the dropdown: %s" % [s, t]
		if t.find("−150") > t.find("PART MARKS"):
			return "the deductions come before the part marks"
		w.header.pressed.emit()
		if w.open or w.body.get_parent().visible:
			return "a second press closes it"
	var clean := _card(_data(912, true))
	return "" if "None: nothing was broken on the way." in _texts(clean.why) else "a clean landing says there were no deductions"


func test_not_completed_has_no_score_the_steps_and_the_reason() -> String:
	var ch := ChallengeCatalog.find(J)
	var run := TrainingLogic.new_run(ch)
	run.step = 1
	var info := TrainingLogic.abort(run, "You touched down 58 m past the bar and went around.", "")
	info["time"] = 95.0
	var c := ChallengeCard.new()
	c.window_units = Vector2(1280, 720)
	add_child(c)
	_nodes.append(c)
	c.show_incomplete(str(ch.title), info)
	var t := _texts(c)
	for w in ["NOT COMPLETED", "No score", "✓  " + str(ch.steps[0].title), "✗  " + str(ch.steps[1].title) + "   (not completed)", "○  " + str(ch.steps[2].title) + "   (not reached)", "You touched down 58 m past the bar and went around."]:
		if not w in t:
			return "'%s' missing: %s" % [w, t]
	return "" if _buttons(c) == ["Try again", "Menu"] and c.state == "incomplete" else "Try again and Menu: %s" % [_buttons(c)]


func test_the_crash_report_says_no_score_and_that_it_goes_in_the_logbook() -> String:
	var ch := ChallengeCatalog.find(J)
	var hud := ChallengeHud.new()
	add_child(hud)
	_nodes.append(hud)
	hud.setup(ch, "off")
	var info := TrainingLogic.abort(TrainingLogic.new_run(ch), "You crashed during step {n}, {step}.", "")
	info["time"] = 12.0
	hud.show_ended(info)
	var t := _texts(hud)
	if not "CRASHED" in t or not "No score" in t or not t.any(func(x): return str(x).contains("does not count for the leaderboard, but it goes in your logbook")):
		return "a crash: No score, not on the leaderboard, in the logbook: %s" % [t]
	return ""


func test_the_same_weather_line_is_there_only_when_the_weather_repeats() -> String:
	for kind in [true, false]:
		for state in [[912, true], [701, false]]:
			var c := _card(_data(state[0], state[1], {"same_weather": kind}))
			var has := "Same wind and gusts every attempt." in _texts(c)
			if has != kind:
				return "same_weather %s, %s card: the line is %s" % [kind, c.state, "shown" if has else "missing"]
	return ""


func test_the_card_fits_a_narrow_window_by_stacking_and_scrolling() -> String:
	var small := Vector2(640, 360)  # 1280 x 720 at UI scale 200 %
	var c := _card(_data(), small)
	if not c.body.vertical or c.right.custom_minimum_size.x != 0.0:
		return "narrow: one column"
	c._place()
	if c._scroll.size.y > small.y - 2.0 * ChallengeCard.MARGIN_Y + 0.1 or c._scroll.size.x > small.x or c._scroll.position.x < 0.0 or c._scroll.position.y < 0.0:
		return "the card stays inside the window and scrolls: %s at %s" % [c._scroll.size, c._scroll.position]
	var wide := _card(_data(), Vector2(1920, 1080))
	wide._place()
	return "" if not wide.body.vertical and wide._scroll.size.x <= ChallengeCard.WIDE_CARD_W and wide.right.custom_minimum_size.x >= 320.0 else "wide: two columns, the card no wider than %d" % ChallengeCard.WIDE_CARD_W


# ---- the leaderboard from the card -----------------------------------------------------------------

func test_full_leaderboard_opens_the_page_over_the_card_and_back_closes_it() -> String:
	var st := _store()
	Pilots.use_store(st)
	var ch := ChallengeCatalog.find(J)
	var hud := ChallengeHud.new()
	add_child(hud)
	_nodes.append(hud)
	hud.setup(ch, "off")
	hud.show_score(_score(st, 912, true))
	var card := hud._result as ChallengeCard
	card.buttons[1].pressed.emit()
	var ov := hud.get_node_or_null("LeaderboardOverlay") as LeaderboardOverlay
	if ov == null:
		return "Full leaderboard opens the page"
	var page: LeaderboardPage = ov.pages[0]
	if page.challenge_id != J or page.aircraft != "c172" or page.rows.size() != 4:
		return "the page is on this challenge and aircraft: %s %s %d rows" % [page.challenge_id, page.aircraft, page.rows.size()]
	card.buttons[1].pressed.emit()
	if hud.get_children().filter(func(c): return c is LeaderboardOverlay).size() != 1:
		return "a second press does not open a second page"
	var closed := [0]
	ov.closed.connect(func(): closed[0] += 1)
	ov.back_btn.pressed.emit()
	return "" if closed[0] == 1 and is_instance_valid(hud._result) and hud._result == card else "Back closes the page and the card is still there"
