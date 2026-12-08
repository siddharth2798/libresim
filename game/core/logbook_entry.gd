class_name LogbookEntry
extends RefCounted
## One line of a pilot's logbook (logbook.jsonl, docs/USAGE.md "Logbook"), built from a finished LogbookTracker and what the flight
## was. Short keys, about 150 to 250 bytes of compact JSON:
##   d    start, local time, "2026-12-08T14:05"          ac   aircraft id ("c172p", "a320")
##   from, to   ICAO: where it started ("" for an airborne start) and where it landed or stopped ("" when it ended in the air)
##   air  seconds airborne   tot  seconds on the clock   ld  landings   o  Landed | Crashed | Abandoned
##   m    free | lesson | challenge      id  the lesson or challenge id (only then)
##   sc   challenge score out of 1000 (a finished challenge)   st  stars 1..3 (a finished lesson or challenge)
##   best, worst  the softest and the hardest landing, sink rate in fpm (only when there was a landing)
## ctx: {date, aircraft, from, to, mode, id, score, stars, complete}


static func build(tr: LogbookTracker, ctx: Dictionary) -> Dictionary:
	var e := {"d": str(ctx.get("date", "")), "ac": str(ctx.get("aircraft", "")), "from": str(ctx.get("from", "")), "to": str(ctx.get("to", "")),
		"air": int(round(tr.air_s)), "tot": int(round(tr.total_s)), "ld": tr.landings, "o": tr.outcome(bool(ctx.get("complete", false))),
		"m": str(ctx.get("mode", "free"))}
	if str(ctx.get("id", "")) != "":
		e["id"] = str(ctx.id)
	if int(ctx.get("score", 0)) > 0:
		e["sc"] = int(ctx.score)
	if int(ctx.get("stars", 0)) > 0:
		e["st"] = int(ctx.stars)
	if not tr.sinks.is_empty():
		e["best"] = tr.sinks.min()
		e["worst"] = tr.sinks.max()
	return e


## The "Notes" column: the lesson or challenge, with its score and stars. `title` = the lesson or challenge name, if known.
static func note(e: Dictionary, title := "") -> String:
	var m := str(e.get("m", "free"))
	if m == "free" or str(e.get("id", "")) == "":
		return ""
	var name := title if title != "" else str(e.id).replace("_", " ").capitalize()
	var out := ("Challenge: " if m == "challenge" else "Lesson: ") + name
	if int(e.get("sc", 0)) > 0:
		out += " · %d" % int(e.sc)
	if int(e.get("st", 0)) > 0:
		out += " · " + "★".repeat(clampi(int(e.st), 0, 3))
	return out
