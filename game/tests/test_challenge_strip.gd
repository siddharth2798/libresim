extends RefCounted
## The mountain strip challenge (training/challenges.json "strip_aamby", VAAV 32): its setup against the real runway and
## against the numbers on its card, the C172's flap detents it asks for, and scripted runs through TrainingLogic (a normal
## landing scores, a late set-up, a short touchdown, a sink, an overrun end it, a long stop scores low).


func _ch() -> Dictionary:
	return ChallengeCatalog.find("strip_aamby")


func _runway(ch: Dictionary) -> TrainingSnapshot:
	var data = Paths.load_json("runways.json")
	var snap := TrainingSnapshot.new()
	if data is Dictionary:
		snap.find_runway(data.runways, str(ch.setup.airport), str(ch.setup.runway))
	return snap


## The density altitude (ft) of the setup at the runway, worked out as the flight does (fdm_node: delta_t = temp_c - 15, qnh).
func _density_altitude_ft(setup: Dictionary, elev_m: float) -> float:
	var a := AtmosphereISA.new()
	a.delta_t = float(setup.temp_c) - 15.0
	a.qnh_pa = float(setup.qnh_hpa) * 100.0
	a.update(elev_m)
	return AtmosphereISA.density_altitude(a.density) / 0.3048


func test_strip_aamby_exists_and_stop_line_is_on_the_runway() -> String:
	var ch := _ch()
	if ch.is_empty():
		return "strip_aamby is missing from challenges.json"
	var snap := _runway(ch)
	if snap.rw.is_empty():
		return "VAAV %s is not in runways.json" % ch.setup.runway
	var length := float(snap.rw.length)
	if length < 1100.0 or length > 1300.0:
		return "the strip is about 1,200 m, runways.json says %.0f" % length
	var stop := float(ch.stop_m)
	if stop < 0.5 * length or stop > length - 200.0:
		return "the red line (%.0f m) should be past the middle and 200 m short of the end of %.0f m" % [stop, length]
	var elev_ft := Units.m_to_ft(float(snap.rw.elev))
	if absf(elev_ft - 2260.0) > 80.0:
		return "the card says 2,260 ft, the runway is at %.0f ft" % elev_ft
	var grade_stop: Dictionary = ch.grades.filter(func(g): return g.name == "stop_along")[0]
	if float(grade_stop.ok[1]) > stop:
		return "the stopping grade must not accept a stop past the red line"
	return ""


func test_strip_aamby_card_numbers_match_the_sim() -> String:
	var ch := _ch()
	var snap := _runway(ch)
	if ch.is_empty() or snap.rw.is_empty():
		return "no strip_aamby or no runway"
	var da := _density_altitude_ft(ch.setup, float(snap.rw.elev))
	var re := RegEx.new()
	re.compile("density altitude (?:is )?(?:about )?([0-9],[0-9]{3}) ft")
	var found := 0
	for text in [str(ch.summary), str(ch.goal)]:
		for m in re.search_all(text):
			found += 1
			var said := float(m.get_string(1).replace(",", ""))
			if absf(said - da) > 120.0:
				return "the card says density altitude %.0f ft, the sim's air is %.0f ft (temp_c %s, qnh %s at %.0f m)" % [said, da, ch.setup.temp_c, ch.setup.qnh_hpa, snap.rw.elev]
	if found == 0:
		return "the card should state the density altitude"
	# the wind: a headwind on the chosen runway, a crosswind inside the C172's 15 kt demonstrated value even in the gusts
	var rel := deg_to_rad(float(ch.setup.wind_dir_deg) - float(snap.rw.hdg))
	var head := float(ch.setup.wind_kt) * cos(rel)
	var cross := absf(float(ch.setup.gust_kt) * sin(rel))
	if head < 8.0 or cross > 15.0:
		return "wind %s/%s on a %.0f deg runway: headwind %.1f kt, gust crosswind %.1f kt" % [ch.setup.wind_dir_deg, ch.setup.wind_kt, snap.rw.hdg, head, cross]
	# the air start sits on the 3 deg path (a start well below it would begin in sink and start with a low-approach abort)
	var gp := rad_to_deg(atan2(Units.ft_to_m(float(ch.setup.air_ft)) - TrainingMarkers.TCH, float(ch.setup.air_nm) * 1852.0))
	if gp < 2.8 or gp > 3.4:
		return "the air start is on a %.2f deg path, wanted 3" % gp
	# the weight: under the C172's 2,550 lb limit (fuel at 6 lb/gal, 80 kg copilot, 20 kg baggage on top of the pilot and the empty weight)
	var fuel_lb := float(ch.setup.fuel_gal) * 6.0
	if fuel_lb + (float(ch.setup.copilot_kg) + float(ch.setup.baggage_kg)) * 2.20462 > 600.0:
		return "the payload is too heavy for a C172 landing weight"
	return ""


