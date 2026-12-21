extends Node
## The flight log's parts (core/flight_log*.gd, core/flight_logger.gd; docs/USAGE.md "Flight log"): the sampling rate and the change
## filter, the csv format, the writer (nothing written per frame, from a worker thread, bounded buffer, caps, retention), the gzip
## round trip with Python, the policy (option, --no-flightlog, tests write nothing), the digest and its flags, the header.
## Each test makes its own folder under user:// (no shared files between concurrent runs) and teardown() removes it.

var _dirs: Array[String] = []


func _dir() -> String:
	var d := "user://fltest_%d_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec(), _dirs.size()]
	_dirs.append(d)
	DirAccess.make_dir_recursive_absolute(d)
	return d


func teardown() -> void:
	for d in _dirs:
		for f in DirAccess.get_files_at(d):
			DirAccess.remove_absolute(d.path_join(f))
		DirAccess.remove_absolute(d)
	_dirs.clear()


func _state(agl: float, wow: bool, gs: float, td_age := 1.0e9, flare := false) -> Dictionary:
	return {"agl_ft": agl, "wow": wow, "gs_kt": gs, "td_age": td_age, "flare": flare}


## Samples a scripted state would give in `secs` s fed in 30 Hz steps.
func _samples(st: Dictionary, secs: float) -> int:
	var s := FlightLogSampler.new()
	var n := 0
	for i in int(secs * 30.0):
		if s.due(st, 1.0 / 30.0):
			n += 1
	return n


func test_sample_rate_switches_with_the_state() -> String:
	var cases := [["cruise 1 Hz", _state(5000, false, 120), 10], ["below 3000 ft 2 Hz", _state(2000, false, 100), 20], ["below 500 ft 5 Hz", _state(300, false, 70), 50],
		["rolling on the ground 5 Hz", _state(0, true, 40), 50], ["parked 1 Hz", _state(0, true, 0.2), 10],
		["5 s after a touchdown 10 Hz", _state(0, true, 50, 2.0), 100], ["the flare 10 Hz", _state(15, false, 60, 1.0e9, true), 100]]
	for c in cases:
		var n := _samples(c[1], 10.0)
		if absi(n - int(c[2])) > 1:
			return "%s: %d samples in 10 s, expected %d" % [c[0], n, c[2]]
	return ""


func test_a_still_aircraft_writes_only_heartbeats() -> String:
	var s := FlightLogSampler.new()
	s.cur[1] = 100.0
	s.cur[4] = 3000.0
	var rows := 0
	for i in 600:  # 60 s at 10 Hz of the same numbers
		s.cur[0] = i * 0.1
		if s.wants_row(i * 0.1):
			rows += 1
	if rows < 12 or rows > 14:
		return "60 s without a change: %d rows, expected the first and a heartbeat every 5 s (12 to 14)" % rows
	s.cur[1] = 102.0  # IAS +2 kt: past the 1 kt threshold
	if not s.wants_row(60.1):
		return "an IAS change of 2 kt is a row"
	s.cur[1] = 102.4
	if s.wants_row(60.2):
		return "0.4 kt is not"
	s.cur[4] = 3004.0
	if s.wants_row(60.3):
		return "AGL 4 ft above 500 ft is below its 5 ft threshold"
	s.cur[4] = 300.0
	s.wants_row(60.4)
	s.cur[4] = 298.5
	if not s.wants_row(60.5):
		return "below 500 ft AGL the threshold is 1 ft"
	s.cur[12] = NAN  # a value that appears or goes: a row
	if not s.wants_row(60.6):
		return "a column that goes missing is a row"
	return ""


func test_csv_columns_and_blank_means_unchanged() -> String:
	var n := FlightLogSampler.COLS.size()
	if FlightLogSampler.UNITS.size() != n or FlightLogSampler.DECIMALS.size() != n or FlightLogSampler.THRESH.size() != n or FlightLogSampler.new().cur.size() != n:
		return "COLS, UNITS, DECIMALS, THRESH and the row have the same length (%d)" % n
	if FlightLogSampler.num(12.0, 0) != "12" or FlightLogSampler.num(12.5, 1) != "12.5" or FlightLogSampler.num(-0.25, 2) != "-0.25" \
			or FlightLogSampler.num(3.0, 1) != "3" or FlightLogSampler.num(-0.04, 1) != "0" or FlightLogSampler.num(0.5, 2) != "0.5" or FlightLogSampler.num(NAN, 1) != "-":
		return "num(): no trailing zeros, no -0, '-' for no value: %s" % [[FlightLogSampler.num(12.0, 0), FlightLogSampler.num(3.0, 1), FlightLogSampler.num(-0.04, 1), FlightLogSampler.num(0.5, 2)]]
	var r := PackedFloat32Array()
	for k in 3:
		for i in n:
			r.append(float(k + i) if i != 5 else 7.0)  # column 5 never changes
	var prev := PackedStringArray()
	var lines := FlightLogSampler.csv_text(r, prev).strip_edges().split("\n")
	if lines.size() != 3:
		return "3 rows, got %d lines" % lines.size()
	var cells: PackedStringArray = lines[1].split(",")
	if cells.size() != n or cells[5] != "" or cells[0] == "":
		return "an unchanged cell is blank, t never: %s" % lines[1]
	var head := FlightLogSampler.csv_head().split("\n")
	if head[0].split(",").size() != n or not head[1].begins_with("# units:") or head[1].substr(8).strip_edges().split(",").size() != n:
		return "the first two lines are the names and '# units:': %s" % [head]
	return ""


