class_name ChallengeResolve
extends RefCounted
## A challenge as written in training/challenges.json, turned into the plain lesson-schema dictionary the rest of the game reads
## (TrainingLogic, the HUD, the session, the scripted pilot). The data says the scenario in real terms; this works out the rest
## from the sim's own sources, so a card can never disagree with the setup:
##   setup      wind {head_kt, cross_kt, side} (direction from the runway's true heading) and da_ft (temp_c from it): ChallengeSetup
##   vars       named numbers, in order, each a number or an expression over what came before. In scope from the start:
##              the aircraft's vso, vref, roll, ld (ChallengeAircraft), the setup's numbers and facts (ChallengeSetup: headwind_kt,
##              xwind_kt, wind_kt, gust_kt, da_ft, elev_ft, runway_m, sigma, tas_pct ...), ld_here / roll_here (the book landing
##              distance / roll in the air of this runway: ld / sigma), then the file's shared vars, then the challenge's own.
##   mark_m, stop_m, condition values, grade bands, a rule's "for": numbers or expressions (ChallengeExpr)
##   texts      {name} / {name:step} filled from the same values (title, summary, goal, learn, steps, rules, grades ...)
##   abort, grades   shared rules and grades (ChallengeRules), step ids and roles in a rule's steps
##   per_aircraft    the changes for one aircraft (ChallengeRules.variant): resolve(raw, "a320", ...) gives that aircraft's challenge
## The result has the old schema only: no vars, shared references, step ids or roles, wind block or per_aircraft.
## resolve() returns {entry, errors}: errors (ChallengeValidate and everything above) are sentences; with any, entry is unusable.
## Pure functions.


static func resolve(raw: Dictionary, aircraft_id: String, shared: Dictionary, runways: Array) -> Dictionary:
	var errs := []
	var id := str(raw.get("id", "?"))
	var v := ChallengeRules.variant(raw, aircraft_id, errs)
	var ch: Dictionary = v.raw
	ChallengeValidate.check_raw(ch, errs)
	var setup_raw: Dictionary = ch.get("setup", {})
	var rw := runway_of(runways, setup_raw)
	var sr := ChallengeSetup.resolve(setup_raw, rw, errs, id)
	var scope := _scope(sr.facts, aircraft_id)
	_vars(shared.get("vars", {}), ch.get("vars", {}), scope, errs, id)
	var entry := {}
	for k in ch:
		if not k in ["vars", "setup", "abort", "grades", "steps"]:
			entry[k] = ch[k].duplicate(true) if ch[k] is Array or ch[k] is Dictionary else ch[k]
	entry.setup = sr.setup
	for k in ["mark_m", "stop_m"]:
		if ch.has(k):
			entry[k] = ChallengeExpr.number(ch[k], scope.nums, errs, "%s %s" % [id, k])
			scope.nums[k] = entry[k]
			scope.texts[k] = entry[k]
	var steps: Array = ChallengeRules.patch_list(_dup(ch.get("steps", [])), v.patches.get("steps", {}), "id", errs, id + " steps")
	var abort := ChallengeRules.patch_list(ChallengeRules.expand_abort(ch.get("abort", []), shared, errs, id), v.patches.get("abort", {}), "id", errs, id + " abort", true)
	var grades := ChallengeRules.patch_list(ChallengeRules.expand_grades(ch.get("grades", []), shared, errs, id), v.patches.get("grades", {}), "name", errs, id + " grades")
	entry.abort = _abort(abort, steps, scope.nums, errs, id)
	entry.grades = _grades(grades, scope.nums, errs, id)
	entry.steps = _steps(steps, scope.nums, errs, id)
	for k in ["abort", "grades", "steps"]:  # texts last: every number they name is settled
		entry[k] = _render(entry[k], scope.texts, errs, "%s %s" % [id, k])
	for k in ["title", "summary", "goal", "learn", "incomplete", "crash_tip"]:
		if entry.has(k):
			entry[k] = _render(entry[k], scope.texts, errs, "%s %s" % [id, k])
	ChallengeValidate.check_entry(entry, rw, errs)
	return {"entry": entry, "errors": errs}


