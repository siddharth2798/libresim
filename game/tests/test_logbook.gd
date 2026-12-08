extends Node
## The pilot's logbook files (core/logbook.gd, logbook_totals.gd, logbook_entry.gd; docs/USAGE.md "Logbook"): the line format and its
## size, append-only writing, the totals cache and its rebuild, a damaged last line, paging backward through a long file, one
## logbook per pilot, and that the pilot tiles read the cache only. The rules of what is logged and the outcome words are in
## test_logbook_rules.gd, the page in test_logbook_page.gd. Scratch folders under user://_test_logbook/; the player's files are untouched.

const ROOT := "user://_test_logbook/"
const PILOTS := "user://_test_logbook_pilots/"


func teardown() -> void:
	Pilots.reset_store()
	PilotLegacy._remove(ROOT.trim_suffix("/"))
	PilotLegacy._remove(PILOTS.trim_suffix("/"))


func _dir(name: String) -> String:
	var d := ROOT + name
	PilotLegacy._remove(d)
	DirAccess.make_dir_recursive_absolute(d)
	return d


func _entry(i := 0, outcome := "Landed", extra := {}) -> Dictionary:
	var e := {"d": "2026-12-08T14:%02d" % (i % 60), "ac": "c172", "from": "VAJJ", "to": "VAAH", "air": 1800 + i, "tot": 2400, "ld": 2,
		"o": outcome, "m": "free", "best": 120, "worst": 310}
	e.merge(extra, true)
	return e


func _bytes(path: String) -> PackedByteArray:
	return FileAccess.get_file_as_bytes(path)


# ---- the line ---------------------------------------------------------------------------------------

func test_a_logbook_line_is_one_compact_json_object_of_about_150_bytes() -> String:
	var tr := LogbookTracker.new()
	tr.total_s = 2400.0
	tr.air_s = 1830.0
	tr.landings = 2
	tr.sinks = [120, 310]
	tr.on_ground = true
	var e := LogbookEntry.build(tr, {"date": "2026-12-08T14:05", "aircraft": "c172", "from": "VAJJ", "to": "VAAH", "mode": "free"})
	var line := JSON.stringify(e, "", false)
	if "\n" in line or line.length() < 120 or line.length() > 260:
		return "a free flight is one line of about 150 bytes, got %d: %s" % [line.length(), line]
	for k in ["d", "ac", "from", "to", "air", "tot", "ld", "o", "m", "best", "worst"]:
		if not e.has(k):
			return "the line should carry '%s': %s" % [k, line]
	if e.o != "Landed" or e.best != 120 or e.worst != 310 or e.air != 1830 or e.tot != 2400:
		return "values: %s" % line
	var c := LogbookEntry.build(tr, {"date": "2026-12-08T14:05", "aircraft": "a320", "from": "VABB", "to": "VAOZ", "mode": "challenge", "id": "xwind_pune", "score": 812, "stars": 3})
	var cl := JSON.stringify(c, "", false)
	if cl.length() > 280 or c.id != "xwind_pune" or c.sc != 812 or c.st != 3 or c.m != "challenge":
		return "a challenge line keeps its id, score and stars and stays short: %s" % cl
	return ""


# ---- append-only and the totals ---------------------------------------------------------------------

func test_appending_adds_a_line_and_never_touches_the_earlier_ones() -> String:
	var lb := Logbook.new(_dir("append"))
	lb.append(_entry(1))
	lb.append(_entry(2, "Crashed"))
	var before := _bytes(lb.log_path())
	lb.append(_entry(3, "Abandoned"))
	var after := _bytes(lb.log_path())
	if after.size() <= before.size() or after.slice(0, before.size()) != before:
		return "the first two lines must be byte for byte the same after the third was added"
	var lines := after.get_string_from_utf8().strip_edges().split("\n")
	return "" if lines.size() == 3 and JSON.parse_string(lines[2]).o == "Abandoned" else "three lines, the newest last: %s" % [lines]


func test_totals_follow_each_append_and_name_the_file_they_describe() -> String:
	var lb := Logbook.new(_dir("totals"))
	lb.append(_entry(1, "Landed", {"air": 3600, "tot": 4000, "ld": 3, "best": 150}))
	lb.append(_entry(2, "Crashed", {"ac": "a320", "air": 600, "tot": 700, "ld": 0}))
	lb.append(_entry(3, "Abandoned", {"air": 0, "tot": 90, "ld": 0}))
	lb.append(_entry(4, "Landed", {"air": 1800, "tot": 2000, "ld": 1, "best": 90}))
	var t := lb.totals()
	if t.n != 4 or t.air != 6000 or t.tot != 6790 or t.ld != 4 or t.landed != 2 or t.crashed != 1 or t.abandoned != 1:
		return "totals: %s" % t
	if t.ac.c172.n != 3 or t.ac.c172.ld != 4 or t.ac.a320.air != 600 or t.soft != 90 or t.last.d != "2026-12-08T14:04":
		return "per aircraft, softest landing, last flight: %s" % t
	if t.bytes != _bytes(lb.log_path()).size():
		return "the cache must know the length of the logbook it describes (%d, file %d)" % [t.bytes, _bytes(lb.log_path()).size()]
	return ""