func test_nothing_is_written_per_frame_and_not_by_the_main_thread() -> String:
	var d := _dir()
	var lg := FlightLog.new()
	if not lg.open(d, "t1", FlightLogSampler.csv_head()):
		return "open"
	var head := FileAccess.get_file_as_string(lg.path("csv"))
	var row := PackedFloat32Array()
	row.resize(FlightLogSampler.COLS.size())
	for i in 7200:  # 60 s of 120 Hz frames, a row every 0.2 s
		if i % 24 == 0:
			row[0] = i / 120.0
			lg.add_row(row)
			lg.add_event({"t": i / 120.0, "type": "config"})
		lg.tick(1.0 / 120.0)
		if i % 1200 == 1199:
			lg.wait()  # the loop runs in no time: let the write task of this simulated 10 s finish, as it would in real time
		if i == 599 and (lg.flushes != 0 or FileAccess.get_file_as_string(lg.path("csv")) != head):  # 5 s in
			return "nothing may reach the disk in the first 10 s (flushes %d)" % lg.flushes
	if lg.flushes < 5 or lg.flushes > 7:
		return "60 s: %d write tasks, expected one per 10 s (5 to 7)" % lg.flushes
	lg.close("", false)
	lg.wait()
	if lg.writer_thread < 0 or lg.writer_thread == OS.get_main_thread_id():
		return "rows are written by a worker thread (writer %d, main %d)" % [lg.writer_thread, OS.get_main_thread_id()]
	if lg.bytes <= 0 or not FileAccess.file_exists(lg.path("log.gz")):
		return "bytes %d, gz %s" % [lg.bytes, FileAccess.file_exists(lg.path("log.gz"))]
	return ""


func test_the_buffer_is_bounded_and_drops_the_oldest_rows_never_events() -> String:
	var lg := FlightLog.new()  # not opened: nothing drains it
	var n := FlightLogSampler.COLS.size()
	var row := PackedFloat32Array()
	row.resize(n)
	var total := FlightLog.BUF_CAP_BYTES / (n * 4) * 3
	for i in total:
		row[0] = i
		lg.add_row(row)
	for i in 500:
		lg.add_event({"type": "x"})
	if lg.rows.size() * 4 > FlightLog.BUF_CAP_BYTES:
		return "the row buffer stays under %d bytes (%d)" % [FlightLog.BUF_CAP_BYTES, lg.rows.size() * 4]
	if lg.dropped_rows <= 0 or lg.dropped_rows + lg.rows.size() / n != total:
		return "every row is kept or counted as dropped: %d dropped, %d kept, %d added" % [lg.dropped_rows, lg.rows.size() / n, total]
	if lg.rows[lg.rows.size() - n] != float(total - 1):
		return "the newest row is kept"
	return "" if lg.events.size() == 500 else "events are never dropped (%d)" % lg.events.size()


func test_a_flight_stops_writing_rows_at_the_file_cap() -> String:
	var lg := FlightLog.new()
	if lg.over_cap():
		return "a new log is under the cap"
	lg.bytes = FlightLog.MAX_FILE_BYTES
	var s := FlightLogSampler.new()
	s.cur[1] = 50.0
	s.wants_row(0.0)
	s.cur[1] = 90.0
	return "" if lg.over_cap() and not s.wants_row(1.0, true) and s.wants_row(6.0, true) else "over the cap only the heartbeat is a row"


