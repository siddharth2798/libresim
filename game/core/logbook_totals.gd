class_name LogbookTotals
extends RefCounted
## The small totals cache of a pilot's logbook (logbook_totals.json, docs/USAGE.md "Logbook"): what the pilot tiles and the logbook
## header show, so the growing logbook.jsonl is read only when the Logbook page opens. Pure functions over one dictionary:
##   {v, n (flights), bytes (length of the .jsonl these totals describe), air (s), tot (s), ld (landings), landed, crashed,
##    abandoned (flights by outcome), ac {aircraft id: {n, air, ld}}, last {d, ac}, soft (softest touchdown, fpm, -1 = none)}

const VERSION := 1
const OUTCOMES := ["Landed", "Crashed", "Abandoned"]


static func empty() -> Dictionary:
	return {"v": VERSION, "n": 0, "bytes": 0, "air": 0, "tot": 0, "ld": 0, "landed": 0, "crashed": 0, "abandoned": 0, "ac": {}, "last": {}, "soft": -1}


## The totals with entry `e` (a logbook line) counted; `t` is changed and returned.
static func add(t: Dictionary, e: Dictionary) -> Dictionary:
	t.n = int(t.n) + 1
	t.air = int(t.air) + int(e.get("air", 0))
	t.tot = int(t.tot) + int(e.get("tot", 0))
	t.ld = int(t.ld) + int(e.get("ld", 0))
	var o := str(e.get("o", ""))
	if o in OUTCOMES:
		var k := o.to_lower()
		t[k] = int(t[k]) + 1
	var id := str(e.get("ac", ""))
	if id != "":
		var a: Dictionary = t.ac.get(id, {"n": 0, "air": 0, "ld": 0})
		a.n = int(a.n) + 1
		a.air = int(a.air) + int(e.get("air", 0))
		a.ld = int(a.ld) + int(e.get("ld", 0))
		t.ac[id] = a
	t.last = {"d": str(e.get("d", "")), "ac": id}
	if e.has("best") and (int(t.soft) < 0 or int(e.best) < int(t.soft)):
		t.soft = int(e.best)
	return t


## Hours as the logbook writes them: "38.2 h", under an hour "24 min".
static func hours_text(seconds: float) -> String:
	if seconds < 3600.0:
		return "%d min" % int(round(seconds / 60.0))
	return "%.1f h" % (seconds / 3600.0)


## h:mm of a flight, as in a paper logbook ("1:05"); "0:00" for none.
static func hm(seconds: float) -> String:
	var m := int(round(seconds / 60.0))
	return "%d:%02d" % [floori(m / 60.0), m % 60]


static func plural(n: int, one: String, many := "") -> String:
	return "%d %s" % [n, one if n == 1 else (many if many != "" else one + "s")]


## The second line of a pilot tile: "38.2 h · 94 landings"; "" when the pilot has no flight in the logbook.
static func tile_text(t: Dictionary) -> String:
	var n := int(t.get("n", 0))
	if n <= 0:
		return ""
	var air := int(t.get("air", 0))
	var ld := int(t.get("ld", 0))
	if air < 60 and ld == 0:
		return plural(n, "flight")
	return "%s · %s" % [hours_text(air), plural(ld, "landing")]
