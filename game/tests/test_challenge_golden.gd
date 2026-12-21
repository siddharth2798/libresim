extends RefCounted
## The guardrail of the derived challenge data (training/challenge_resolve.gd): the five challenges, resolved for the C172, equal a
## frozen copy of challenges.json as it was before the data became derived (tests/golden/challenges_c172_v1.json: setup, abort
## rules, steps, grade bands and weights, texts). Saved bests compare only while the bands and weights stand, so a difference is
## a failure unless it is listed in DELIBERATE with the reason.

const GOLDEN := "res://tests/golden/challenges_c172_v1.json"

## What was changed on purpose: challenge id -> [[path in the frozen copy, new value, why]].
## Setup keys: a challenge that did not state temp_c / qnh_hpa inherited the PILOT's Free-flight values (Session.begin_lesson
## only overrides the keys a setup sets), so the air, and the stop line derived from it, differed from pilot to pilot.
const DELIBERATE := {
	"xwind_pune": [["setup.qnh_hpa", 1012.0, "was inherited from the pilot; now the game default, stated"],
		["aircraft", ["c172", "a320", "c208"], "the A320 and Caravan variants (per_aircraft) were added: the Cessna's own challenge is unchanged"]],
	"ils_mumbai_night": [
		["aircraft", ["a320"], "the Cessna version was dropped: the Mumbai ILS is flown in the A320 only (the base entry stays the Cessna text, per_aircraft.a320 is what is flown)"],
		["setup.temp_c", 27.0, "was inherited from the pilot; a monsoon night in Mumbai is about 27 C at sea level"],
		["setup.qnh_hpa", 1004.0, "was inherited from the pilot; monsoon pressure is low, 1004 hPa"]],
	"spot_juhu": [
		["setup.temp_c", 28.0, "was inherited from the pilot; a Mumbai morning is about 28 C"],
		["setup.qnh_hpa", 1012.0, "was inherited from the pilot; the game default, stated"],
		["aircraft", ["c172", "c208"], "the Caravan variant (per_aircraft.c208) was added: the Cessna's own challenge is unchanged"],
			["gust_seed", {"c172": 3}, "the gust stream was picked by flying the probe over seeds (training/challenge_gust.gd); no effect on bands or weights"]],
	"short_konkan": [["setup.qnh_hpa", 1012.0, "was inherited from the pilot; now the game default, stated"],
		["aircraft", ["c172", "c208"], "the Caravan variant (per_aircraft.c208) was added: the Cessna's own challenge is unchanged"],
		["gust_seed", {"c172": 6}, "the gust stream was picked by flying the probe over seeds (training/challenge_gust.gd); no effect on bands or weights"]],
	"strip_aamby": [["setup.cloud_base_ft", 2000.0, "a setup's cloud base is now a height above the airport (FINDINGS F-09): 2000 ft over the 2262 ft strip is the 4300 ft AMSL deck it was"],
		["gust_seed", {"c172": 9},"the gust stream was picked by flying the probe over seeds (training/challenge_gust.gd); no effect on bands or weights"],
		["aircraft", ["c172", "a320", "c208"],"the A320 variant (per_aircraft.a320, flown light) and the Caravan variant were added: the Cessna's own challenge is unchanged"], ["summary", "A 1,200 m strip at 2,280 ft on the Sahyadri plateau, on a hot afternoon with the escarpment upwind. Density altitude is about 5,100 ft: the engine gives less, true airspeed is 8 % above indicated and the roll is longer. The wind sinks down the lee slope on final and thermals and gusts rock the aircraft. Touch down in the first 300 m and stop before the red line.",
		"the card said 2,260 ft; the threshold is 694 m = 2,277 ft in the runway data, so it is {elev_ft:10} now"]],
}


## Challenges added after the copy was frozen: id -> why. They have no saved bests from before the data became derived.
const ADDED := {"valley_leh": "Leh, 2026-12-20: written for the derived data, with the Ladakh add-on scenery"}


## Challenges flown in the A320 only: their base entry (still the Cessna's text and numbers, resolved with no variant) is compared.
const A320_ONLY := ["ils_mumbai_night"]


func _frozen() -> Array:
	var j = JSON.parse_string(FileAccess.get_file_as_string(GOLDEN))
	return j.challenges if j is Dictionary else []


## "" when equal; else the path of the first difference. Numbers match to 1e-6.
func _diff(a: Variant, b: Variant, path: String) -> String:
	if a is Dictionary and b is Dictionary:
		for k in a:
			if not b.has(k):
				return "%s.%s exists now, not in the frozen copy" % [path, k]
		for k in b:
			if not a.has(k):
				return "%s.%s is gone" % [path, k]
		for k in a:
			var d := _diff(a[k], b[k], "%s.%s" % [path, k])
			if d != "":
				return d
		return ""
	if a is Array and b is Array:
		if a.size() != b.size():
			return "%s: %d items now, %d frozen" % [path, a.size(), b.size()]
		for i in a.size():
			var d := _diff(a[i], b[i], "%s[%d]" % [path, i])
			if d != "":
				return d
		return ""
	if (a is float or a is int) and (b is float or b is int):
		return "" if absf(float(a) - float(b)) < 0.000001 else "%s: %s now, %s frozen" % [path, a, b]
	return "" if a == b else "%s: '%s' now, '%s' frozen" % [path, a, b]


