class_name ChallengeBrief
extends RefCounted
## The texts of the Challenges page's briefing (challenges_page.gd, "briefing at a glance"), built from a resolved challenge
## (ChallengeCatalog) and the sim's own facts about its setup (ChallengeSetup.facts on the runway data). Pure statics, no
## nodes, tested headless (tests/test_challenges_page.gd).

const HOT_C := 30.0  # the air at the threshold from this temperature makes the sub line say "hot"


## The facts of a challenge's setup (headwind_kt, xwind_kt, gust_xwind_kt, wind_side, runway_hdg, temp_field_c ...):
## ChallengeSetup.facts over the runway data; only the setup's own numbers when the runway is not in the data.
static func facts(c: Dictionary) -> Dictionary:
	var s: Dictionary = c.get("setup", {})
	return ChallengeSetup.facts(s, ChallengeResolve.runway_of(SetupChecks.runways(), s))


## "Runway 28 · hot afternoon": the runway, then the time of day ("hot" when the air at the threshold is HOT_C or more).
static func sub_line(c: Dictionary, f: Dictionary) -> String:
	var s: Dictionary = c.get("setup", {})
	var bits := []
	if str(s.get("runway", "")) != "":
		bits.append("Runway %s" % s.runway)
	var when := time_word(float(s.get("time_h", 10.0)))
	if float(f.get("temp_field_c", -100.0)) >= HOT_C:
		when = "hot " + when
	bits.append(when)
	return "  ·  ".join(bits)


## "morning" (05 to 12), "afternoon" (12 to 17), "evening" (17 to 20), else "night".
static func time_word(time_h: float) -> String:
	var h := fposmod(time_h, 24.0)
	if h >= 5.0 and h < 12.0:
		return "morning"
	if h >= 12.0 and h < 17.0:
		return "afternoon"
	if h >= 17.0 and h < 20.0:
		return "evening"
	return "night"


## "15:00" from the setup's time_h.
static func clock(time_h: float) -> String:
	var mins := int(roundf(fposmod(time_h, 24.0) * 60.0)) % (24 * 60)
	return "%02d:%02d" % [mins / 60, mins % 60]


## The three tiles: [[caption, value], ...] for Sky, Time and Start. `aircraft_id` flies it: another aircraft than the first
## candidate starts at its own default distance unless its per_aircraft patch states one (as ChallengeCatalog.begin does).
static func tiles(c: Dictionary, aircraft_id := "") -> Array:
	var s: Dictionary = c.get("setup", {})
	var cands := ChallengeFit.candidates(c)
	var id := str(c.get("id", ""))
	if aircraft_id != "" and not cands.is_empty() and aircraft_id != str(cands[0]) and not "air_nm" in ChallengeCatalog.variant_setup_keys(id, aircraft_id):
		var ac := AircraftDef.load_def(aircraft_id)
		s = s.duplicate()
		s.erase("air_nm")
		if ac != null and ac.air_start().has("dist_nm"):
			s.air_nm = float(ac.air_start().dist_nm)
	return [["Sky", str(s.get("weather", "Clear"))], ["Time", clock(float(s.get("time_h", 10.0)))], ["Start", start_text(s)]]


## "3 nm final", "On final" (air start without a distance), "At a stand", "On the runway".
static func start_text(s: Dictionary) -> String:
	match str(s.get("start", "runway")):
		"air":
			return "%s nm final" % FailuresLogic.fmt(float(s.air_nm)) if s.has("air_nm") else "On final"
		"stand":
			return "At a stand"
	return "On the runway"


## The scored items, in order: the challenge's grade labels.
static func score_items(c: Dictionary) -> Array:
	return c.get("grades", []).map(func(g): return str(g.get("label", "")))


## The goal's first sentence: what the grade labels do not say (the 3°, the bar, the red line), in one line.
static func goal_line(c: Dictionary) -> String:
	var g := str(c.get("goal", "")).strip_edges()
	var cut := g.find(". ")
	return g.substr(0, cut + 1) if cut >= 0 else g


## "Your best: 640 / 1000  (2 attempts)", or "Not flown yet" for an empty entry (ChallengeScore.entry).
static func best_text(e: Dictionary) -> String:
	if e.is_empty():
		return "Not flown yet"
	return "Your best: %d / 1000  (%d attempt%s)" % [int(e.best), int(e.attempts), "" if int(e.attempts) == 1 else "s"]
