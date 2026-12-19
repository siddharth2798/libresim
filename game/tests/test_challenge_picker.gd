extends Node
## The aircraft choice on the Challenges page (ui/menu/challenges_page.gd, challenge_aircraft_row.gd): a fake challenge written for
## two aircraft (the Cessna and the A320, on a synthetic runway, tests/test_challenge_fit.gd) and a fake Cessna-only one.
## Built headless: structure and behaviour (the look is checked with tests/debug_challenge_picker.tscn).

const Fit := preload("res://tests/test_challenge_fit.gd")
const BESTS := "user://_test_challenge_picker_bests.json"

var _keep_setup := {}
var _keep_backup := {}
var _keep_runways: Array = []
var _fake := {}
var _screen: Control


## Put the fake challenge (candidates `aircraft`, a `length` m runway) in the catalog and open the start screen on the Challenges page.
func _open(aircraft: Array, length: float, free_aircraft := "c172") -> Control:
	ChallengeCatalog.load_all()  # resolved against the real runways, before they are swapped for the synthetic one
	_keep_setup = Session.setup.duplicate(true)
	_keep_backup = Session._lesson_backup.duplicate(true)
	Session._lesson_backup = {}
	Session.setup.aircraft = free_aircraft
	_keep_runways = SetupChecks._runways
	SetupChecks._runways = Fit.rw("ZZZZ", length, 45.0, 10.0)
	_fake = Fit.fake("ZZZZ", aircraft)
	ChallengeCatalog.load_all().append(_fake)
	Session.skip_menu = false
	_screen = load("res://ui/menu/start_screen.tscn").instantiate()
	add_child(_screen)
	_screen.go("challenges")
	var page: Control = _screen.screen("challenges").pages[0]
	for c in page.start_requested.get_connections():  # the real handler would load the flight scene
		page.start_requested.disconnect(c.callable)
	page._select(page._list.size() - 1)
	return page


func _close() -> void:
	_screen.free()
	ChallengeCatalog.load_all().erase(_fake)
	SetupChecks._runways = _keep_runways
	Session.end_lesson()
	Session.setup = _keep_setup
	Session._lesson_backup = _keep_backup


func test_the_picker_greys_an_aircraft_that_does_not_fit_and_says_why() -> String:
	var page := _open(["c172", "a320"], 1196.0)
	var row: ChallengeAircraftRow = page._aircraft
	var err := ""
	if not row._seg.visible or page._badge.visible:
		err = "two candidates: the row replaces the badge"
	elif row.button_of("c172") == null or row.button_of("c172").disabled or not row.button_of("c172").button_pressed:
		err = "the Cessna fits: selectable and lit (the Free-flight aircraft)"
	elif row.button_of("a320") == null or not row.button_of("a320").disabled:
		err = "the A320 needs more than 1,196 m: greyed"
	elif not row._note.visible or not row._note.text.begins_with("Runway 1,196 m: the A320-family needs about "):
		err = "the reason is on screen under the row: '%s'" % row._note.text
	elif not row.button_of("a320").tooltip_text.contains("needs about"):
		err = "and in the tooltip"
	elif page.summary().find("Cessna 172S") < 0:
		err = "the bar names the aircraft: %s" % page.summary()
	if err == "":
		var free: Dictionary = Session.setup.duplicate(true)
		page.start()
		if Session.setup.aircraft != "c172" or Session.training != "fake_multi":
			err = "START flies the lit aircraft (%s, %s)" % [Session.setup.aircraft, Session.training]
		Session.end_lesson()
		if err == "" and Session.setup != free:
			err = "the Free-flight setup is unchanged after the challenge"
	_close()
	return err


