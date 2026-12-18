class_name FlightLogTraining
extends RefCounted
## The lesson / challenge side of the flight log: step changes, every abort rule that fired (a challenge keeps each as a fault that
## costs points at the end), and the result with its score items. Polled at the logger's rate from the TrainingSession node;
## it only reads. Events: step {n, title, rec}, abort {reason, step, deferred, severity}, result {kind, score, stars, base,
## deductions [{reason, points}], go_arounds, time_s, items [{label, value, unit, pct}], rec, trk}.

var emit: Callable
var ts: TrainingSession
var _step := 0
var _faults := 0  # how many of run.faults were logged
var _abort := ""
var _kind := ""


func setup(session: TrainingSession, emit_to: Callable) -> void:
	ts = session
	emit = emit_to


func active() -> bool:
	return ts != null and not ts.run.is_empty()


func restart() -> void:
	_step = 0
	_faults = 0
	_abort = ""
	_kind = ""


func poll() -> void:
	if not active():
		return
	var run: Dictionary = ts.run
	if int(run.step) != _step:
		var done := mini(int(run.step), run.lesson.steps.size()) - 1
		_step = int(run.step)
		emit.call("step", {"n": done + 1, "title": str(run.lesson.steps[maxi(done, 0)].get("title", "")), "rec": _snap(run.rec)})
	var faults: Array = run.faults
	if faults.size() < _faults:  # a go-around cleared them
		_faults = 0
	while _faults < faults.size():
		var f: Dictionary = faults[_faults]
		emit.call("abort", {"reason": str(f.reason), "step": int(f.step) + 1, "deferred": 1, "severity": str(f.get("severity", ""))})
		_faults += 1
	if not (run.aborted as Dictionary).is_empty() and str(run.aborted.reason) != _abort:
		_abort = str(run.aborted.reason)
		emit.call("abort", {"reason": _abort, "step": int(run.aborted.step) + 1, "deferred": 0})
	if ts.result_kind != _kind:
		_kind = ts.result_kind
		emit.call("result", result_fields(ts))


static func _snap(d: Dictionary) -> Dictionary:
	var out := {}
	for k in d:
		out[k] = snappedf(float(d[k]), 0.1) if not is_nan(float(d[k])) else null
	return out


## The result as event fields (also what the digest's outcome section shows).
static func result_fields(session: TrainingSession) -> Dictionary:
	var run: Dictionary = session.run
	var out := {"kind": session.result_kind, "time_s": snappedf(float(run.get("t", 0.0)), 0.1), "rec": _snap(run.rec), "trk": _tracked(run)}
	if session.result_kind == "incomplete":
		var a: Dictionary = run.aborted
		out.reason = str(a.get("reason", ""))
		return out
	var items := []
	if session.challenge:
		out.score = int(session.score.get("total", 0))
		out.stars = int(session.score.get("stars", 0))
		out.base = int(session.score.get("base", 0))  # the part marks, before the deductions
		out.deductions = (session.score.get("deductions", []) as Array).map(func(c): return {"reason": str(c.reason), "points": int(c.points)})
		out.go_arounds = int(session.score.get("go_arounds", 0))
		for it in session.score.get("items", []):
			items.append({"label": str(it.label), "value": null if is_nan(float(it.value)) else snappedf(float(it.value), 0.1), "unit": str(it.unit), "pct": roundi(float(it.frac) * 100.0)})
	else:
		var g := TrainingLogic.grade(run)
		out.stars = int(g.stars)
		for it in g.items:
			items.append({"label": str(it.label), "value": null if is_nan(float(it.value)) else snappedf(float(it.value), 0.1), "unit": str(it.unit), "pct": int(it.points) * 50})
	out.items = items
	return out


static func _tracked(run: Dictionary) -> Dictionary:
	var out := {}
	for k in run.trk:
		var v := TrainingLogic.result(run, "trk", k)
		out[k] = null if is_nan(v) else snappedf(v, 0.1)
	return out
