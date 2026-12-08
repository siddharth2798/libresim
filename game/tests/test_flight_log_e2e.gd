extends Node
## The flight log of real scripted flights: the landing probe (tests/landing_probe.gd) flies a challenge in a child Godot process with
## --flightlog=<folder> and the files are checked: header with the setup and the resolved challenge, csv columns, a touchdown event
## with its numbers, the result with its score items, the end, the digest, the gzip. Also: --no-flightlog writes nothing, the probe's
## own output keeps its line kinds, and Try again adds a restart section. Skipped (passes, says so) without data/processed.
## The probe's result differs from run to run (a scripted landing is not deterministic, with or without the log): the output is
## compared by the kinds of line, not by the numbers.

var _dirs: Array[String] = []


func _fresh_dir() -> String:
	var d := "user://flte_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	_dirs.append(d)
	DirAccess.make_dir_recursive_absolute(d)
	return d


func teardown() -> void:
	for d in _dirs:
		for f in DirAccess.get_files_at(d):
			DirAccess.remove_absolute(d.path_join(f))
		DirAccess.remove_absolute(d)
	_dirs.clear()


func _have_data() -> bool:
	if DirAccess.dir_exists_absolute(ProjectSettings.globalize_path("res://").path_join("../data/processed")):
		return true
	print("    (skipped: no data/processed, the flight scene cannot load)")
	return false


## Run the landing probe; returns its output lines.
func _probe(extra: Array) -> Array:
	var out := []
	var args := ["--headless", "--fixed-fps", "120", "--audio-driver", "Dummy", "--path", ProjectSettings.globalize_path("res://"), "res://tests/landing_probe.tscn", "--"]
	OS.execute(OS.get_executable_path(), args + extra, out, true)
	return Array("\n".join(out).split("\n"))


## The flight's sections from the gzip: {"header.json", "csv", "events.jsonl"} texts.
func _sections(dir: String) -> Dictionary:
	var gz := ""
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".log.gz"):
			gz = dir.path_join(f)
	if gz == "":
		return {}
	var text := FileAccess.get_file_as_bytes(gz).decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP).get_string_from_utf8()
	var out := {}
	var key := ""
	for line in text.split("\n"):
		if line.begins_with("#file "):
			key = line.substr(6)
			out[key] = ""
		elif key != "":
			out[key] += line + "\n"
	return out


func _events(sec: Dictionary) -> Array:
	var out := []
	for l in str(sec.get("events.jsonl", "")).split("\n"):
		if l.strip_edges() != "":
			out.append(JSON.parse_string(l))
	return out


func _kinds(lines: Array) -> Dictionary:
	var k := {}
	for l in lines:
		if str(l).begins_with("PROBE "):
			var w: PackedStringArray = str(l).split(" ")
			k[w[1] if not w[1].begins_with("t=") else "t="] = true
	return k


func _check_flight(dir: String, aircraft: String, id: String) -> String:
	var sec := _sections(dir)
	if sec.is_empty():
		return "no .log.gz in %s: %s" % [dir, DirAccess.get_files_at(dir)]
	var hdr = JSON.parse_string(sec["header.json"])
	if not hdr is Dictionary or hdr.aircraft != aircraft or hdr.id != id or hdr.mode != "challenge":
		return "header: aircraft / mode / id"
	if not hdr.setup.has("wind_kt") or not hdr.setup.has("qnh_hpa") or hdr.challenge.grades.is_empty() or hdr.challenge.abort.is_empty() or str(hdr.challenge.goal) == "" or hdr.columns.size() != FlightLogSampler.COLS.size():
		return "the header has the setup, the resolved goal, grades and abort rules, and the column legend"
	var lines: Array = Array(str(sec.csv).split("\n"))
	if lines[0] != ",".join(FlightLogSampler.COLS) or not lines[1].begins_with("# units:"):
		return "csv names and units lines: %s" % lines.slice(0, 2)
	var rows := lines.filter(func(l): return l != "" and not l.begins_with("#")).size() - 1
	if rows < 50 or str(sec.csv).length() > 150000:
		return "a challenge flight is some hundreds of rows and under 150 KB (%d rows, %d bytes)" % [rows, str(sec.csv).length()]
	var ev := _events(sec)
	if ev.is_empty() or ev[0].type != "start" or ev[ev.size() - 1].type != "end":
		return "events start with start and end with end"
	var last_t := -1.0
	var td := {}
	var res := {}
	for e in ev:
		if float(e.t) < last_t:
			return "events are in time order"
		last_t = float(e.t)
		if e.type == "touchdown" and int(e.get("landing", 0)) == 1:
			td = e
		if e.type == "result":
			res = e
	for k in ["sink_fpm", "vlat_ms", "vlong_ms", "slip_deg", "pitch_deg", "bank_deg", "ias_kt", "wheel", "along_m", "cross_m"]:
		if not td.has(k):
			return "the landing touchdown event has %s: %s" % [k, td]
	if res.get("kind", "") != "complete" or res.get("items", []).is_empty() or not res.has("score") or not res.items[0].has("pct"):
		return "the result event has the score and its items with percent: %s" % [res]
	var sj = JSON.parse_string(FileAccess.get_file_as_string(dir.path_join(FileAccess.get_file_as_string(dir.path_join("latest.stem")).strip_edges() + ".summary.json")))
	if not sj is Dictionary or sj.outcome.kind != "complete" or sj.touchdown.is_empty() or not sj.has("flags") or not sj.extremes.has("gate"):
		return "the digest has the outcome, the touchdown, the extremes and flags"
	var md := FileAccess.get_file_as_string(dir.path_join("latest.summary.md"))
	if md.length() > 3000 or md.count("\n") > 60 or not "- score:" in md:
		return "the digest is under 3 KB and 60 lines: %d bytes, %d lines" % [md.length(), md.count("\n")]
	var own := FileAccess.get_file_as_string(dir.path_join(FileAccess.get_file_as_string(dir.path_join("latest.stem")).strip_edges() + ".summary.md"))
	if own != md:
		return "the flight's own <stem>.summary.md is the same digest as latest.summary.md"
	return ""