func test_the_free_flight_aircraft_is_the_default_when_it_fits_and_the_pick_starts_that_aircraft() -> String:
	var page := _open(["c172", "a320"], 4000.0, "a320")
	var row: ChallengeAircraftRow = page._aircraft
	var err := ""
	if row.chosen() != "a320" or row.button_of("a320").disabled:
		err = "Free-flight aircraft A320 fits 4,000 m: the default (lit '%s')" % row.chosen()
	else:
		var before := row.button_of("c172")
		before.pressed.emit()
		if row.button_of("c172") != before:
			err = "the segments are not rebuilt inside the press that lit one (a locked object cannot be freed)"
		elif page.pick_of(_fake) != "c172" or row.chosen() != "c172":
			err = "lighting the Cessna picks it: %s / %s" % [page.pick_of(_fake), row.chosen()]
		else:
			page.start()
			if Session.setup.aircraft != "c172" or Session._lesson_backup.get("aircraft") != "a320":
				err = "the Cessna flies it, the Free-flight A320 is kept for the way back (%s, %s)" % [Session.setup.aircraft, Session._lesson_backup.get("aircraft")]
			Session.end_lesson()
			row.button_of("a320").pressed.emit()
			page.start()
			if err == "" and (Session.setup.aircraft != "a320" or Session.training != "fake_multi"):
				err = "the A320 flies it when lit: %s" % Session.setup.aircraft
			Session.end_lesson()
			if err == "" and Session.setup.aircraft != "a320":
				err = "Free-flight setup unchanged: %s" % Session.setup.aircraft
	_close()
	return err


func test_a_single_candidate_challenge_shows_a_badge_and_why_the_others_are_not_offered() -> String:
	var page := _open(["c172"], 4000.0)  # a runway the A320 fits, but the challenge is not written for it
	var err := ""
	if page._aircraft._seg.visible or not page._badge.visible or page._badge.text.find("CESSNA") < 0:
		err = "one candidate: the plain badge, no row"
	elif not page._aircraft._note.text.begins_with("Other aircraft are not offered:\nA320-family: Not yet written for this aircraft"):  # other installed aircraft follow
		err = "the A320 that would fit says it is not written for this challenge: '%s'" % page._aircraft._note.text
	_close()
	return err


func test_a_single_candidate_challenge_on_a_short_runway_gives_the_length_as_the_reason() -> String:
	var page := _open(["c172"], 900.0)
	var note: String = page._aircraft._note.text
	var err := "" if note.contains("\nRunway 900 m: the A320-family needs about ") else "a short runway is the reason, not 'not yet written': '%s'" % note
	_close()
	return err


func test_the_a320_is_offered_on_exactly_pune_mumbai_and_the_light_aamby_strip() -> String:
	var ids := []
	for c in ChallengeCatalog.load_all():
		if "a320" in ChallengeFit.eligible(c):
			ids.append(str(c.id))
	ids.sort()
	if ids != ["ils_mumbai_night", "strip_aamby", "valley_leh", "xwind_pune"]:
		return "the A320 may fly exactly xwind_pune, ils_mumbai_night, strip_aamby and valley_leh, the fit check says %s" % [ids]
	var via_catalog: Array = ChallengeCatalog.for_aircraft("a320").map(func(c): return str(c.id))
	via_catalog.sort()
	if via_catalog != ids:
		return "ChallengeCatalog.for_aircraft agrees: %s" % [via_catalog]
	for id in ["short_konkan", "spot_juhu"]:  # written for the light aircraft alone (the Cessna 172 and the Caravan)
		var c := ChallengeCatalog.find(id)
		if ChallengeFit.candidates(c) != ["c172", "c208"] or ChallengeFit.check(c, "a320").ok:
			return "%s stays a light-aircraft challenge: %s" % [id, ChallengeFit.check(c, "a320").reasons]
	return ""


func test_the_caravan_is_offered_on_the_strips_the_crosswind_and_the_spot_landing() -> String:
	var ids := []
	for c in ChallengeCatalog.load_all():
		if "c208" in ChallengeFit.eligible(c):
			ids.append(str(c.id))
	ids.sort()
	if ids != ["short_konkan", "spot_juhu", "strip_aamby", "valley_leh", "xwind_pune"]:
		return "the Caravan flies the short strips, the crosswind, the spot landing and Leh (not the A320's night ILS): %s" % [ids]
	for id in ids:  # its own numbers: the stop line and the approach speed come from its performance block, not the Cessna's
		var mine := ChallengeCatalog.find(id, "c208")
		var cessna := ChallengeCatalog.find(id, "c172")
		if mine.is_empty() or (id in ["short_konkan", "strip_aamby"] and float(mine.get("stop_m", 0)) <= float(cessna.get("stop_m", 0))):
			return "%s: the Caravan's stop line must be its own, further than the Cessna's (aircraft.json performance)" % id
		if absf(float(mine.setup.get("air_ft", 0.0)) - float(cessna.setup.get("air_ft", -1.0))) > 1.0:
			return "%s: the Caravan starts where the challenge says (%s ft), not at its own default air start" % [id, cessna.setup.get("air_ft")]
		if float(mine.setup.get("fuel_gal", 0.0)) < 50.0:
			return "%s: the Caravan carries its own fuel load, not the Cessna's 17 gal" % id
	return ""


