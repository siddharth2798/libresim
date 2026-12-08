class_name FlightLogDigest
extends RefCounted
## The digest of a flight (<stem>.summary.json and <stem>.summary.md), built from the running numbers of flight_log_stats.gd.
## About 60 lines, under 3 KB: who / what / where, the outcome, the touchdown, the extremes, event counts and the FLAGS (each with
## the time t to look at with `tools/flightlog.py window`). The markdown is one fact per line with stable key names and every
## entity spelled out (aircraft id, airport ICAO, challenge id), so that it is also a good document for graphify.
## Pure: build() and markdown() read only their arguments.
##   info: {stem, date, game, aircraft, airport, runway, start, mode, id, title, weather, duration_s, sections, vref_kt,
##          outcome: {kind (complete | incomplete | crashed | ended | quit), reason, score, stars, items [{label, value, unit, pct}]}}


static func build(info: Dictionary, st: FlightLogStats, history: Array) -> Dictionary:
	var ex := {"vref_kt": info.get("vref_kt", 0), "ias_max_kt": _r(st.ias_max, 1), "ias_max_t": _r(st.ias_max_t, 0.1),
		"ias_min_kt": _r(st.ias_min if st.ias_min < 9000.0 else 0.0, 1), "ias_min_t": _r(st.ias_min_t, 0.1), "bank_max_deg": _r(st.bank_max, 1)}
	if not st.gate.is_empty():
		ex.gate = st.gate
		ex.approach_ias_max_kt = _r(st.app_ias_max, 1)
		ex.approach_ias_min_kt = _r(st.app_ias_min, 1)
		ex.sink_max_below_500_fpm = int(st.sink_max)
		ex.sink_max_t = _r(st.sink_max_t, 0.1)
		ex.crab_max_deg = _r(st.crab_max, 1)
		ex.drift_max_kt = _r(st.drift_max, 1)
		if st.gp_max > 0.0:
			ex.glide_path_dev_max_deg = _r(st.gp_max, 2)
		ex.unstable_s = _r(st.unstable_t, 0.1)
	if not st.stop.is_empty():
		ex.stop = st.stop
		ex.centreline_dev_max_rollout_m = _r(st.cross_roll_max, 0.1)
	var fl: Array = st.flags.duplicate()
	if st.flags_dropped > 0:
		fl.append({"t": 0.0, "code": "more_flags", "text": "%d more flags not listed" % st.flags_dropped})
	return {"stem": info.stem, "flight": {"date": info.date, "game": info.game, "aircraft": info.aircraft, "airport": info.airport,
			"runway": info.runway, "start": info.start, "mode": info.mode, "id": info.id, "title": info.title, "weather": info.weather,
			"duration_s": _r(info.duration_s, 0.1), "sections": info.sections, "dropped_rows": int(info.get("dropped_rows", 0))},
		"outcome": info.outcome, "touchdown": st.td, "extremes": ex, "events": st.counts, "flags": fl, "history": history}


static func _r(v: float, step: float) -> float:
	return snappedf(v, step)


static func json(d: Dictionary) -> String:
	return JSON.stringify(d, "", false)  # compact, keys in the order built


## One fact per line: "- key: value" under short headings.
static func markdown(d: Dictionary) -> String:
	var f: Dictionary = d.flight
	var o: Dictionary = d.outcome
	var out := PackedStringArray(["# Flight %s" % d.stem, "## Flight"])
	for k in ["date", "game", "aircraft", "airport", "runway", "start", "mode", "id", "title", "weather", "duration_s", "sections", "dropped_rows"]:
		if k != "dropped_rows" or int(f[k]) > 0:
			out.append("- %s: %s" % [k, f[k]])
	out.append("## Outcome")
	out.append("- result: %s" % o.get("kind", "ended"))
	for k in ["reason", "score", "stars", "time_s"]:
		if o.has(k):
			out.append("- %s: %s" % [k, o[k]])
	for it in o.get("items", []):
		out.append("- item %s: %s %s, %d%% of the points" % [it.label, it.value, it.get("unit", ""), int(it.get("pct", 0))])
	for h in d.history:
		out.append("- earlier attempt: %s" % h)
	out.append("## Touchdown")
	if d.touchdown.is_empty():
		out.append("- touchdown: none")
	for k in d.touchdown:
		if k != "landing":
			out.append("- td_%s: %s" % [k, d.touchdown[k]])
	out.append("## Extremes")
	for k in d.extremes:
		var v = d.extremes[k]
		out.append("- %s: %s" % [k, _flat(v) if v is Dictionary else str(v)])
	out.append("## Flags")
	if d.flags.is_empty():
		out.append("- none")
	for fl in d.flags:
		out.append("- t=%s %s: %s" % [fl.t, fl.code, fl.text])
	out.append("## Events")
	out.append("- event_counts: " + _flat(d.events))
	return "\n".join(out) + "\n"


static func _flat(v: Dictionary) -> String:
	return ", ".join(v.keys().map(func(k): return "%s=%s" % [k, v[k]]))


## The outcome of the flight from what the logger saw: a result event beats a crash beats the reason the flight ended.
static func outcome(result: Dictionary, crash: String, ended: String) -> Dictionary:
	if not result.is_empty():
		return result
	if crash != "":
		return {"kind": "crashed", "reason": crash}
	return {"kind": ended if ended != "" else "ended"}
