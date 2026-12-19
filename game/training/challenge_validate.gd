class_name ChallengeValidate
extends RefCounted
## The checks every challenge passes at load (ChallengeResolve runs them; the catalog keeps the messages, ChallengeCatalog.errors()).
## A message names the challenge and the place ("strip_aamby grades[2] ...") and says what is wrong and what is allowed.
## check_raw: the keys of a challenge as written (unknown keys, bad var names). check_entry: the resolved challenge against the
## runway: conditions (metrics, ops), steps, abort ranges, grades that read nothing, bands, marks inside the runway, setup keys.

const OPS := [">=", "<=", ">", "<", "==", "abs<", "abs>", "between"]
const METRICS := ["ias", "gs", "agl", "alt", "vs", "hdg", "bank", "pitch", "throttle", "rpm", "flaps", "wow", "brake", "pitch_in",
	"along", "cross", "gp", "gp_dev", "dist", "rem", "crab", "drift", "mark", "hat", "td_sink", "loc", "gs_dots", "ils_ok", "ap"]
const REDUCES := ["absmax", "max", "min", "avg", "absavg"]
const MARKS := ["spot", "stop_line"]
const TOP_KEYS := ["id", "aircraft", "title", "summary", "goal", "learn", "minutes", "setup", "markers", "marks", "mark_m", "stop_m",
	"incomplete", "crash_tip", "abort", "steps", "grades", "vars", "per_aircraft", "fit", "gust_seed"]
const REQUIRED := ["id", "aircraft", "title", "summary", "goal", "setup", "steps", "grades"]
const STEP_KEYS := ["id", "role", "title", "text", "hint", "done", "hold", "any_order", "warn", "track", "record", "gauges"]
const RULE_KEYS := ["steps", "when", "for", "reason", "tip", "severity"]
const GRADE_KEYS := ["label", "source", "name", "good", "ok", "unit", "weight"]
const SETUP_EXTRA := ["radios", "wind", "da_ft"]


static func bad_cond(c: Variant) -> bool:
	if not c is Array or c.size() != 3:
		return true
	return not str(c[1]) in OPS or not str(c[0]).trim_prefix("d_") in METRICS or (str(c[1]) == "between" and (not c[2] is Array or c[2].size() != 2))


static func check_raw(ch: Dictionary, errs: Array) -> void:
	var id := str(ch.get("id", "?"))
	for k in ch:
		if not k in TOP_KEYS:
			errs.append("%s: unknown key '%s' (allowed: %s)" % [id, k, ", ".join(TOP_KEYS)])
	for k in REQUIRED:
		if not ch.has(k):
			errs.append("%s: the key '%s' is missing" % [id, k])
	if ch.has("fit"):  # the measured landing distance of a variant (ChallengeFit.measured)
		var f = ch.fit
		if not f is Dictionary or float(f.get("landing_m", 0.0)) <= 0.0 or float(f.get("safety_factor", 1.0)) < 1.0:
			errs.append("%s fit: {landing_m: metres above 0, safety_factor: 1 or more (optional)}, got %s" % [id, str(f)])
	if ch.has("gust_seed"):  # the gust stream of an aircraft (ChallengeGust)
		var gs = ch.gust_seed
		if not gs is Dictionary:
			errs.append("%s gust_seed: {aircraft id: whole number from 0}, got %s" % [id, str(gs)])
		else:
			for a in gs:
				if not str(a) in (ch.get("aircraft", []) as Array):
					errs.append("%s gust_seed: '%s' is not one of the challenge's aircraft %s" % [id, a, str(ch.get("aircraft", []))])
				if not ChallengeGust.valid(gs[a]):
					errs.append("%s gust_seed.%s: %s is not a whole number from 0" % [id, a, str(gs[a])])
	var setup: Dictionary = ch.get("setup", {})
	for k in setup:
		if not Session.DEFAULT.has(k) and not k in SETUP_EXTRA:
			errs.append("%s setup: unknown key '%s' (a Session setup key, or %s)" % [id, k, ", ".join(SETUP_EXTRA)])
	for k in ch.get("vars", {}):
		if RegEx.create_from_string(ChallengeExpr.NAME_RE).search(str(k)) == null or str(k) in ChallengeExpr.RUNTIME_NAMES:
			errs.append("%s vars: '%s' is not a usable name (lower case letters, digits and _, not n or step)" % [id, k])
	var steps = ch.get("steps", [])
	var ids := []
	for i in (steps.size() if steps is Array else 0):
		for k in steps[i]:
			if not k in STEP_KEYS:
				errs.append("%s steps[%d]: unknown key '%s' (allowed: %s)" % [id, i, k, ", ".join(STEP_KEYS)])
		if steps[i].has("id"):  # ids and roles only exist in the data as written: the resolved steps no longer carry them
			if str(steps[i].id) in ids:
				errs.append("%s steps[%d]: the step id '%s' is used twice" % [id, i, steps[i].id])
			ids.append(str(steps[i].id))
		if steps[i].has("role") and not str(steps[i].role) in ChallengeRules.ROLES:
			errs.append("%s steps[%d]: role '%s' is not one of %s" % [id, i, steps[i].role, ", ".join(ChallengeRules.ROLES)])


