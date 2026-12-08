extends Node
## The Logbook sheet (ui/menu/logbook_page.gd, logbook_rows.gd). A page over 0, 1, 23 and 40 entries, paging, the outcome words and
## colours, the compact table, the Tab ring, one page read per view. How the page is reached is in test_logbook_links.gd. Scratch
## folders under user://_test_logbook_page/; nothing of the player's is touched.

const ROOT := "user://_test_logbook_page/"

var _page: LogbookPage
var _holder: Control


func teardown() -> void:
	for n in [_page, _holder]:
		if n != null and is_instance_valid(n):
			n.free()
	_page = null
	_holder = null
	PilotLegacy._remove(ROOT.trim_suffix("/"))


func _entry(i: int, outcome := "Landed", extra := {}) -> Dictionary:
	var e := {"d": "2026-12-08T14:%02d" % (i % 60), "ac": "c172", "from": "VAJJ", "to": "VAAH", "air": 1800 + i, "tot": 2400, "ld": 2,
		"o": outcome, "m": "free", "best": 120, "worst": 310}
	e.merge(extra, true)
	return e


## A page over a scratch logbook with `n` entries (entry i has air = 1800 + i, so the order shows).
func _make(n: int, width := 0.0) -> LogbookPage:
	var d := ROOT + "book%d" % n
	PilotLegacy._remove(d)
	DirAccess.make_dir_recursive_absolute(d)
	var lb := Logbook.new(d)
	for i in n:
		lb.append(_entry(i, ["Landed", "Crashed", "Abandoned"][i % 3]))
	_page = LogbookPage.new()
	_page.store = lb
	if width > 0.0:
		_page.size = Vector2(width, 600.0)
	add_child(_page)
	if width > 0.0:
		_page.refresh()
	return _page


func _cell(row: Control, c: int) -> Label:
	return row.get_child(0).get_child(c)