func test_the_page_shows_and_starts_the_variant_of_the_lit_aircraft() -> String:
	var page := _open(["c172"], 4000.0)
	var i := -1
	for k in page._list.size():
		if page._list[k].id == "xwind_pune":
			i = k
	page._select(i)
	var row: ChallengeAircraftRow = page._aircraft
	var err := ""
	if not row._seg.visible or row.button_of("a320") == null or row.button_of("a320").disabled:
		err = "Pune offers the A320 in the row"
	elif int(page._wind.info.wind_kt) != 15 or not page._score.goal_line.text.contains("sideways drift"):
		err = "with the Cessna lit the Cessna's wind and goal show: %s kt / '%s'" % [page._wind.info.wind_kt, page._score.goal_line.text]
	else:
		row.button_of("a320").pressed.emit()
		if int(page._wind.info.wind_kt) != 22 or not page._score.goal_line.text.contains("3°") or page.summary().find("A320") < 0:
			err = "the A320 lit: its own wind, goal and bar line: %s kt / '%s' / '%s'" % [page._wind.info.wind_kt, page._score.goal_line.text, page.summary()]
		else:
			page.start()
			if Session.setup.aircraft != "a320" or Session.setup.fuel_gal != 4500.0 or Session.setup.air_nm != 5.0 or int(Session.setup.wind_kt) != 22:
				err = "START flies the A320 variant with its own payload, air start and wind: %s" % [Session.setup]
			Session.end_lesson()
	_close()
	return err


func test_the_page_shows_the_best_of_the_chosen_aircraft() -> String:
	var keep_path := ChallengeScore.save_path
	var keep_i := Session.interactive_override
	ChallengeScore.save_path = BESTS
	DirAccess.remove_absolute(ProjectSettings.globalize_path(BESTS))
	Session.interactive_override = 1
	var page := _open(["c172", "a320"], 4000.0)
	ChallengeScore.save_best("fake_multi", 640, 2, "a320")
	page._boards = Leaderboard.load_all(Pilots.store)  # the page reads every pilot's scores when it is shown (leaderboard.gd)
	page._refresh_bests()
	var err := ""
	if page._best.text != "Not flown yet":
		err = "the Cessna has no best yet: '%s'" % page._best.text
	else:
		page._aircraft.button_of("a320").pressed.emit()
		if page._best.text.find("640 / 1000") < 0:
			err = "the A320's own best: '%s'" % page._best.text
		elif page._cards[page._cards.size() - 1]._stars.text != PageStyles.stars_text(2):
			err = "the card shows the lit aircraft's stars: '%s'" % page._cards[page._cards.size() - 1]._stars.text
	_close()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(BESTS))
	ChallengeScore.save_path = keep_path
	Session.interactive_override = keep_i
	return err