## The checks of a resolved challenge (what the game reads) against its own runway.
static func entry_errors(c: Dictionary) -> Array:
	var errs := []
	check_entry(c, ChallengeResolve.runway_of(SetupChecks.runways(), c.get("setup", {})), errs)
	return errs


static func check_entry(c: Dictionary, rw: Dictionary, errs: Array) -> void:
	var id := str(c.get("id", "?"))
	var aircraft = c.get("aircraft", [])
	if not aircraft is Array or aircraft.is_empty():
		errs.append("%s: aircraft must list the aircraft ids the challenge is written for" % id)
	else:
		for a in aircraft:
			if not str(a) in AircraftDef.list_ids():
				errs.append("%s: aircraft '%s' is not installed" % [id, a])
	_setup(c.get("setup", {}), rw, id, errs)
	var names := _steps(c, id, errs)
	_abort(c, id, errs)
	_grades(c, names, id, errs)
	_marks(c, rw, id, errs)


static func _setup(s: Dictionary, rw: Dictionary, id: String, errs: Array) -> void:
	for k in ["airport", "runway", "start"]:
		if not s.has(k):
			errs.append("%s setup: '%s' is missing" % [id, k])
	if rw.is_empty():
		errs.append("%s setup: runway %s at %s is not in the runway data" % [id, s.get("runway", "?"), s.get("airport", "?")])
	for k in ["temp_c", "qnh_hpa"]:
		if not s.has(k):
			errs.append("%s setup: %s is not stated (a challenge must not inherit the pilot's)" % [id, k])
	var off := AirOffset.error(s.get("air_offset", {}))
	if off != "":
		errs.append("%s setup: %s" % [id, off])
	if float(s.get("gust_kt", 0.0)) > 0.0 and float(s.get("gust_kt", 0.0)) < float(s.get("wind_kt", 0.0)):
		errs.append("%s setup: gust_kt (%s) is below wind_kt (%s)" % [id, s.gust_kt, s.get("wind_kt", 0)])


## Step checks; returns the names the steps track ("trk:x") and record ("rec:x").
static func _steps(c: Dictionary, id: String, errs: Array) -> Array:
	var names := []
	var steps: Array = c.get("steps", [])
	if steps.is_empty():
		errs.append("%s: no steps" % id)
	for i in steps.size():
		var st: Dictionary = steps[i]
		var at := "%s steps[%d]" % [id, i]
		for k in ["title", "text", "done"]:
			if not st.has(k):
				errs.append("%s: '%s' is missing" % [at, k])
		if float(st.get("hold", 0.0)) < 0.0:
			errs.append("%s: hold is negative" % at)
		for cond in st.get("done", []):
			if bad_cond(cond):
				errs.append("%s done: bad condition %s (metrics: %s; ops: %s)" % [at, str(cond), " ".join(METRICS), " ".join(OPS)])
		for w in st.get("warn", []):
			for cond in w.get("when", []):
				if bad_cond(cond):
					errs.append("%s warn: bad condition %s" % [at, str(cond)])
		for t in st.get("track", []):
			if not str(t.get("reduce", "")) in REDUCES or not str(t.get("metric", "")) in METRICS:
				errs.append("%s track %s: reduce must be one of %s and the metric one of the snapshot metrics" % [at, str(t), ", ".join(REDUCES)])
			for cond in t.get("when", []):
				if bad_cond(cond):
					errs.append("%s track %s: bad condition %s" % [at, t.get("name", "?"), str(cond)])
			names.append("trk:" + str(t.get("name", "")))
		for r in st.get("record", []):
			if not str(r.get("metric", "")) in METRICS:
				errs.append("%s record %s: unknown metric '%s'" % [at, r.get("name", "?"), r.get("metric", "")])
			names.append("rec:" + str(r.get("name", "")))
	return names