func test_c172_challenge_flight_is_logged() -> String:
	if not _have_data():
		return ""
	var dir := _fresh_dir()
	var lines := _probe(["--challenge=spot_juhu", "--pilot=good", "--flightlog=" + ProjectSettings.globalize_path(dir)])
	if not lines.any(func(l): return l.begins_with("PROBE SCORE")):
		return "the probe flew to a score: %s" % lines.slice(maxi(lines.size() - 6, 0))
	return _check_flight(dir, "c172", "spot_juhu")


func test_off_switch_writes_nothing_and_the_probe_output_keeps_its_lines() -> String:
	if not _have_data():
		return ""
	var dir := _fresh_dir()
	var on := _probe(["--challenge=spot_juhu", "--pilot=good", "--flightlog=" + ProjectSettings.globalize_path(dir)])
	var off_dir := _fresh_dir()
	var off := _probe(["--challenge=spot_juhu", "--pilot=good", "--no-flightlog", "--flightlog=" + ProjectSettings.globalize_path(off_dir)])
	if not DirAccess.get_files_at(off_dir).is_empty():
		return "--no-flightlog writes nothing: %s" % [DirAccess.get_files_at(off_dir)]
	if _kinds(on).keys().size() < 4 or _kinds(on).keys() != _kinds(off).keys():
		return "the probe prints the same kinds of line with the log on and off: %s against %s" % [_kinds(on).keys(), _kinds(off).keys()]
	return ""


func test_try_again_starts_a_new_section() -> String:
	if not _have_data():
		return ""
	var dir := _fresh_dir()
	_probe(["--challenge=spot_juhu", "--pilot=good", "--retry", "--pilot2=good", "--flightlog=" + ProjectSettings.globalize_path(dir)])
	var ev := _events(_sections(dir))
	var types := ev.map(func(e): return e.type)
	if not "restart" in types or types.count("start") != 2:
		return "Try again writes a restart and a new start: %s" % [types]
	var md := FileAccess.get_file_as_string(dir.path_join("latest.summary.md"))
	return "" if "- sections: 2" in md and "- earlier attempt:" in md else "the digest counts the sections and names the earlier attempt:\n" + md


func test_a320_challenge_flight_is_logged() -> String:
	if not _have_data():
		return ""
	var dir := _fresh_dir()
	var lines := _probe(["--challenge=xwind_pune", "--aircraft=a320", "--pilot=good", "--flightlog=" + ProjectSettings.globalize_path(dir)])
	if not lines.any(func(l): return l.begins_with("PROBE END")):
		return "the probe ran to its end: %s" % lines.slice(maxi(lines.size() - 6, 0))
	var sec := _sections(dir)
	if sec.is_empty() or not "thr2" in str(sec.csv) or not "touchdown" in str(sec["events.jsonl"]):
		return "the A320 log has two engines and a touchdown"
	var hdr = JSON.parse_string(sec["header.json"])
	return "" if hdr.aircraft == "a320" and hdr.contacts.size() >= 3 and hdr.limits.hard_landing_fpm > 0.0 else "header: aircraft, contacts and limits"
