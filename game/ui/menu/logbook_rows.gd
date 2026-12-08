class_name LogbookRows
extends RefCounted
## The text and colours of the Logbook page's table (ui/menu/logbook_page.gd): one logbook line (core/logbook_entry.gd) as the cells
## of a paper-logbook row. Pure helpers, no nodes. Two widths: the full table and a compact one (a small window or a large UI scale).
##   Date | Aircraft | From → To | Time (flight time h:mm) | Landings | Outcome (the one word) | Notes (lesson or challenge, score, stars)

const MONTHS := ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
const WIDTHS_WIDE := [150.0, 120.0, 130.0, 64.0, 80.0, 100.0]  # the first six columns; Notes takes the rest
const WIDTHS_COMPACT := [74.0, 76.0, 90.0, 40.0, 26.0, 70.0]
const HEADS := ["Date", "Aircraft", "From → To", "Time", "Landings", "Outcome", "Notes"]
const HEADS_COMPACT := ["Date", "Aircraft", "From → To", "Time", "Ldg", "Outcome", "Notes"]
const NONE := "–"

static var _ids: Array = []
static var _names := {}


## The cells of one row: Date, Aircraft, From → To, Time, Landings, Outcome, Notes.
static func cells(e: Dictionary, wide := true) -> Array[String]:
	return [date_text(str(e.get("d", "")), wide), aircraft_name(str(e.get("ac", ""))), route_text(e),
		LogbookTotals.hm(float(e.get("air", 0))), str(int(e.get("ld", 0))), str(e.get("o", "")), LogbookEntry.note(e, title_of(e))]


## "2026-12-08T14:05" as "8 Dec 2026  14:05" (the full table) or "8 Dec 2026"; the text itself when it does not parse.
static func date_text(d: String, wide := true) -> String:
	var day := d.left(10).split("-")
	if day.size() != 3 or int(day[1]) < 1 or int(day[1]) > 12:
		return d
	var out := "%d %s %s" % [int(day[2]), MONTHS[int(day[1]) - 1], day[0]]
	return out + "  " + d.substr(11, 5) if wide and d.length() >= 16 else out


static func route_text(e: Dictionary) -> String:
	var a := str(e.get("from", ""))
	var b := str(e.get("to", ""))
	return "%s → %s" % [a if a != "" else NONE, b if b != "" else NONE]


## The one word's colour: Landed green, Crashed coral, Abandoned amber (the word says it too: colour is never the only cue).
static func outcome_color(word: String) -> Color:
	match word:
		"Landed":
			return MenuTheme.OK
		"Crashed":
			return MenuTheme.BAD
		"Abandoned":
			return MenuTheme.WARN
	return MenuTheme.DIM


## What the pointer shows over a row: the whole story of the flight.
static func tooltip(e: Dictionary) -> String:
	var parts: Array[String] = ["Flight time %s of %s on the clock" % [LogbookTotals.hm(float(e.get("air", 0))), LogbookTotals.hm(float(e.get("tot", 0)))]]
	if e.has("best"):
		parts.append("softest landing %d fpm, hardest %d fpm" % [int(e.best), int(e.get("worst", e.best))])
	return "; ".join(parts)


## "Cessna 172S", "Airbus A320"...: the aircraft's short name; an aircraft that is no longer installed shows its id.
static func aircraft_name(id: String) -> String:
	if _names.has(id):
		return _names[id]
	if _ids.is_empty():
		_ids = AircraftDef.list_ids()
	var n := id.to_upper() if id != "" else NONE
	if id in _ids:
		var def := AircraftDef.load_def(id)
		n = str(def.data.get("short_name", def.display_name()))
	_names[id] = n
	return n


## The lesson's or challenge's own title ("" in a free flight or when it is gone from the game).
static func title_of(e: Dictionary) -> String:
	var id := str(e.get("id", ""))
	if id == "" or str(e.get("m", "")) == "free":
		return ""
	var t: Dictionary = ChallengeCatalog.find(id) if str(e.get("m", "")) == "challenge" else TrainingLogic.find(id)
	return str(t.get("title", ""))


## The "1–12 of 94" under the page header: flights `first`..`last` (1-based) of `total`.
static func range_text(page: int, per_page: int, total: int) -> String:
	if total <= 0:
		return ""
	return "Flights %d–%d of %d" % [page * per_page + 1, mini((page + 1) * per_page, total), total]
