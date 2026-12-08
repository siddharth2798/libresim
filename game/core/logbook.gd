class_name Logbook
extends RefCounted
## One pilot's logbook on disk (docs/USAGE.md "Logbook"). Two files in the pilot's folder (user://pilots/<id>/):
##   logbook.jsonl         one compact JSON line per flight (logbook_entry.gd), appended, never rewritten; the player's permanent
##                         history (the game keeps only the last 20 saved flights); a damaged or partial line is skipped
##   logbook_totals.json   the small cache of the totals (logbook_totals.gd) that the pilot tiles and the page header read
## The cache knows the byte length of the .jsonl it describes: a missing cache, or one that does not match the file (deleted,
## hand-edited, copied from elsewhere), is rebuilt from the lines before the next append and when the page opens. The pilot tiles
## read the cache only and never open the .jsonl (`jsonl_opens` counts the opens, for the tests).
## `dir` "" = the current pilot's folder (Pilots.path); tests and probes pass a scratch folder. `persist` false = writes nothing
## (a test run or probe must not touch the player's files; the flight recorder sets it from Session.interactive()).

const FILE := "logbook.jsonl"
const TOTALS_FILE := "logbook_totals.json"
const CHUNK := 16384  # bytes read backward at a time

static var jsonl_opens := 0  # tests: how often a logbook.jsonl was opened

var dir := ""
var persist := true


func _init(folder := "") -> void:
	dir = folder


## The logbook of pilot `id` of the game's pilot list.
static func for_pilot(id: String) -> Logbook:
	return Logbook.new(Pilots.store.pilot_dir(id))


func log_path() -> String:
	return _file(FILE)


func totals_path() -> String:
	return _file(TOTALS_FILE)


func _file(name: String) -> String:
	return dir.path_join(name) if dir != "" else Pilots.path(name)


# ---- totals ---------------------------------------------------------------------------------------

## The cached totals (empty totals when there is no cache). Never opens the logbook itself.
func totals() -> Dictionary:
	if FileAccess.file_exists(totals_path()):
		var json := JSON.new()
		if json.parse(FileAccess.get_file_as_string(totals_path())) == OK and json.data is Dictionary and int(json.data.get("v", 0)) == LogbookTotals.VERSION:
			var t := LogbookTotals.empty()
			t.merge(json.data, true)
			return t
	return LogbookTotals.empty()


## The totals, made true first: rebuilt from the lines when the cache is missing or describes another file than the one on disk.
func totals_checked() -> Dictionary:
	var size := _log_size()
	if not FileAccess.file_exists(totals_path()):
		return rebuild() if size > 0 else LogbookTotals.empty()
	var t := totals()
	return t if int(t.bytes) == size else rebuild()


## Count every line again (a missing or stale cache). Writes the cache when persisting.
func rebuild() -> Dictionary:
	var t := LogbookTotals.empty()
	var f := _open_log(FileAccess.READ)
	if f != null:
		while not f.eof_reached():
			var e := _parse(f.get_line())
			if not e.is_empty():
				LogbookTotals.add(t, e)
		t.bytes = f.get_length()
		f.close()
	_write_totals(t)
	return t


func _write_totals(t: Dictionary) -> void:
	if not persist:
		return
	DirAccess.make_dir_recursive_absolute(totals_path().get_base_dir())
	var f := FileAccess.open(totals_path(), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(t, "", false))


func _log_size() -> int:
	if not FileAccess.file_exists(log_path()):
		return 0
	var f := _open_log(FileAccess.READ)
	if f == null:
		return 0
	var n := f.get_length()
	f.close()
	return n


# ---- writing --------------------------------------------------------------------------------------

## Add one flight at the end of the file. One small write; the earlier lines are not touched. A last line that was cut off (no
## newline) is closed first so the new line stands alone. Returns false when nothing was written.
func append(entry: Dictionary) -> bool:
	if not persist:
		return false
	var t := totals_checked()
	DirAccess.make_dir_recursive_absolute(log_path().get_base_dir())
	var f := _open_log(FileAccess.READ_WRITE if FileAccess.file_exists(log_path()) else FileAccess.WRITE)
	if f == null:
		push_warning("Logbook: cannot write %s" % log_path())
		return false
	var n := f.get_length()
	if n > 0:
		f.seek(n - 1)
		var last := f.get_8()
		if last != 10:
			f.seek_end()
			f.store_8(10)
			n += 1
	f.seek_end()
	var line := JSON.stringify(entry, "", false) + "\n"
	f.store_string(line)
	n += line.to_utf8_buffer().size()
	f.close()
	LogbookTotals.add(t, entry)
	t.bytes = n
	_write_totals(t)
	return true


# ---- reading --------------------------------------------------------------------------------------

## `count` entries, newest first, after skipping the `skip` newest. Reads backward from the end in chunks, so a page costs about
## what it shows however long the logbook is.
func read_page(skip: int, count: int) -> Array:
	var out: Array = []
	var f := _open_log(FileAccess.READ)
	if f == null:
		return out
	var pos := f.get_length()
	var tail := PackedByteArray()  # the start of a line cut by the chunk, until the rest of it is read
	var seen := 0
	while out.size() < count and (pos > 0 or not tail.is_empty()):
		var buf := tail
		if pos > 0:
			var n := mini(CHUNK, pos)
			pos -= n
			f.seek(pos)
			buf = f.get_buffer(n)
			buf.append_array(tail)
			var cut := buf.find(10)
			if cut < 0:
				tail = buf  # no line start in this chunk yet
				continue
			tail = buf.slice(0, cut)
			buf = buf.slice(cut + 1)
		else:
			tail = PackedByteArray()
		var lines := buf.get_string_from_utf8().split("\n")
		for i in range(lines.size() - 1, -1, -1):
			var e := _parse(lines[i])
			if e.is_empty():
				continue
			if seen < skip:
				seen += 1
			elif out.size() < count:
				out.append(e)
	f.close()
	return out


func _open_log(mode: FileAccess.ModeFlags) -> FileAccess:
	jsonl_opens += 1
	return FileAccess.open(log_path(), mode)


## A line as an entry; {} for a blank, damaged or foreign line.
static func _parse(line: String) -> Dictionary:
	if line.strip_edges() == "":
		return {}
	var json := JSON.new()  # parse() reports a damaged line as a code; parse_string() would also log an engine error
	if json.parse(line) != OK or not json.data is Dictionary or not json.data.has("o"):
		return {}
	return json.data