func test_a_deleted_cache_is_rebuilt_from_the_lines() -> String:
	var lb := Logbook.new(_dir("rebuild"))
	for i in 5:
		lb.append(_entry(i, "Landed", {"air": 100}))
	var want := lb.totals()
	DirAccess.remove_absolute(lb.totals_path())
	if lb.totals().n != 0:
		return "the picker's view of a missing cache is empty, it must not read the logbook to find out"
	lb.totals_checked()
	var got := lb.totals()
	if str(got) != str(want) or not FileAccess.file_exists(lb.totals_path()):
		return "rebuilt totals %s should equal %s and be written back" % [got, want]
	lb.append(_entry(9))
	return "" if lb.totals().n == 6 else "an append after the rebuild counts on"


func test_a_cache_that_does_not_match_the_file_is_rebuilt_before_the_next_append() -> String:
	var lb := Logbook.new(_dir("stale"))
	lb.append(_entry(1))
	var f := FileAccess.open(lb.log_path(), FileAccess.READ_WRITE)  # a line added by hand
	f.seek_end()
	f.store_string(JSON.stringify(_entry(2, "Crashed")) + "\n")
	f.close()
	if lb.totals().n != 1:
		return "the stale cache still says 1 until something checks it"
	lb.append(_entry(3))
	var t := lb.totals()
	return "" if t.n == 3 and t.crashed == 1 else "the hand-added line is counted on the next append: %s" % t


func test_a_cut_off_last_line_is_skipped_and_closed_before_the_next_line() -> String:
	var lb := Logbook.new(_dir("corrupt"))
	lb.append(_entry(1))
	lb.append(_entry(2))
	var f := FileAccess.open(lb.log_path(), FileAccess.READ_WRITE)
	f.seek_end()
	f.store_string('{"d":"2026-12-08T1')  # the game was killed in the middle of a write
	f.close()
	var got := lb.read_page(0, 10)
	if got.size() != 2 or got[0].air != 1802:
		return "a partial last line is skipped, the two good ones read newest first: %d entries" % got.size()
	if lb.totals_checked().n != 2:
		return "the totals count the good lines only"
	lb.append(_entry(3))
	got = lb.read_page(0, 10)
	if got.size() != 3 or got[0].air != 1803 or got[1].air != 1802:
		return "the new line stands alone after the damaged one: %s" % [got.map(func(e): return e.air)]
	return "" if lb.totals().n == 3 else "totals after the append: %s" % lb.totals()


func test_nothing_is_written_when_the_run_may_not_touch_files() -> String:
	var d := _dir("persist")
	var lb := Logbook.new(d)
	lb.persist = false
	var wrote := lb.append(_entry(1))
	return "" if not wrote and DirAccess.get_files_at(d).is_empty() else "persist off writes nothing (files: %s)" % [DirAccess.get_files_at(d)]


# ---- reading ----------------------------------------------------------------------------------------

func test_pages_read_backward_newest_first_across_chunk_boundaries() -> String:
	var lb := Logbook.new(_dir("pages"))
	var pad := "x".repeat(150)
	for i in 400:  # about 100 KB: several 16 KB chunks
		lb.append(_entry(i, "Landed", {"air": i, "pad": pad}))
	var p0 := lb.read_page(0, 12)
	if p0.map(func(e): return int(e.air)) != range(399, 387, -1):
		return "page 0 is the 12 newest, newest first: %s" % [p0.map(func(e): return int(e.air))]
	var p5 := lb.read_page(60, 12)
	if p5.map(func(e): return int(e.air)) != range(339, 327, -1):
		return "page 5: %s" % [p5.map(func(e): return int(e.air))]
	var last := lb.read_page(396, 12)
	if last.map(func(e): return int(e.air)) != [3, 2, 1, 0]:
		return "the last page holds what is left, oldest at the end: %s" % [last.map(func(e): return int(e.air))]
	if not lb.read_page(400, 12).is_empty():
		return "past the end there is nothing"
	var seen := {}
	for k in 34:  # every page once: no entry twice, none missing
		for e in lb.read_page(k * 12, 12):
			seen[int(e.air)] = true
	return "" if seen.size() == 400 else "paging should reach each of 400 entries once, reached %d" % seen.size()


func test_a_logbook_with_no_file_reads_as_empty() -> String:
	var lb := Logbook.new(_dir("none"))
	if not lb.read_page(0, 12).is_empty() or lb.totals_checked().n != 0 or FileAccess.file_exists(lb.totals_path()):
		return "an empty logbook has no entries and writes no cache by being read"
	return ""