func _key(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = true
	return e


# ---- 0, 1 and 40 entries ---------------------------------------------------------------------------

func test_a_pilot_with_no_flight_sees_the_empty_note_and_no_table() -> String:
	var p := _make(0)
	if not p.empty_box.visible or not p.rows.is_empty() or p._pager.visible or p.stat_values.n.get_parent().visible:
		return "no flights: the note shows, no table, no pager, no totals"
	return "" if p.older_btn.disabled and p.newer_btn.disabled and p.pages == 1 else "one empty page, both buttons off"


func test_one_flight_is_a_heading_and_one_row_with_every_column() -> String:
	var p := _make(1)
	if p.empty_box.visible or p.rows.size() != 2:
		return "a heading row and one flight (rows %d, note %s)" % [p.rows.size(), p.empty_box.visible]
	var want := ["8 Dec 2026  14:00", "Cessna 172S", "VAJJ → VAAH", "0:30", "2", "Landed", ""]
	for c in 7:
		if _cell(p.rows[1], c).text != want[c]:
			return "column %d should read '%s', got '%s'" % [c, want[c], _cell(p.rows[1], c).text]
	if _cell(p.rows[0], 0).text != "Date" or _cell(p.rows[0], 5).text != "Outcome" or _cell(p.rows[0], 6).text != "Notes":
		return "the heading names the columns"
	if p.stat_values.n.text != "1" or p.stat_values.ld.text != "2" or p.stat_values.air.text != "30 min":
		return "totals: %s %s %s" % [p.stat_values.n.text, p.stat_values.ld.text, p.stat_values.air.text]
	return ""


func test_forty_flights_are_paged_eight_at_a_time_newest_first() -> String:
	var p := _make(40)
	if p.pages != 5 or p.rows.size() != 9 or p._range.text != "Flights 1–8 of 40":
		return "5 pages, 8 rows and a heading, '%s' (pages %d, rows %d)" % [p._range.text, p.pages, p.rows.size()]
	if int(p.entries[0].air) != 1839 or int(p.entries[7].air) != 1832:
		return "newest first: the first row is the last flight written (%s)" % p.entries[0].air
	if not p.newer_btn.disabled or p.older_btn.disabled:
		return "on the first page Newer is off and Older is on"
	p.older_btn.pressed.emit()
	if p.page != 1 or int(p.entries[0].air) != 1831 or p._range.text != "Flights 9–16 of 40":
		return "Older shows the next eight: page %d first %s" % [p.page, p.entries[0].air]
	p.older_btn.pressed.emit()
	p.older_btn.pressed.emit()
	p.older_btn.pressed.emit()
	if p.page != 4 or p.entries.size() != 8 or int(p.entries[7].air) != 1800 or p._range.text != "Flights 33–40 of 40" or not p.older_btn.disabled:
		return "the last page ends with the oldest flight: page %d, %d entries, '%s'" % [p.page, p.entries.size(), p._range.text]
	if p.older_btn.focus_mode != Control.FOCUS_NONE or p.newer_btn.disabled:
		return "on the last page Older cannot take the focus and Newer works"
	p.older_btn.pressed.emit()
	return "" if p.page == 4 else "Older on the last page stays on it"


func test_the_last_page_holds_what_is_left() -> String:
	var p := _make(23)
	p.go_to(1)
	p.go_to(1)
	if p.page != 2 or p.entries.size() != 7 or p.rows.size() != 8 or p._range.text != "Flights 17–23 of 23":
		return "23 flights: the third page has 7 (page %d, %d entries, '%s')" % [p.page, p.entries.size(), p._range.text]
	return "" if int(p.entries[6].air) == 1800 else "ends with the oldest"


func test_page_up_and_page_down_turn_the_pages() -> String:
	var p := _make(40)
	p._unhandled_key_input(_key(KEY_PAGEDOWN))
	if p.page != 1:
		return "Page Down goes to older flights"
	p._unhandled_key_input(_key(KEY_PAGEUP))
	return "" if p.page == 0 else "Page Up goes back to newer ones"


# ---- the words, the colours, the compact table ---------------------------------------------------------

func test_each_outcome_is_a_word_with_its_own_colour() -> String:
	var p := _make(3)  # Landed, Crashed, Abandoned
	var words := []
	var cols := []
	for i in 3:
		var l := _cell(p.rows[1 + i], 5)
		words.append(l.text)
		cols.append(l.get_theme_color("font_color"))
	if words != ["Abandoned", "Crashed", "Landed"]:  # newest first
		return "outcome words: %s" % [words]
	if cols[2] != MenuTheme.OK or cols[1] != MenuTheme.BAD or cols[0] != MenuTheme.WARN:
		return "Landed green, Crashed coral, Abandoned amber: %s" % [cols]
	return ""


func test_a_narrow_window_gets_the_compact_table() -> String:
	var wide := _make(5, 1000.0)
	var wide_w: float = _cell(wide.rows[1], 0).custom_minimum_size.x
	var compact := LogbookPage.new()
	compact.store = wide.store
	compact.size = Vector2(540.0, 600.0)
	_holder = compact
	add_child(compact)
	compact.refresh()
	if _cell(compact.rows[0], 4).text != "Ldg" or _cell(compact.rows[1], 0).custom_minimum_size.x >= wide_w:
		return "below %d units wide the table is compact (Ldg, narrower columns)" % LogbookPage.COMPACT_W
	var need := 0.0
	for w in LogbookRows.WIDTHS_COMPACT:
		need += w + 8.0
	return "" if need + 60.0 + 12.0 <= 540.0 else "the compact columns (%d) must fit the 540 units a 200 %% UI scale leaves" % need


func test_challenge_and_lesson_flights_name_what_was_flown() -> String:
	var lb := Logbook.new(ROOT + "notes")
	DirAccess.make_dir_recursive_absolute(ROOT + "notes")
	lb.append(_entry(1, "Landed", {"m": "challenge", "id": "xwind_pune", "sc": 812, "st": 3}))
	lb.append(_entry(2, "Landed", {"m": "lesson", "id": "landing", "st": 2}))
	_page = LogbookPage.new()
	_page.store = lb
	add_child(_page)
	var lesson := _cell(_page.rows[1], 6).text
	var challenge := _cell(_page.rows[2], 6).text
	if not lesson.begins_with("Lesson: ") or not lesson.ends_with("★★"):
		return "a lesson says Lesson, its name and its stars: '%s'" % lesson
	return "" if challenge.begins_with("Challenge: ") and challenge.contains("812") and challenge.ends_with("★★★") else "a challenge says its score and stars: '%s'" % challenge


func test_opening_the_page_reads_one_page_of_the_file_not_all_of_it() -> String:
	var p := _make(40)
	Logbook.jsonl_opens = 0
	p.refresh()
	if Logbook.jsonl_opens > 3:
		return "a view of the page opens the logbook at most 3 times (size check, one page), opened %d" % Logbook.jsonl_opens
	return "" if p.entries.size() == LogbookPage.PER_PAGE and p.rows.size() == LogbookPage.PER_PAGE + 1 else "never more than one page of rows (%d)" % p.rows.size()


# ---- Tab and the focus ----------------------------------------------------------------------------------

## The page inside a sheet frame (as on the start screen); the frame is freed by teardown with the page.
func _in_sheet(p: LogbookPage) -> SheetFrame:
	remove_child(p)
	var sheet := SheetFrame.new("Logbook", "")
	sheet.add_page(p)
	add_child(sheet)
	_page = null
	_holder = sheet
	return sheet


func test_the_tab_ring_is_newer_older_back_and_the_focus_starts_on_older() -> String:
	var p := _make(40)
	var sheet := _in_sheet(p)
	p.older_btn.grab_focus()
	var seen: Array[Control] = [p.older_btn]
	var c: Control = p.older_btn
	for _i in 6:
		c = c.find_next_valid_focus()
		if seen.has(c):
			break
		seen.append(c)
	if not seen.has(sheet.back_btn) or seen.has(p.newer_btn):
		return "on page 1 the ring is Older, Back (Newer is off): %s" % [seen.map(func(x): return x.get_class() + str(x.get("text")))]
	p.older_btn.pressed.emit()
	if not p.newer_btn.focus_mode == Control.FOCUS_ALL or p.newer_btn.find_next_valid_focus() != p.older_btn:
		return "on page 2 Tab goes Newer then Older"
	p._focus_first()
	return "" if get_viewport().gui_get_focus_owner() == p.older_btn else "the focus starts on Older"


func test_on_an_empty_logbook_the_focus_goes_to_the_back_link() -> String:
	var p := _make(0)
	var sheet := _in_sheet(p)
	p._focus_first()
	return "" if get_viewport().gui_get_focus_owner() == sheet.back_btn else "nothing to page: the Back link has the focus"


