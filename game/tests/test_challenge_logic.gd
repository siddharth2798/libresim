extends RefCounted
## Challenge logic that the review found wrong (training/challenges.json, training_logic.gd track "when",
## training_snapshot.gd hat / td_sink, fdm/damage.gd gear_reason, training_session.gd gear_failure_reason).

const ILS := "ils_mumbai_night"


## Feed `snap` to the run for `secs` in 0.1 s frames; the first abort info, or {}.
func _fly(run: Dictionary, snap: Dictionary, secs: float) -> Dictionary:
	for i in int(roundf(secs * 10.0)):
		var ev := TrainingLogic.step(run, snap, 0.1)
		if not ev.aborted.is_empty():
			return ev.aborted
	return {}


## A stable A320 on the ILS (the Mumbai ILS is the A320's: CONF FULL, Vapp 138 kt, about 700 ft a minute down, hand-flown).
func _approach(extra: Dictionary) -> Dictionary:
	var s := {"hat": 800.0, "agl": 800.0, "alt": 820.0, "dist": 4000.0, "along": -4000.0, "loc": 0.0, "gs_dots": 0.0,
		"ils_ok": 1.0, "ias": 138.0, "vs": -700.0, "flaps": 5.0, "ap": 0.0, "wow": 0.0, "rem": 7000.0, "cross": 0.0}
	s.merge(extra, true)
	return s


## A challenge (run.defer) keeps flying after a broken rule: every fault is kept, once, and costs points at the end of the flight.
func test_challenge_fault_waits_for_the_end_of_the_flight() -> String:
	var run := TrainingLogic.new_run(ChallengeCatalog.find("spot_juhu"))
	run.defer = true
	var base := {"ias": 65.0, "gs": 60.0, "agl": 300.0, "vs": -400.0, "wow": 0.0, "along": -1500.0, "dist": 1500.0, "rem": 2600.0,
		"cross": 0.0, "mark": -1650.0, "td_sink": 200.0}
	var finished := false
	for s in [[{}, 2.0], [{"along": -10.0, "dist": 10.0, "agl": 60.0}, 0.2], [{"wow": 1.0, "agl": 0.0, "along": -30.0, "dist": 30.0}, 0.2],
			[{"wow": 1.0, "agl": 0.0, "along": -25.0, "dist": 25.0, "cross": 40.0}, 2.0], [{"wow": 1.0, "agl": 0.0, "gs": 1.0, "along": 300.0}, 1.5]]:
		var snap := base.duplicate()
		snap.merge(s[0], true)
		for i in int(roundf(float(s[1]) * 10.0)):
			var ev := TrainingLogic.step(run, snap, 0.1)
			if not ev.aborted.is_empty():
				return "a challenge must not end mid-flight on a broken rule: %s" % ev.aborted.reason
			finished = finished or ev.finished
	if run.faults.is_empty() or not str(run.faults[0].reason).contains("short"):
		return "landing short is the first fault kept: %s" % [run.faults]
	var reasons: Array = run.faults.map(func(f): return str(f.reason))
	if reasons.size() != reasons.filter(func(r): return reasons.count(r) == 1).size():
		return "each broken rule is kept once, not every frame: %s" % [reasons]
	if str(run.faults[0].get("severity", "")) != "major":
		return "landing short is a major fault: %s" % [run.faults[0]]
	if not finished:
		return "the flight goes on to its last step after a fault, and ends at a stop (step %d)" % run.step
	if not TrainingSession.standing({"wow": 1.0, "gs": 1.0}) or TrainingSession.standing({"wow": 0.0, "gs": 1.0}):
		return "standing: on the ground and stopped"
	var lesson := TrainingLogic.new_run(ChallengeCatalog.find("spot_juhu"))  # no defer (a lesson): stops at once
	_fly(lesson, base, 2.0)
	var ab := _fly(lesson, _merge(base, {"wow": 1.0, "agl": 0.0, "along": -30.0, "dist": 30.0}), 0.5)
	return "" if not ab.is_empty() else "without defer the rule should still end the run at once"


func _merge(a: Dictionary, b: Dictionary) -> Dictionary:
	var c := a.duplicate()
	c.merge(b, true)
	return c


func test_lost_ils_signal_is_not_scored_as_centred() -> String:
	var run := TrainingLogic.new_run(ChallengeCatalog.find(ILS))
	run.step = 1
	_fly(run, _approach({"loc": 1.0}), 2.0)
	var ab := _fly(run, _approach({"loc": 0.0, "gs_dots": 0.0, "ils_ok": 0.0}), 2.0)  # no signal reads 0 dots
	var avg := TrainingLogic.result(run, "trk", "loc_avg")
	if not ab.is_empty() or absf(avg - 1.0) > 0.001:
		return "2 s at 1 dot then 2 s without a signal: the average should stay 1 dot, got %.3f (%s)" % [avg, ab]
	ab = _fly(run, _approach({"loc": 0.0, "gs_dots": 0.0, "ils_ok": 0.0}), 4.0)
	return "" if str(ab.get("reason", "")).contains("lost the ILS") else "losing the ILS for 5 s should end the approach: %s" % ab