# ---- per pilot and the tiles --------------------------------------------------------------------------

func _pilots(names: Array) -> PilotStore:
	PilotLegacy._remove(PILOTS.trim_suffix("/"))
	var st := PilotStore.new(PILOTS)
	for n in names:
		st.create(n, "blue")
	Pilots.use_store(st)
	return st


func test_each_pilot_has_their_own_logbook_in_their_own_folder() -> String:
	var st := _pilots(["Asha", "Rohan"])
	var asha: String = st.pilots[0].id
	var rohan: String = st.pilots[1].id
	st.last = asha
	Logbook.new().append(_entry(1))  # dir "": the current pilot
	st.last = rohan
	Logbook.new().append(_entry(2, "Crashed"))
	Logbook.new().append(_entry(3, "Crashed"))
	if Logbook.for_pilot(asha).totals().n != 1 or Logbook.for_pilot(rohan).totals().n != 2 or Logbook.for_pilot(asha).totals().crashed != 0:
		return "Asha 1 flight, Rohan 2 crashes: %s / %s" % [Logbook.for_pilot(asha).totals(), Logbook.for_pilot(rohan).totals()]
	if not FileAccess.file_exists(st.path_of(asha, "logbook.jsonl")) or not FileAccess.file_exists(st.path_of(rohan, "logbook_totals.json")):
		return "the files live in each pilot's folder"
	return ""


func test_deleting_a_pilot_removes_their_logbook() -> String:
	var st := _pilots(["Asha", "Rohan"])
	var rohan: String = st.pilots[1].id
	Logbook.for_pilot(rohan).append(_entry(1))
	var folder := st.pilot_dir(rohan)
	Pilots.delete(rohan)
	return "" if not DirAccess.dir_exists_absolute(folder) and not FileAccess.file_exists(folder.path_join("logbook.jsonl")) else "the logbook goes with the pilot's folder"


func test_the_tile_subtitle_reads_the_cache_only_and_never_opens_the_logbook() -> String:
	var st := _pilots(["Asha"])
	var id: String = st.pilots[0].id
	var t := LogbookTotals.empty()
	t.n = 94
	t.air = int(38.2 * 3600.0)
	t.ld = 94
	FileAccess.open(st.path_of(id, "logbook_totals.json"), FileAccess.WRITE).store_string(JSON.stringify(t))  # no logbook.jsonl at all
	Logbook.jsonl_opens = 0
	var s := PilotTile.subtitle(st.pilots[0])
	if s != "38.2 h · 94 landings":
		return "the subtitle should be '38.2 h · 94 landings', got '%s'" % s
	return "" if Logbook.jsonl_opens == 0 else "the pilot picker opened the logbook %d times; it may read the totals cache only" % Logbook.jsonl_opens


func test_tile_subtitle_wording() -> String:
	var cases := [[{}, "", "New pilot"], [{"n": 1, "air": 20, "ld": 0}, "1 flight", ""], [{"n": 2, "air": 0, "ld": 0}, "2 flights", ""],
		[{"n": 1, "air": 1500, "ld": 1}, "25 min · 1 landing", ""], [{"n": 7, "air": 7200, "ld": 5}, "2.0 h · 5 landings", ""],
		[{"n": 3, "air": 400, "ld": 0}, "7 min · 0 landings", ""]]
	for c in cases:
		var t := LogbookTotals.empty()
		t.merge(c[0], true)
		var s := LogbookTotals.tile_text(t)
		if s != str(c[1]):
			return "%s should read '%s', got '%s'" % [c[0], c[1], s]
	var st := _pilots(["Asha"])
	var p: Dictionary = st.pilots[0]
	if PilotTile.subtitle(p) != "New pilot":
		return "no logbook and never flown: New pilot (%s)" % PilotTile.subtitle(p)
	p.last_flown = "2026-12-08"
	return "" if PilotTile.subtitle(p) == "Last flown 8 Dec" else "flown before the logbook existed: the date (%s)" % PilotTile.subtitle(p)


# ---- where the recorder is wired ---------------------------------------------------------------------

func test_the_flight_scene_has_the_recorder_and_logs_an_attempt_before_the_lesson_forgets_it() -> String:
	var tscn := FileAccess.get_file_as_string("res://world/flight.tscn")
	if not tscn.contains("core/logbook_recorder.gd") or not tscn.contains('[node name="Logbook"'):
		return "flight.tscn needs the Logbook node"
	var src := FileAccess.get_file_as_string("res://world/flight.gd")
	var a := src.find("$Logbook.restart()")
	var b := src.find("$Training.restart()")
	if a < 0 or b < 0 or a > b:
		return "_reset() must log the attempt (Logbook.restart) before Training.restart() clears the result"
	return ""