func _set_path(d: Dictionary, path: String, v: Variant) -> void:
	var parts := path.split(".")
	var cur: Dictionary = d
	for i in parts.size() - 1:
		cur = cur[parts[i]]
	cur[parts[parts.size() - 1]] = v


## The change of 2026-12-18 (docs/USAGE.md "Challenges"), made to every challenge on purpose and checked here, not listed per path: a
## broken rule costs points (a "severity" on each abort rule, which changes no band or weight), the roll-out ends at a stop (the last
## step's done is gs <= 2 kt with the wheels down, held 1 s, and its text says so) and "left the runway" counts only above 15 kt
## (a taxiway turn-off at a walking pace is not leaving the runway). Takes those out of `got` and brings `want` up to them, so
## everything else (setup, bands, weights, the other rules and steps) is still compared; "" or what is wrong with `got`.
func _accept_scoring_rules(got: Dictionary, want: Dictionary) -> String:
	for r in got.abort:
		r.erase("severity")
		var when: Array = r.when
		if when.size() > 1 and _diff(when[when.size() - 1], ["gs", ">", 15], "") == "":
			when.pop_back()
	var last: Dictionary = got.steps[got.steps.size() - 1]
	var wlast: Dictionary = want.steps[want.steps.size() - 1]
	var stop := [["gs", "<=", 2], ["wow", "==", 1]]
	if _diff(last.done, stop, "done") != "" or float(last.get("hold", 0.0)) != 1.0:
		return "the last step should end at a stop (gs <= 2 kt, wheels down, held 1 s): %s" % [last]
	wlast.done = last.done
	wlast.hold = last.hold
	wlast.text = last.text
	return ""


func test_resolved_challenges_match_the_frozen_copy() -> String:
	var frozen := _frozen()
	if frozen.size() != 5:
		return "the frozen copy should hold the five challenges, found %d" % frozen.size()
	var errs := ChallengeCatalog.errors()
	if not errs.is_empty():
		return "the challenges do not resolve: %s" % errs[0]
	var frozen_ids: Array = frozen.map(func(c): return str(c.id))
	for c in ChallengeCatalog.load_all():  # a challenge added later has no frozen copy: it is listed in ADDED instead
		if not str(c.id) in frozen_ids and not ADDED.has(str(c.id)):
			return "%s is neither frozen nor listed in ADDED" % c.id
	if ChallengeCatalog.load_all().size() != frozen.size() + ADDED.size():
		return "%d challenges now, %d frozen and %d added" % [ChallengeCatalog.load_all().size(), frozen.size(), ADDED.size()]
	for want in frozen:
		var id: String = want.id
		for ch in DELIBERATE.get(id, []):
			_set_path(want, ch[0], ch[1])
		var got := ChallengeCatalog.find(id)
		if id in A320_ONLY:  # find() is the A320's challenge now: the base entry, resolved for the Cessna, is what the frozen copy guards
			var res := ChallengeCatalog.resolve_raw(ChallengeCatalog._raw_of(id), "c172")
			if not res.errors.is_empty():
				return "%s: the base entry does not resolve: %s" % [id, res.errors[0]]
			got = res.entry
		if got.is_empty():
			return "%s is missing" % id
		got = got.duplicate(true)  # the catalog's own copy is not touched
		var bad := _accept_scoring_rules(got, want)
		if bad != "":
			return "%s: %s" % [id, bad]
		var d := _diff(got, want, id)
		if d != "":
			return d
	return ""


func test_every_deliberate_change_is_real() -> String:
	# a listed change that changes nothing is stale: it would hide a later regression
	var frozen := _frozen()
	for want in frozen:
		for ch in DELIBERATE.get(want.id, []):
			var before = want.duplicate(true)
			_set_path(before, ch[0], ch[1])
			if _diff(before, want, want.id) == "":
				return "%s: the listed change to %s is the frozen value already: remove it" % [want.id, ch[0]]
	for id in DELIBERATE:
		if _frozen().filter(func(c): return c.id == id).is_empty():
			return "DELIBERATE names %s, which is not a frozen challenge" % id
	return ""


func test_the_resolved_challenge_is_the_plain_lesson_schema() -> String:
	for c in ChallengeCatalog.load_all():
		for k in ["vars", "per_aircraft", "shared"]:
			if c.has(k):
				return "%s: %s must not reach the game" % [c.id, k]
		if c.setup.has("wind") or c.setup.has("da_ft"):
			return "%s: the setup still has the derived keys" % c.id
		for r in c.abort:
			if r.has("id") or r.has("rule") or r.has("set") or r.steps[0] is String:
				return "%s: an abort rule is not plain: %s" % [c.id, r]
		for st in c.steps:
			if st.has("id") or st.has("role"):
				return "%s: a step keeps its id / role" % c.id
		for g in c.grades:
			if g.has("use") or g.good[0] is String:
				return "%s: a grade is not plain: %s" % [c.id, g]
	return ""