func test_strip_aamby_flap_detents_are_the_ones_the_card_names() -> String:
	var cfg = JSON.parse_string(FileAccess.get_file_as_string("res://aircraft/c172/config.json"))
	var flaps: Array = cfg.controls.flaps
	if flaps.size() != 4 or float(flaps[2].deg) != 20.0 or float(flaps[3].deg) != 30.0:
		return "flap detent 2 should be 20 deg and 3 should be 30 deg: %s" % [flaps]
	var cfg_step: Array = _ch().steps[0].done.filter(func(c): return c[0] == "flaps")
	if cfg_step.size() != 1 or int(cfg_step[0][2]) != 2:
		return "the Configure step asks for detent 2 (20 deg): %s" % [cfg_step]
	return ""


## Feed scripted snapshots through TrainingLogic. Returns {finished, aborted, score}.
func _fly(seq: Array) -> Dictionary:
	var ch := _ch()
	var run := TrainingLogic.new_run(ch)
	var base := {"ias": 66.0, "gs": 60.0, "agl": 300.0, "vs": -300.0, "wow": 0.0, "along": -1800.0, "dist": 1800.0, "rem": 3000.0, "cross": 0.0,
		"flaps": 2.0, "gp_dev": 0.0, "mark": 0.0}
	var out := {"finished": false, "aborted": {}, "score": {}}
	for s in seq:
		var snap := base.duplicate()
		snap.merge(s[0], true)
		var ev := TrainingLogic.step(run, snap, s[1])
		out.finished = out.finished or ev.finished
		if not ev.aborted.is_empty():
			out.aborted = ev.aborted
			break
	if out.finished:
		out.score = ChallengeScore.score(run)
	return out


func _good() -> Array:
	return [[{}, 3.5],  # flaps 20, 66 kt: configured
		[{"along": -10.0, "dist": 10.0, "agl": 60.0, "rem": 1200.0}, 0.2],  # short final
		[{"wow": 1.0, "agl": 0.0, "vs": -200.0, "td_sink": 200.0, "along": 220.0, "dist": 0.0, "rem": 970.0, "ias": 52.0, "gs": 40.0, "cross": 1.0}, 0.2],  # touchdown
		[{"wow": 1.0, "agl": 0.0, "gs": 1.0, "along": 400.0, "dist": 0.0, "rem": 790.0, "ias": 0.0}, 1.2]]  # stopped for a second: the challenge ends


func test_strip_aamby_normal_landing_scores_well() -> String:
	var r := _fly(_good())
	if not r.finished:
		return "a landing at 220 m, stopped at 400 m, should finish: %s" % [r.aborted]
	if int(r.score.total) < 850:
		return "a good landing should score 850 or more, got %d" % r.score.total
	return ""


func test_strip_aamby_long_stop_scores_low() -> String:
	var seq := _good()
	seq[3][0].merge({"along": 640.0, "rem": 556.0}, true)  # just inside the red line (650 m): in the grade's ok band, not good
	var near := _fly(seq)
	seq[3][0].merge({"along": 700.0, "rem": 496.0}, true)  # past the red line
	var past := _fly(seq)
	if not near.finished or not past.finished:
		return "stopping long still finishes the run"
	if int(past.score.total) >= int(near.score.total) or int(past.score.total) > 800:
		return "stopping past the red line must score lower (%d against %d) and under 3 stars" % [past.score.total, near.score.total]
	return ""


func test_strip_aamby_aborts() -> String:
	var late := _fly([[{"flaps": 0.0, "ias": 75.0, "dist": 500.0, "along": -500.0}, 1.5]])  # no flaps at 500 m
	if str(late.aborted.get("reason", "")).find("set up") < 0:
		return "no flaps and 75 kt at 500 m should end 'not set up': %s" % [late.aborted]
	var short := _fly([[{}, 3.5], [{"along": -10.0, "dist": 10.0, "agl": 60.0}, 0.2], [{"wow": 1.0, "agl": 0.0, "along": -30.0, "dist": 30.0}, 0.5]])
	if str(short.aborted.get("reason", "")).find("short") < 0:
		return "a touchdown 30 m short should end it: %s" % [short.aborted]
	var sink := _fly([[{}, 3.5], [{"agl": 200.0, "vs": -1500.0, "along": -900.0, "dist": 900.0}, 3.5]])
	if str(sink.aborted.get("reason", "")).find("sinking") < 0:
		return "1,500 fpm of sink at 200 ft for 3.5 s should end it: %s" % [sink.aborted]
	var seq := _good()
	seq[3][0].merge({"gs": 12.0, "along": 1190.0, "rem": -5.0}, true)  # still rolling past the end
	seq[3][1] = 0.5
	var over := _fly(seq)
	if str(over.aborted.get("reason", "")).find("end of the runway") < 0:
		return "rolling off the end should end it: %s" % [over.aborted]
	var float_off := _fly([[{}, 3.5], [{"along": -10.0, "dist": 10.0, "agl": 60.0}, 0.2], [{"agl": 50.0, "along": 1100.0, "dist": 0.0, "rem": 95.0}, 1.5]])
	if str(float_off.aborted.get("reason", "")).find("floated") < 0:
		return "still flying 95 m from the end should end 'floated': %s" % [float_off.aborted]
	return ""
