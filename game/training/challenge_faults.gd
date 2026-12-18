class_name ChallengeFaults
extends RefCounted
## What a broken rule costs in a challenge, and the go-around that wipes the slate (pure functions over a run, no nodes).
## A challenge never ends on a broken abort rule: every rule that fires is kept once in run.faults (training_logic.gd) and the
## flight goes on. At the end, ChallengeScore multiplies the part marks by one factor per fault (SEVERITIES; a rule's "severity" in
## challenges.json, DEFAULT when it has none), the way MSFS multiplies by the smoothness factor: a mistake shrinks the score, it
## never zeroes it, and two mistakes cost less than twice one. Only a crash or a gear failure gives no score (training_session.gd).
## A go-around before the wheels touch restarts the approach: faults, steps and measured numbers are cleared (restart_approach).

const SEVERITIES := {"minor": 0.95, "moderate": 0.85, "major": 0.70, "severe": 0.50}
const DEFAULT := "moderate"
const GA_RISE_FT := 300.0  # climb above the lowest point of the approach ...
const GA_MIN_VS := 300.0  # ... in a climb of at least this (ft/min) ...
const GA_HOLD := 3.0  # ... for this long (s): a bump in turbulence is not a go-around
const GA_LOW_FT := 1000.0  # the lowest point must have been below this height above the runway


static func severity_of(rule: Dictionary) -> String:
	var s := str(rule.get("severity", DEFAULT))
	return s if SEVERITIES.has(s) else DEFAULT


static func factor(severity: String) -> float:
	return float(SEVERITIES.get(severity, SEVERITIES[DEFAULT]))


## The part-mark total `base` (0..1000) after every fault: {total, deductions: [{reason, tip, severity, points}]}, the points of the
## deductions adding up to base - total (each is rounded off the running score, in the order the faults happened).
static func apply(base: int, faults: Array) -> Dictionary:
	var cur := float(base)
	var list := []
	for f in faults:
		var sev := severity_of(f)
		var after := cur * factor(sev)
		list.append({"reason": str(f.get("reason", "")), "tip": str(f.get("tip", "")), "severity": sev, "points": roundi(cur) - roundi(after)})
		cur = after
	return {"total": roundi(cur), "deductions": list}


## Feed one frame. True when the pilot has gone around: before touchdown (the roll-out step is not current, the wheels are up),
## a climb of GA_RISE_FT above the lowest point of the approach (itself below GA_LOW_FT) that holds a GA_MIN_VS climb for GA_HOLD s.
static func go_around(run: Dictionary, snap: Dictionary, dt: float) -> bool:
	var agl := float(snap.get("agl", 0.0))
	var ga: Dictionary = run.get("ga", {})
	if ga.is_empty():
		ga = {"low": agl, "t": 0.0}
	ga.low = minf(float(ga.low), agl)
	var before_touchdown: bool = int(run.step) < (run.lesson.steps as Array).size() - 1 and float(snap.get("wow", 0.0)) < 0.5
	var climbing := agl - float(ga.low) >= GA_RISE_FT and float(ga.low) <= GA_LOW_FT and float(snap.get("vs", 0.0)) >= GA_MIN_VS
	ga.t = float(ga.t) + dt if climbing and before_touchdown else 0.0
	run.ga = ga
	return float(ga.t) >= GA_HOLD


## The approach begins again: the first step, no measured numbers, no faults (the clock keeps running).
static func restart_approach(run: Dictionary) -> void:
	run.step = 0
	run.started = false
	run.held = 0.0
	for k in ["rec", "trk", "later", "abort_t", "fired", "cool", "ga"]:
		run[k] = {}
	run.faults = []
	run.go_arounds = int(run.get("go_arounds", 0)) + 1
