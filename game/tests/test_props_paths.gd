extends RefCounted
## The property tree has no schema: a path is just a string, so a typo reads the default and nothing complains.
## Two guards (core/props.gd, docs/USAGE.md "Property tree"):
##  - strict mode: reads of paths nobody has set are counted (`Props.misses`), and the answer is still the default;
##  - this static scan: every literal path read with Props.get_f / get_b / get_v / has in game code (not tests) must have a
##    writer somewhere. A writer is: Props.set_v("path"), another quoted occurrence of the path (a table, a json file, a
##    `"controls/nav%d/obs_deg" % n` template), a set_v("prefix/" + id) or set_v(base + "suffix") that can build it.
## A path that is read with no writer the scan can see (a debug switch, a value with a fallback, a writer that builds the
## path at run time, a gap) is listed in UNTRACED with the reason; a stale entry fails too, so the list cannot rot.

const UNTRACED := {
	"atc/state": "published with the rest of the controller state as a dictionary, d[\"atc/\" + key] (atc/atc_controller.gd)",
	"atc/lineup_ok": "as atc/state (world/traffic/traffic_site.gd)",
	"atc/cleared_takeoff": "as atc/state (world/traffic/traffic_site.gd)",
	"atc/emergency": "as atc/state (world/traffic/traffic_site.gd)",
	"atc/last_tx": "as atc/state (core/sim_rate_guard.gd; test_sim_rate.gd drives the real controller)",
	"fcs/law_force": "debug override, absent = automatic law (fdm/fbw_reversion.gd)",
	"debug/lights_steady": "screenshot switch, absent = normal flashing (aircraft/common/aircraft_lights.gd)",
	"fdm/aileron_deg": "read with a fallback from the stick; the model does not publish surface deflections (ui/displays/sd_pages.gd)",
	"fdm/elevator_deg": "as fdm/aileron_deg",
	"fdm/rudder_deg": "as fdm/aileron_deg",
	"fuel/tank_cap_kg": "read with a fallback to the A320's tank sizes (ui/displays/sd_pages.gd A320_TANKS_KG); no fuel model publishes capacities. Was hidden until C208-3 removed g1000_alerts.gd's \"fuel/%s_kg\" template",
}

const READ := r'Props\.(?:get_f|get_b|get_v|has)\(\s*"([^"\n]+)"'
const LITERAL := r'"([a-z0-9_]+(?:/[a-z0-9_%]+)+/?)"'
const SET_PREFIX := r'Props\.set_v\(\s*"([^"\n]+)"\s*\+'
const SET_SUFFIX := r'Props\.set_v\(\s*[A-Za-z_][A-Za-z0-9_.]*\s*\+\s*"([a-z0-9_]+)"'


func test_strict_mode_counts_reads_of_unset_paths() -> String:
	var was := Props.strict
	Props.strict = true
	Props.take_misses()
	Props.set_v("zz_strict/present", 1.0)
	var present := Props.get_f("zz_strict/present")
	var fallback := Props.get_f("zz_strict/absent", 7.0)
	Props.get_b("zz_strict/absent_b")
	Props.get_v("zz_strict/absent")
	Props.has("zz_strict/probed")
	var seen := Props.take_misses()
	var again := Props.take_misses()
	Props.strict = false
	Props.get_f("zz_strict/off")
	var off := Props.take_misses()
	Props.erase("zz_strict/present")
	Props.strict = was
	if present != 1.0 or fallback != 7.0:
		return "strict mode changed what a read returns: %s, %s" % [present, fallback]
	if seen.get("zz_strict/absent", 0) != 2 or seen.get("zz_strict/absent_b", 0) != 1:
		return "reads of unset paths not counted: %s" % [seen]
	if seen.has("zz_strict/present") or seen.has("zz_strict/probed"):
		return "a set path or a has() probe was counted: %s" % [seen]
	if again.has("zz_strict/absent") or off.has("zz_strict/off"):
		return "take_misses must start the list again, and nothing counts with strict off: %s %s" % [again, off]
	return ""