## {hdg, elev, length, width} of the runway the setup names, {} when it is not in `runways`.
static func runway_of(runways: Array, setup: Dictionary) -> Dictionary:
	var snap := TrainingSnapshot.new()
	snap.find_runway(runways, str(setup.get("airport", "")), str(setup.get("runway", "")))
	return snap.rw


## {nums: the names expressions see, texts: the names texts see (numbers and words)}.
static func _scope(facts: Dictionary, aircraft_id: String) -> Dictionary:
	var nums := {}
	var refs := ChallengeAircraft.refs(aircraft_id)
	for k in refs:
		nums[k] = refs[k]
	var texts := {}
	for k in facts:
		if facts[k] is float:
			nums[k] = facts[k]
		texts[k] = facts[k]
	if refs.has("ld") and facts.has("sigma"):
		nums.ld_here = refs.ld / float(facts.sigma)
	if refs.has("roll") and facts.has("sigma"):
		nums.roll_here = refs.roll / float(facts.sigma)
	texts.merge(nums, true)
	return {"nums": nums, "texts": texts}


## The shared vars, the challenge's own over them (same name: the challenge's value, the shared position), into scope.
static func _vars(shared: Dictionary, own: Dictionary, scope: Dictionary, errs: Array, id: String) -> void:
	var all: Dictionary = shared.duplicate()
	all.merge(own, true)
	for k in all:
		if scope.nums.has(k):
			errs.append("%s vars: '%s' is already a built-in value (aircraft: vso vref roll ld; setup facts; see ChallengeResolve)" % [id, k])
			continue
		var x := ChallengeExpr.number(all[k], scope.nums, errs, "%s vars.%s" % [id, k])
		scope.nums[k] = x
		scope.texts[k] = x


static func _abort(items: Array, steps: Array, nums: Dictionary, errs: Array, id: String) -> Array:
	var out := []
	for i in items.size():
		var r: Dictionary = items[i].rule
		var at := "%s abort[%d]" % [id, i]
		if r.has("steps"):
			r.steps = ChallengeRules.step_range(r.steps, steps, errs, at)
		r.when = ChallengeExpr.conditions(r.get("when", []), nums, errs, at)
		if r.has("for"):
			r["for"] = ChallengeExpr.number(r["for"], nums, errs, at + " for")
		out.append(r)
	return out


static func _grades(items: Array, nums: Dictionary, errs: Array, id: String) -> Array:
	for i in items.size():
		var g: Dictionary = items[i]
		for k in ["good", "ok"]:
			if g.has(k):
				g[k] = ChallengeExpr.value(g[k], nums, errs, "%s grades[%d].%s" % [id, i, k])
		if g.has("weight"):
			g.weight = ChallengeExpr.number(g.weight, nums, errs, "%s grades[%d].weight" % [id, i])
	return items


## The steps without the ids and roles, their condition values resolved.
static func _steps(items: Array, nums: Dictionary, errs: Array, id: String) -> Array:
	for i in items.size():
		var st: Dictionary = items[i]
		var at := "%s steps[%d]" % [id, i]
		st.erase("id")
		st.erase("role")
		st.done = ChallengeExpr.conditions(st.get("done", []), nums, errs, at + " done")
		for key in ["warn", "track"]:
			for it in st.get(key, []):
				if it.has("when"):
					it.when = ChallengeExpr.conditions(it.when, nums, errs, at + " " + key)
	return items


static func _render(v: Variant, texts: Dictionary, errs: Array, where: String) -> Variant:
	if v is String:
		return ChallengeExpr.render(v, texts, errs, where)
	if v is Array:
		var out := []
		for x in v:
			out.append(_render(x, texts, errs, where))
		return out
	if v is Dictionary:
		var d := {}
		for k in v:
			d[k] = _render(v[k], texts, errs, where) if not k in ["when", "done"] else v[k]
		return d
	return v


static func _dup(a: Variant) -> Array:
	return (a as Array).duplicate(true) if a is Array else []