## Option A, "briefing at a glance", on the real catalog and runways: the wind card's numbers are the sim's own for the lit
## aircraft (the Pune crosswind: Cessna 15 kt gusting 20 against its 15 kt limit, A320 22 gusting 28 against 33), the tiles,
## the numbered score list, a neutral best chip, and no Goal / Where you start / Scored on / summary paragraphs.
func test_the_briefing_shows_the_lit_aircrafts_wind_and_score_list() -> String:
	var keep: Dictionary = Session.setup.duplicate(true)
	var was_skip := Session.skip_menu
	Session.skip_menu = false
	var s: Control = load("res://ui/menu/start_screen.tscn").instantiate()
	add_child(s)
	s.go("challenges")
	var page: Control = s.screen("challenges").pages[0]
	var i: int = page._list.map(func(c): return c.id).find("xwind_pune")
	page._select(i)
	var err := ""
	var want := {"c172": [15.0, 20.0, "Cessna 172S", 15], "a320": [22.0, 28.0, "A320", 33]}
	for ac in want:
		page._pick(ac)
		var w: Dictionary = page._wind.info
		var x: Array = want[ac]
		if err == "" and (w.what != "Crosswind from the right" or w.kt != x[0] or w.gust != x[1]):
			err = "%s: crosswind from the right %d kt gusting %d, got %s %s / %s" % [ac, x[0], x[1], w.what, w.kt, w.gust]
		elif err == "" and (not page._wind.tick_shown() or not w.caption.contains(x[2]) or not w.caption.ends_with(", %d kt" % x[3])):
			err = "%s: the red tick and its caption at the %d kt limit: '%s'" % [ac, x[3], w.caption]
		elif err == "" and page._score.items() != ChallengeBrief.score_items(ChallengeCatalog.find("xwind_pune", ac)):
			err = "%s: the score list is that aircraft's grade labels: %s" % [ac, page._score.items()]
	var texts := _texts(page)
	if err == "" and (page._sub.text != "Runway 28  ·  hot afternoon" or page._minutes.text != "5 min"):
		err = "the sub line and minutes chip (A320): '%s' / '%s'" % [page._sub.text, page._minutes.text]
	elif err == "" and page._tiles.map(func(l): return l.text) != ["Clear", "15:00", "5 nm final"]:
		err = "Sky, Time, Start tiles: %s" % [page._tiles.map(func(l): return l.text)]
	elif err == "" and (texts.has("GOAL") or texts.has("WHERE YOU START") or texts.has("SCORED ON") or not texts.has("TO SCORE WELL")):
		err = "no Goal / Where you start / Scored on paragraphs, one To score well list: %s" % [texts]
	elif err == "" and texts.has(str(page.shown(page._list[i]).summary)):
		err = "the summary paragraph is no longer shown"
	elif err == "" and (page._best.has_theme_color_override("font_color") or not (page._best.text == "Not flown yet" or page._best.text.begins_with("Your best: "))):
		err = "the best is a neutral chip: '%s'" % page._best.text
	s.free()
	Session.skip_menu = was_skip
	Session.end_lesson()
	Session.setup = keep
	return err


## Every Label on screen under `n`.
func _texts(n: Node) -> Array:
	var out := []
	if n is CanvasItem and not (n as CanvasItem).visible:
		return out
	if n is Label and (n as Label).text != "":
		out.append((n as Label).text)
	for c in n.get_children():
		out.append_array(_texts(c))
	return out


## The briefing's wind card (challenge_wind_card.gd) for other winds and an aircraft that states no crosswind limit (no tick,
## no caption), and ChallengeBrief's goal line (the first sentence), time words and start texts.
func test_wind_card_words_limit_tick_and_goal_line() -> String:
	var card := ChallengeWindCard.new()
	add_child(card)
	var f := {"headwind_kt": 2.0, "xwind_kt": 6.0, "gust_xwind_kt": 6.0, "wind_side": "left", "wind_kt": 6.3, "runway_hdg": 80.0, "wind_dir_deg": 20.0}
	card.show_wind(f, ChallengeWindCard.limit_of(AircraftDef.new()), "Nothing")
	var err := ""
	if card.tick_shown() or card._caption.visible or card.info.what != "Crosswind from the left" or card.info.gust != 0.0:
		err = "no limit in aircraft.json: no tick, no caption; a steady left crosswind has no gust: %s" % [card.info]
	var head := ChallengeWindCard.info_of({"headwind_kt": 8.0, "xwind_kt": 0.0, "wind_kt": 8.0, "gust_kt": 12.0}, 15.0, "C")
	if err == "" and (head.what != "Headwind" or head.kt != 8.0 or head.gust != 12.0):
		err = "a wind down the runway is a headwind with its gust: %s" % [head]
	elif err == "" and ChallengeWindCard.info_of({"headwind_kt": -7.0, "wind_kt": 7.0}, 15.0, "C").what != "Tailwind":
		err = "a wind from behind is a tailwind"
	elif err == "" and ChallengeWindCard.info_of({}, 15.0, "C").what != "Calm":
		err = "no wind is calm"
	var g := ChallengeBrief.goal_line({"goal": "Touch down in the first 300 m and stop before the red line, 1,050 m in. The air is thin."})
	if err == "" and g != "Touch down in the first 300 m and stop before the red line, 1,050 m in.":
		err = "the goal line is the goal's first sentence: '%s'" % g
	elif err == "" and (ChallengeBrief.time_word(21.5) != "night" or ChallengeBrief.time_word(7.5) != "morning" or ChallengeBrief.start_text({"start": "stand"}) != "At a stand"):
		err = "time words and start texts"
	elif err == "" and (ChallengeBrief.best_text({}) != "Not flown yet" or ChallengeBrief.best_text({"best": 640, "attempts": 2}) != "Your best: 640 / 1000  (2 attempts)"):
		err = "the best chip's texts"
	card.free()
	return err