func test_every_literal_props_read_has_a_writer() -> String:
	var bad := unwritten_reads()
	for p in UNTRACED:
		if not bad.has(p):
			return "UNTRACED lists %s but it now has a writer or no reader: remove it from the list" % p
	var lines: Array = []
	for p in bad:
		if not UNTRACED.has(p):
			lines.append("%s (read in %s)" % [p, bad[p]])
	if lines.is_empty():
		return ""
	lines.sort()
	return "%d property paths are read but never written (typo? fix the path, or if the read is meant that way add it to UNTRACED with the reason): %s" % [
		lines.size(), "; ".join(lines.slice(0, 12))]


## Literal Props read paths that nothing writes: path -> one file that reads it. Public for tools and debugging.
static func unwritten_reads() -> Dictionary:
	var rx_read := RegEx.create_from_string(READ)
	var rx_lit := RegEx.create_from_string(LITERAL)
	var rx_prefix := RegEx.create_from_string(SET_PREFIX)
	var rx_suffix := RegEx.create_from_string(SET_SUFFIX)
	var reads := {}  # path -> read call sites
	var where := {}
	var lits := {}  # quoted path-like strings, counted
	var prefixes := {}
	var suffixes := {}
	var sources: Array = []
	_collect("res://", sources)
	for s in sources:
		var file: String = s[0]
		var text: String = s[1]
		for m in rx_lit.search_all(text):
			var k := m.get_string(1)
			lits[k] = int(lits.get(k, 0)) + 1
		if not file.ends_with(".gd"):
			continue
		for m in rx_read.search_all(text):
			var k := m.get_string(1)
			reads[k] = int(reads.get(k, 0)) + 1
			where[k] = file
		for m in rx_prefix.search_all(text):
			prefixes[m.get_string(1)] = true
		for m in rx_suffix.search_all(text):
			suffixes[m.get_string(1)] = true
	var templates: Array = []  # [regex] of the quoted paths with %d / %s
	var concrete: Array = []
	for k in lits:
		if "%" in k:
			templates.append(_template_regex(k))
		else:
			concrete.append(k)
	var out := {}
	for r: String in reads:
		if int(lits.get(r, 0)) > int(reads[r]):  # quoted somewhere else too: a table, a json file, a writer
			continue
		if not _has_writer(r, templates, concrete, prefixes, suffixes, lits):
			out[r] = where[r]
	return out


static func _has_writer(r: String, templates: Array, concrete: Array, prefixes: Dictionary, suffixes: Dictionary, lits: Dictionary) -> bool:
	var sample := r.replace("%d", "1").replace("%s", "x")
	for t: RegEx in templates:
		if t.search(sample) != null:
			return true
	for p: String in prefixes:
		if sample.begins_with(p):
			return true
	if suffixes.has(r.get_slice("/", r.get_slice_count("/") - 1)):
		return true
	if "%" in r:  # a templated read: any concrete path of that shape
		var rx := _template_regex(r)
		for c: String in concrete:
			if rx.search(c) != null:
				return true
	if r.ends_with("_") or r.ends_with("/"):  # a read that builds the rest of its name
		for k: String in lits:
			if k.begins_with(r):
				return true
	return false


static func _template_regex(t: String) -> RegEx:
	return RegEx.create_from_string("^" + t.replace("%d", "[0-9]+").replace("%s", "[a-z0-9_]+") + "$")


## [file, text] of every game script (comments cut), json and scene; tests/ is not game code.
static func _collect(dir: String, out: Array) -> void:
	for d in DirAccess.get_directories_at(dir):
		if d.begins_with(".") or (dir == "res://" and d == "tests"):
			continue
		_collect(dir + d + "/", out)
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			out.append([dir + f, _no_comments(FileAccess.get_file_as_string(dir + f))])
		elif f.ends_with(".json") or f.ends_with(".tscn"):
			out.append([dir + f, FileAccess.get_file_as_string(dir + f)])


static func _no_comments(src: String) -> String:
	var lines := src.split("\n")
	for i in lines.size():
		if "#" in lines[i]:
			lines[i] = _cut(lines[i])
	return "\n".join(lines)


static func _cut(line: String) -> String:
	var q := ""
	for i in line.length():
		var c := line[i]
		if q != "":
			if c == q and line[i - 1] != "\\":
				q = ""
		elif c == "\"" or c == "'":
			q = c
		elif c == "#":
			return line.substr(0, i)
	return line
