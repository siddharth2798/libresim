class_name ChallengeExpr
extends RefCounted
## Numbers and texts in challenge data (training/challenges.json, see ChallengeResolve).
## A number position (a condition's value, a grade band, a var, mark_m, stop_m) holds a number or an expression string over
## the challenge's named values ("vref*0.94", "vapp-2", "round(vref + (gust_kt - wind_kt)/2)"): Godot's Expression with the
## values as variables and the built-in math functions (round, snappedf, min, max, abs, sqrt ...). Results are tidied to
## 0.01, so "vso*1.3" is 52 and not 52.00000000000001. Write a decimal point in a division (integers divide as integers).
## A text holds {name} or {name:step}: the value, rounded to `step` (default 1) with thousands commas ("{da_ft:100}" is
## "5,100"). {n} and {step} are left alone: TrainingLogic fills them into an abort reason at run time.
## Pure functions; every problem is appended to `errs` as a sentence that says where it is.

const RUNTIME_NAMES := ["n", "step"]
const NAME_RE := "^[a-z][a-z0-9_]*$"
static var _tpl: RegEx


## The number of `v` (a number or an expression over `vars`); NAN and a message in errs when it cannot be.
static func number(v: Variant, vars: Dictionary, errs: Array, where: String) -> float:
	if v is float or v is int:
		return float(v)
	if not v is String:
		errs.append("%s: a number or an expression was expected, found %s" % [where, str(v)])
		return NAN
	var e := Expression.new()
	if e.parse(v, PackedStringArray(vars.keys())) != OK:
		errs.append("%s: bad expression '%s' (%s). Known names: %s" % [where, v, e.get_error_text(), ", ".join(vars.keys())])
		return NAN
	var r = e.execute(vars.values(), null, false)
	if e.has_execute_failed() or not (r is float or r is int):
		errs.append("%s: '%s' cannot be worked out (a name it uses is not known; known: %s)" % [where, v, ", ".join(vars.keys())])
		return NAN
	return tidy(float(r))


static func tidy(x: float) -> float:
	return roundf(x * 100.0) / 100.0


## `v` with every number position resolved: a number, an expression, or an array of them.
static func value(v: Variant, vars: Dictionary, errs: Array, where: String) -> Variant:
	if v is Array:
		var out := []
		for i in v.size():
			out.append(number(v[i], vars, errs, "%s[%d]" % [where, i]))
		return out
	return number(v, vars, errs, where)


## Conditions [metric, op, value] with the value resolved (a new array; the metric and the op are kept).
static func conditions(conds: Array, vars: Dictionary, errs: Array, where: String) -> Array:
	var out := []
	for i in conds.size():
		var c = conds[i]
		if not c is Array or c.size() != 3:
			errs.append("%s: condition %d is not [metric, op, value]: %s" % [where, i, str(c)])
			out.append(c)
			continue
		out.append([c[0], c[1], value(c[2], vars, errs, "%s condition %d" % [where, i])])
	return out


## `text` with its {name} / {name:step} filled from `facts` (numbers and strings).
static func render(text: String, facts: Dictionary, errs: Array, where: String) -> String:
	if not text.contains("{"):
		return text
	if _tpl == null:
		_tpl = RegEx.new()
		_tpl.compile("\\{([a-z][a-z0-9_]*)(?::([0-9.]+))?\\}")
	var out := text
	for m in _tpl.search_all(text):
		var name := m.get_string(1)
		if name in RUNTIME_NAMES:
			continue
		if not facts.has(name):
			errs.append("%s: the text uses {%s}, which has no value (known: %s)" % [where, name, ", ".join(facts.keys())])
			continue
		var v = facts[name]
		var step := float(m.get_string(2)) if m.get_string(2) != "" else 1.0
		out = out.replace(m.get_string(), v if v is String else fmt(float(v), step))
	return out


## A number as a card shows it: rounded to `step`, thousands commas, decimals only when the step has them.
static func fmt(x: float, step := 1.0) -> String:
	var s := snappedf(x, step)
	var decimals := 0
	while decimals < 4 and absf(step * pow(10.0, decimals) - roundf(step * pow(10.0, decimals))) > 0.0001:
		decimals += 1
	var txt := ("%." + str(decimals) + "f") % absf(s)
	var dot := txt.find(".")
	var whole := txt if dot < 0 else txt.substr(0, dot)
	var tail := "" if dot < 0 else txt.substr(dot)
	var grouped := ""
	for i in whole.length():
		if i > 0 and (whole.length() - i) % 3 == 0:
			grouped += ","
		grouped += whole[i]
	return ("-" if s < 0.0 and (grouped + tail).replace("0", "").replace(",", "").replace(".", "") != "" else "") + grouped + tail