static func _abort(c: Dictionary, id: String, errs: Array) -> void:
	var n: int = (c.get("steps", []) as Array).size()
	var rules: Array = c.get("abort", [])
	for i in rules.size():
		var r: Dictionary = rules[i]
		var at := "%s abort[%d]" % [id, i]
		for k in r:
			if not k in RULE_KEYS:
				errs.append("%s: unknown key '%s' (allowed: %s)" % [at, k, ", ".join(RULE_KEYS)])
		var rng: Array = r.get("steps", [])
		if rng.size() != 2 or int(rng[0]) < 0 or int(rng[1]) >= n or int(rng[1]) < int(rng[0]):
			errs.append("%s: step range %s is outside the %d steps (0 to %d, first <= last)" % [at, str(rng), n, n - 1])
		if (r.get("when", []) as Array).is_empty():
			errs.append("%s: a rule with no 'when' would always fire" % at)
		for cond in r.get("when", []):
			if bad_cond(cond):
				errs.append("%s: bad condition %s" % [at, str(cond)])
		if str(r.get("reason", "")) == "":
			errs.append("%s: no reason" % at)
		if float(r.get("for", 0.0)) < 0.0:
			errs.append("%s: 'for' is negative" % at)
		if r.has("severity") and not ChallengeFaults.SEVERITIES.has(str(r.severity)):
			errs.append("%s: severity '%s' is not one of %s (none = %s)" % [at, r.severity, ", ".join(ChallengeFaults.SEVERITIES.keys()), ChallengeFaults.DEFAULT])


static func _grades(c: Dictionary, names: Array, id: String, errs: Array) -> void:
	var grades: Array = c.get("grades", [])
	if grades.is_empty():
		errs.append("%s: nothing is graded" % id)
	for i in grades.size():
		var g: Dictionary = grades[i]
		var at := "%s grades[%d]" % [id, i]
		for k in g:
			if not k in GRADE_KEYS:
				errs.append("%s: unknown key '%s' (allowed: %s)" % [at, k, ", ".join(GRADE_KEYS)])
		for k in ["label", "source", "name", "good", "ok"]:
			if not g.has(k):
				errs.append("%s: '%s' is missing" % [at, k])
		if not str(g.get("source", "")) in ["rec", "trk"]:
			errs.append("%s: source must be rec or trk" % at)
		elif not ("%s:%s" % [g.get("source", ""), g.get("name", "")]) in names:
			errs.append("%s: '%s' reads nothing: no step %s '%s'" % [at, g.get("name", "?"), "records" if g.source == "rec" else "tracks", g.get("name", "?")])
		if float(g.get("weight", 1.0)) <= 0.0:
			errs.append("%s: weight must be above 0" % at)
		var good = g.get("good", [])
		var ok = g.get("ok", [])
		if not _band(good) or not _band(ok):
			errs.append("%s: good and ok are [low, high] numbers with low <= high" % at)
		elif float(ok[0]) > float(good[0]) or float(ok[1]) < float(good[1]):
			errs.append("%s: the ok band %s must contain the good band %s" % [at, str(ok), str(good)])


static func _band(b: Variant) -> bool:
	return b is Array and b.size() == 2 and not is_nan(float(b[0])) and not is_nan(float(b[1])) and float(b[0]) <= float(b[1])


static func _marks(c: Dictionary, rw: Dictionary, id: String, errs: Array) -> void:
	var marks: Array = c.get("marks", [])
	for m in marks:
		if not str(m) in MARKS:
			errs.append("%s: unknown mark '%s' (allowed: %s)" % [id, m, ", ".join(MARKS)])
	if "spot" in marks and not c.has("mark_m"):
		errs.append("%s: a spot mark needs mark_m" % id)
	if "stop_line" in marks and not c.has("stop_m"):
		errs.append("%s: a stop line needs stop_m" % id)
	for k in ["mark_m", "stop_m"]:
		if c.has(k):
			var v := float(c[k])
			if v <= 0.0 or (not rw.is_empty() and v >= float(rw.length)):
				errs.append("%s: %s = %s m is not inside the runway (0 to %s m)" % [id, k, v, rw.get("length", "?")])