func test_retention_keeps_the_newest_flights_and_the_size_cap() -> String:
	var d := _dir()
	for i in 6:  # six flights, 1 KB each, named by time so that the oldest sorts first
		var f := FileAccess.open(d.path_join("2026-12-0%d_1000_c172_free.log.gz" % (i + 1)), FileAccess.WRITE)
		f.store_string("x".repeat(1024))
		f.close()
		FileAccess.open(d.path_join("2026-12-0%d_1000_c172_free.summary.md" % (i + 1)), FileAccess.WRITE).store_string("s")
	FileAccess.open(d.path_join("latest.stem"), FileAccess.WRITE).store_string("2026-12-06_1000_c172_free\n")
	var gone := FlightLog.rotate(d, 4, 1 << 30, "2026-12-06_1000_c172_free")
	if gone != PackedStringArray(["2026-12-01_1000_c172_free", "2026-12-02_1000_c172_free"]):
		return "the two oldest go: %s" % [gone]
	if FileAccess.file_exists(d.path_join("2026-12-01_1000_c172_free.summary.md")) or not FileAccess.file_exists(d.path_join("latest.stem")):
		return "all files of a deleted flight go; latest.* stays"
	gone = FlightLog.rotate(d, 10, 2 * 1025 + 10, "2026-12-06_1000_c172_free")  # about two flights of room
	if gone.size() != 2 or "2026-12-06_1000_c172_free" in gone or FlightLog.stems(d).size() != 2:
		return "the size cap deletes the oldest until it fits, never the current flight: gone %s, left %s" % [gone, FlightLog.stems(d)]
	var cur := FlightLog.rotate(d, 1, 0, "2026-12-05_1000_c172_free")
	return "" if not "2026-12-05_1000_c172_free" in cur else "the current flight is never deleted"


func test_the_gzip_is_standard_gzip_that_python_reads() -> String:
	var d := _dir()
	var stem := "gz1"
	var body := {"header.json": "{\"a\":1}", "csv": "t,ias\n1,2\n3,\n", "events.jsonl": "{\"t\":1,\"type\":\"x\"}\n"}
	for k in body:
		FileAccess.open(d.path_join(stem + "." + k), FileAccess.WRITE).store_string(body[k])
	FlightLog.compress(d, stem)
	var gz := d.path_join(stem + ".log.gz")
	if not FileAccess.file_exists(gz) or FileAccess.file_exists(d.path_join(stem + ".csv")):
		return "the gz is written and the plain files removed"
	var bytes := FileAccess.get_file_as_bytes(gz)
	if bytes.size() < 20 or bytes[0] != 0x1f or bytes[1] != 0x8b:
		return "a gzip stream starts 1f 8b (%d bytes)" % bytes.size()
	var back := bytes.decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP).get_string_from_utf8()
	if not "#file csv\nt,ias\n1,2\n3," in back:
		return "Godot reads its own gzip back: %s" % back
	var out := []
	var py := ProjectSettings.globalize_path(gz)
	var code := OS.execute("python3", ["-I", "-c", "import gzip,sys;sys.stdout.write(gzip.open(sys.argv[1],'rt').read())", py], out, true)
	if code != 0:
		print("    (python3 not available or failed, exit %d: the Python half of the round trip was skipped)" % code)
		return ""
	return "" if "#file events.jsonl" in "".join(out) and "t,ias" in "".join(out) else "Python's gzip module reads it: %s" % [out]


func test_policy_option_switch_and_tests_write_nothing() -> String:
	var P := FlightLogger
	var scene := PackedStringArray(["--path", "game"])
	if not P.policy(scene, false, "", true, "", false).on:
		return "on by default for a player's flight"
	if P.policy(scene, false, "", false, "", false).on:
		return "the Options switch turns it off"
	if P.policy(scene + PackedStringArray(["--no-flightlog"]), false, "", true, "", false).on:
		return "--no-flightlog turns it off"
	if P.policy(scene, true, "", true, "", false).on or P.policy(PackedStringArray(["res://tests/landing_probe.tscn"]), false, "", true, "", false).on:
		return "a headless run or a test scene writes nothing by itself"
	if P.policy(scene, false, "1", true, "", false).on or P.policy(scene, false, "", true, "x.png", false).on or P.policy(scene, false, "", true, "", true).on:
		return "FREESIM_NO_SAVE, --shot and --clean write nothing"
	var o := P.policy(PackedStringArray(["--flightlog=/tmp/x"]), true, "", false, "", false)
	if not o.on or o.folder != "/tmp/x":
		return "--flightlog=FOLDER logs there even headless: %s" % [o]
	return "" if P.policy(scene + PackedStringArray(["--flightlog=/tmp/x", "--no-flightlog"]), false, "", true, "", false).on == false else "--no-flightlog wins"


func test_the_log_only_reads_the_game() -> String:
	for f in DirAccess.get_files_at("res://core"):
		if not f.begins_with("flight_log") or not f.ends_with(".gd"):
			continue
		var src := FileAccess.get_file_as_string("res://core/" + f)
		for bad in ["Props.set_v", "Props.erase", "Props.restore", "randf", "randi", "RandomNumberGenerator", "seed("]:
			if bad in src:
				return "core/%s uses %s: the flight log must not change the game (properties, random numbers)" % [f, bad]
		if src.count("\n") > 300:
			return "core/%s is over 300 lines" % f
	return ""


