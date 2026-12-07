class_name ChallengeRules
extends RefCounted
## Shared blocks and per-aircraft variants of challenges.json, expanded into the plain lesson schema.
## "shared": {vars, abort_rules {id: rule}, abort_sets {id: [rule ids]}, grades {id: grade}} (the file's own top-level key).
## A challenge's "abort" list holds, in order, any of:
##   {"rule": "<id>", ...keys}   the shared rule with those keys replaced (reason, tip, when, for, steps)
##   {"set": "<id>", "with": {"<rule id>": {...keys}}}   every rule of the set, some with keys replaced
##   a full rule {steps, when, for, reason, tip} (optionally "id", so that a variant can patch it)
## A rule's "steps" are indices [first, last] or names: a step "id", or a step "role" ("approach", "touchdown", "rollout";
## the first step with that role at the start of the range, the last at its end). Its numbers may be names or expressions
## (ChallengeExpr). "grades" entries are {"use": "<id>", ...keys} or a full grade.
## "per_aircraft": {"<aircraft id>": patch} is a change for that aircraft (variant()): top-level keys replace; "setup" and
## "vars" merge key by key (null removes the key); "abort", "grades" and "steps" are either a list (replaces it) or
## {"<rule id | grade name | step id>": {keys} or null (remove)}.
## Pure functions; problems go to `errs`.

const ROLES := ["approach", "touchdown", "rollout"]
const PATCH_LISTS := ["abort", "grades", "steps"]


## [first, last] step indices of a rule's "steps" (ints, or names of step ids / roles).
static func step_range(rng: Array, steps: Array, errs: Array, where: String) -> Array:
	var out := []
	if rng.size() != 2:
		errs.append("%s: steps must be [first, last], found %s" % [where, str(rng)])
		return [0, 0]
	for i in 2:
		var x = rng[i]
		if x is float or x is int:
			out.append(int(x))
			continue
		var idx := -1
		for j in steps.size():
			if str(steps[j].get("id", "")) == str(x):
				idx = j
				break
		if idx < 0:
			var hits := []
			for j in steps.size():
				if str(steps[j].get("role", "")) == str(x):
					hits.append(j)
			if hits.is_empty():
				errs.append("%s: steps name '%s' is neither a step id nor a step role in use" % [where, str(x)])
				return [0, 0]
			idx = hits[0] if i == 0 else hits[hits.size() - 1]
		out.append(idx)
	return out


## The abort entries of a challenge as [{id, rule}] in order (ids are "" for a rule without one).
static func expand_abort(entries: Array, shared: Dictionary, errs: Array, where: String) -> Array:
	var lib: Dictionary = shared.get("abort_rules", {})
	var sets: Dictionary = shared.get("abort_sets", {})
	var out := []
	for i in entries.size():
		var e = entries[i]
		var at := "%s abort[%d]" % [where, i]
		if not e is Dictionary:
			errs.append("%s: a rule is a dictionary" % at)
		elif e.has("set"):
			if not sets.has(e.set):
				errs.append("%s: no shared abort set '%s' (known: %s)" % [at, e.set, ", ".join(sets.keys())])
				continue
			var with: Dictionary = e.get("with", {})
			for k in with:
				if not k in sets[e.set]:
					errs.append("%s: 'with' names rule '%s', which is not in the set '%s'" % [at, k, e.set])
			for rid in sets[e.set]:
				out.append(_lib_rule(str(rid), with.get(rid, {}), lib, errs, at))
		elif e.has("rule"):
			var over: Dictionary = e.duplicate()
			over.erase("rule")
			out.append(_lib_rule(str(e.rule), over, lib, errs, at))
		else:
			var r: Dictionary = e.duplicate(true)
			var id := str(r.get("id", ""))
			r.erase("id")
			out.append({"id": id, "rule": r})
	return out


static func _lib_rule(id: String, over: Dictionary, lib: Dictionary, errs: Array, at: String) -> Dictionary:
	if not lib.has(id):
		errs.append("%s: no shared abort rule '%s' (known: %s)" % [at, id, ", ".join(lib.keys())])
		return {"id": id, "rule": {}}
	var r: Dictionary = (lib[id] as Dictionary).duplicate(true)
	r.merge(over.duplicate(true), true)
	return {"id": id, "rule": r}


## The grades of a challenge: shared entries ({"use": id, ...keys}) filled in.
static func expand_grades(entries: Array, shared: Dictionary, errs: Array, where: String) -> Array:
	var lib: Dictionary = shared.get("grades", {})
	var out := []
	for i in entries.size():
		var g = entries[i]
		if not g is Dictionary:
			errs.append("%s grades[%d]: a grade is a dictionary" % [where, i])
		elif g.has("use"):
			if not lib.has(g.use):
				errs.append("%s grades[%d]: no shared grade '%s' (known: %s)" % [where, i, g.use, ", ".join(lib.keys())])
				continue
			var r: Dictionary = (lib[g.use] as Dictionary).duplicate(true)
			var over: Dictionary = g.duplicate(true)
			over.erase("use")
			r.merge(over, true)
			out.append(r)
		else:
			out.append(g.duplicate(true))
	return out


## `raw` changed for `aircraft_id` (its per_aircraft patch); the list patches are returned apart, to apply after expansion
## (patch_list): {raw: the challenge without per_aircraft, patches: {abort, grades, steps: {key: patch}}}.
static func variant(raw: Dictionary, aircraft_id: String, errs: Array) -> Dictionary:
	var ch: Dictionary = raw.duplicate(true)
	var all: Dictionary = ch.get("per_aircraft", {})
	ch.erase("per_aircraft")
	var patches := {}
	if not all.has(aircraft_id):
		return {"raw": ch, "patches": patches}
	var where := "%s per_aircraft.%s" % [raw.get("id", "?"), aircraft_id]
	for k in (all[aircraft_id] as Dictionary):
		var v = all[aircraft_id][k]
		if k in ["setup", "vars"]:
			if not v is Dictionary:
				errs.append("%s.%s must be a dictionary of the keys to change" % [where, k])
				continue
			var base: Dictionary = ch.get(k, {})
			for kk in v:
				if v[kk] == null:
					base.erase(kk)
				else:
					base[kk] = v[kk]
			ch[k] = base
		elif k in PATCH_LISTS and v is Dictionary:
			patches[k] = v
		else:
			ch[k] = v
	return {"raw": ch, "patches": patches}


## Apply a per_aircraft patch dictionary ({key: keys or null}) to `items`, found by `field` ("id" | "name"); the items are
## dictionaries ({id, rule} entries use `rule_of`: their inner rule gets the keys).
static func patch_list(items: Array, patch: Dictionary, field: String, errs: Array, where: String, wrapped := false) -> Array:
	var out := items
	for key in patch:
		var found := -1
		for i in out.size():
			var d: Dictionary = out[i]
			if str(d.get(field, "")) == str(key):
				found = i
				break
		if found < 0:
			errs.append("%s: no %s '%s' to change" % [where, field, key])
		elif patch[key] == null:
			out.remove_at(found)
		else:
			var target: Dictionary = out[found].rule if wrapped else out[found]
			target.merge((patch[key] as Dictionary).duplicate(true), true)
	return out