func test_ils_intercept_within_a_dot_and_gate_at_1000_ft() -> String:
	var ch := ChallengeCatalog.find(ILS)
	var run := TrainingLogic.new_run(ch)
	_fly(run, _approach({"hat": 1800.0, "agl": 1800.0, "loc": 0.8, "gs_dots": -0.6}), 3.5)
	if run.step != 1:
		return "both needles within one dot for 3 s should count as established (step %d)" % run.step
	run = TrainingLogic.new_run(ch)
	var ab := _fly(run, _approach({"hat": 1500.0, "agl": 1500.0, "loc": 1.6}), 3.0)
	if not ab.is_empty():
		return "1.6 dots at 1,500 ft is not yet a failure: %s" % ab
	ab = _fly(run, _approach({"hat": 950.0, "agl": 950.0, "loc": 1.6}), 2.0)
	if not str(ab.get("reason", "")).contains("not established"):
		return "not established by 1,000 ft above the runway should end it with that reason: %s" % ab
	return ""


func test_minimums_are_height_above_the_threshold() -> String:
	var s := TrainingSnapshot.new()
	s.set_runway(Vector2.ZERO, 270.0, 100.0, 3000.0)  # a threshold 100 m above the sea
	var hat := float(s.runway_metrics(Vector3(-1000, 0, 100.0 + Units.ft_to_m(200.0)), 270.0, 270.0, 40.0).hat)
	if absf(hat - 200.0) > 0.5:
		return "200 ft above a threshold at 100 m: hat %.1f" % hat
	for c in ChallengeCatalog.load_all():
		var conds := []
		for st in c.steps:
			conds.append_array(st.done)
		for r in c.get("abort", []):
			conds.append_array(r.when)
		for cond in conds:
			if str(cond[0]) == "alt":
				return "%s: %s is a sea-level height; use hat (above the threshold)" % [c.id, cond]
	var done: Array = ChallengeCatalog.find(ILS).steps[1].done
	return "" if _has_cond(done, "hat", "<=", 200.0) else "the ILS minimum should be 200 ft above the threshold: %s" % [done]


func _has_cond(conds: Array, metric: String, op: String, v: float) -> bool:
	return conds.any(func(c): return str(c[0]) == metric and str(c[1]) == op and is_equal_approx(float(c[2]), v))


func test_touchdown_sink_comes_from_the_damage_model() -> String:
	var had := Props.has("damage/last_touchdown")
	var keep = Props.get_v("damage/last_touchdown", {})
	Props.set_v("damage/last_touchdown", {"sink_fpm": 320.0, "kias": 55.0})
	var got := TrainingSnapshot.touchdown_sink()
	Props.set_v("damage/last_touchdown", {})
	var none := TrainingSnapshot.touchdown_sink()
	if had:
		Props.set_v("damage/last_touchdown", keep)
	else:
		Props.erase("damage/last_touchdown")
	if absf(got - 320.0) > 0.001 or none != 0.0:
		return "td_sink should read damage/last_touchdown sink_fpm (320, then 0 with none): %.1f, %.1f" % [got, none]
	for c in ChallengeCatalog.load_all():
		for st in c.steps:
			for r in st.get("record", []):
				if str(r.metric) == "vs":
					return "%s records %s from the 30 Hz vs (late after contact); use td_sink" % [c.id, r.name]
	return ""


func test_short_field_starts_with_flaps_up() -> String:
	var ch := ChallengeCatalog.find("short_konkan")
	var def := AircraftDef.load_def(str(ch.aircraft[0]))
	var sp := AirStart.spawn(def, ch.setup)
	if int(sp.flaps) != 0:
		return "the Configure step needs a start with flaps up, got flaps %d at %.0f kt" % [sp.flaps, sp.kias]
	var configure: Array = ch.steps[0].done
	return "" if _has_cond(configure, "flaps", ">=", 3.0) else "Configure should ask for full flaps: %s" % [configure]