func test_digest_flags_say_where_to_look() -> String:
	var st := FlightLogStats.new()
	st.limits = {"hard_fpm": 600.0, "side_deg": 8.0, "ias_hi": 80.0, "stop_m": 500.0}
	var s := FlightLogSampler.new()
	s.has_rw = true
	s.has_gp = true
	s.airborne = true
	s.gear = 1.0
	for i in 40:  # a fast, steep final from 450 ft: 90 kt, 1,500 fpm
		s.ias = 90.0
		s.agl = 450.0 - i * 10.0
		s.vs = -1500.0
		s.gp_dev = 2.0
		s.along = -2000.0 + i * 45.0
		st.update(s, 100.0 + i * 0.2, 0.2)
	st.rw_length = 1000.0
	st.on_event("touchdown", {"landing": 1, "sink_fpm": 700, "slip_deg": 9.5, "wheel": "LEFT_MAIN"}, 110.0)
	st.on_event("abort", {"reason": "You floated down the runway.", "step": 3}, 120.0)
	st.on_event("result", {"kind": "complete", "items": [{"label": "Distance", "value": -23.9, "unit": "m", "pct": 40}, {"label": "Sink", "value": 90, "unit": "fpm", "pct": 100}]}, 130.0)
	var codes := st.flags.map(func(f): return f.code)
	for want in ["ias_high_below_500", "unstable_below_gate", "sink_over_hard_landing", "slip_over_damage_line", "abort_rule", "item_outside_good_band"]:
		if not want in codes:
			return "flag %s missing: %s" % [want, codes]
	for f in st.flags:
		if not f.has("t") or float(f.t) <= 0.0:
			return "every flag carries the time to look at: %s" % [f]
	var info := {"stem": "x", "date": "d", "game": "g", "aircraft": "c172", "airport": "VAJJ", "runway": "08", "start": "air", "mode": "challenge", "id": "spot_juhu",
		"title": "T", "weather": "w", "duration_s": 130.0, "sections": 1, "vref_kt": 65.0, "outcome": {"kind": "complete", "score": 500, "stars": 1}}
	var d := FlightLogDigest.build(info, st, [])
	var md := FlightLogDigest.markdown(d)
	if md.count("\n") > 60 or md.length() > 3000 or FlightLogDigest.json(d).length() > 3500:
		return "the digest is small: %d lines, %d bytes md, %d bytes json" % [md.count("\n"), md.length(), FlightLogDigest.json(d).length()]
	if not "- result: complete" in md or not "- td_sink_fpm: 700" in md or not "## Flags" in md or not "- aircraft: c172" in md:
		return "one fact per line with stable keys:\n" + md
	return ""


func test_the_header_has_the_resolved_challenge_and_no_paths() -> String:
	var ch := ChallengeCatalog.find("spot_juhu")
	if ch.is_empty():
		return "spot_juhu is in the catalogue"
	var r := FlightLogHeader.resolved(ch, 65.0)
	if r.id != "spot_juhu" or float(r.mark_m) != 150.0 or r.grades.is_empty() or r.abort.is_empty() or str(r.goal) == "":
		return "goal, mark_m, grades and abort rules are in: %s" % [r.keys()]
	var setup := FlightLogHeader.setup_of({"record_dir": "/Users/x/rec", "wind_kt": 8.0, "failures": {"engine": [1, 0.0], "pitot": [0, 0.0]}, "route": {}, "live_pack": {"a": 1}})
	var text := JSON.stringify(setup)
	if "/Users" in text or setup.has("live_pack") or setup.failures != ["engine"] or setup.route != false:
		return "no paths, no live pack, failures as ids: %s" % text
	if FlightLogHeader.ias_limit({"grades": [{"name": "app_ias", "ok": [60, 80]}]}, 65.0) != 80.0 or FlightLogHeader.ias_limit({}, 65.0) != 80.0:
		return "the speed limit is the top of the approach grade's ok band, else approach speed + 15"
	return ""


## F-05 remainder: the log's hdg, trk and wind_dir are magnetic (they were the FDM's grid directions). Leh: grid 68.46 for
## runway 07 reads about 68.3 magnetic (real 70.78 true less 2.45 E).
func test_log_directions_are_magnetic() -> String:
	var leh := Vector2(430000.0, 1710000.0)  # about 34.1 N 77.5 E in the world's ENU
	var at := MagField.grid_to_mag_at(leh)
	if absf(at) < 0.05:
		return "test point has no grid-to-magnetic offset (%.2f)" % at
	var d := FlightLogSampler.log_dirs(68.46, 70.0, 250.0, leh)
	for k in 3:
		var want := fposmod([68.46, 70.0, 250.0][k] + at, 360.0)
		if absf(float(d[k]) - want) > 0.01:
			return "column %d logged %.2f, want magnetic %.2f" % [k, d[k], want]
	return ""