func test_gear_failure_reason_is_the_failure_itself() -> String:
	var dm := Damage.new(AircraftDef.load_def("c172"))
	var leg := {"name": "LEFT_MAIN", "wheel": true, "mu_d": 0.0, "pos": Vector3.ZERO}
	dm._fail_gear(leg, "left main gear folded: touched down drifting sideways at 6 kt (side load)")
	dm._fail_gear({"name": "NOSE", "wheel": true, "mu_d": 0.0, "pos": Vector3.ZERO}, "nose gear overloaded (3.1 x aircraft weight)")
	dm.events.append("Tail strike — check the tail skid")
	var why := TrainingSession.gear_failure_reason(dm)
	if not why.contains("left main gear folded") or why.contains("Tail strike"):
		return "the reason should be the first gear failure, not the latest event: %s" % why
	dm.reset()
	if dm.gear_reason != "":
		return "reset should clear the gear failure reason"
	return "" if TrainingSession.gear_failure_reason(dm).ends_with(".") else "no failure message: a plain sentence"


## The probe pilot (tests/landing_aids.gd) aims where each lesson grades the touchdown, read from its data: the spot
## landing at its bar, the short field near the start, an ILS on its glideslope (not one fixed 286 m path for all). On
## the short fields the stopping point (stop_along, graded first) is not a touchdown: the wheels go in td_along's band.
func test_probe_pilot_aims_where_the_lesson_grades_touchdown() -> String:
	var path := TrainingMarkers.TCH / tan(deg_to_rad(3.0))
	var f := LandingAids.FLOAT_M
	var want := {"spot_juhu": [120.0, 150.0], "short_konkan": [20.0, 60.0], "strip_aamby": [80.0, 160.0],
		ILS: [path + f - 1.0, path + f + 1.0]}
	for id in want:
		var a := LandingAids.aim(ChallengeCatalog.find(id)) + LandingAids.FLOAT_M  # where the wheels should touch
		if a < float(want[id][0]) or a > float(want[id][1]):
			return "%s: the pilot would touch down at %.0f m, want %s" % [id, a, want[id]]
	var a := LandingAids.aim(TrainingLogic.find("landing")) + LandingAids.FLOAT_M
	return "" if a >= 150.0 and a <= 700.0 else "landing lesson: touchdown at %.0f m, outside its good band" % a


## The probe pilot's flare times the touchdown to the lesson's point: short of it the sink is no faster than reaches the
## ground there (it used to touch 12.6 m short of the Juhu bar); past the middle of the band it is put down at a mains-
## first attitude (with full flaps the 5° hold-off floated a Cessna 120 m at Konkan); near the stall neither. Short
## fields (a graded stop) get the POH roll-out; the late point is the middle of the touchdown band.
func test_probe_flare_times_the_touchdown_to_the_lesson_point() -> String:
	var normal := 60.0 + 25.0 * 4.0  # fpm at 4 ft
	var short_of := LandingAids.flare_sink(4.0, 60.0, false, 28.0, 56.0, 40.0)  # 60 m to go at 28 m/s: about 112 fpm
	if short_of >= normal or absf(short_of - 4.0 * 60.0 * 28.0 / 60.0) > 1.0:
		return "short of the point the flare should sink to reach the ground there: %.0f fpm (normal %.0f)" % [short_of, normal]
	if LandingAids.flare_sink(4.0, 600.0, false, 28.0, 56.0, 40.0) != 30.0:
		return "far short of the point the sink should not drop below 30 fpm"
	if LandingAids.flare_sink(1.0, -20.0, true, 28.0, 56.0, 40.0) < LandingAids.LATE_SINK:
		return "past the late point the flare should sink at least %.0f fpm" % LandingAids.LATE_SINK
	if LandingAids.flare_sink(4.0, 60.0, false, 28.0, 44.0, 40.0) != normal or LandingAids.late_hold(true, 44.0, 40.0):
		return "near the stall (below 1.15 Vso) the flare should neither float nor push it on"
	if LandingAids.flare_sink(12.0, 60.0, false, 28.0, 56.0, 40.0) != 60.0 + 25.0 * 12.0:
		return "above TIME_FT the round-out is unchanged"
	if not LandingAids.late_hold(true, 56.0, 40.0) or LandingAids.late_hold(false, 56.0, 40.0):
		return "only a late, fast flare should stop the hold-off at LATE_PITCH"
	var want := {"spot_juhu": [false, 151.0, 152.0], "short_konkan": [true, 59.0, 61.0], "strip_aamby": [true, 164.0, 166.0]}
	for id in want:
		var ch := ChallengeCatalog.find(id)
		var late := LandingAids.late_point(ch)
		if LandingAids.grades_stop(ch) != want[id][0] or late < float(want[id][1]) or late > float(want[id][2]):
			return "%s: stop graded %s, late point %.0f m; want %s" % [id, LandingAids.grades_stop(ch), late, want[id]]
	return "" if LandingAids.late_point(ChallengeCatalog.find(ILS)) > 1e8 else "an ILS has no late point"
