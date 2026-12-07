extends RefCounted
## The A320 on the Challenges (the `per_aircraft.a320` blocks of training/challenges.json for xwind_pune and ils_mumbai_night): they
## resolve against the challenge data format (every metric, operator, band, step name and template checked by ChallengeValidate),
## the A320 fits the runway, the payload is a real landing weight, the air start is inside the aircraft's limits, the wind is inside
## its crosswind limit, the stable-approach and hand-flown rules are there, and no text still talks like the Cessna's.
## (File name kept from phase 1, when these were drafts in tests/a320_challenge_drafts.json.)

const IDS := ["xwind_pune", "ils_mumbai_night", "strip_aamby"]
const MLW_KG := 64500.0  # A320-200 CFM maximum landing weight (the common certified figure; the sim's data holds only MTOW 73,500 kg)
const CESSNA_WORDS := ["yoke", "RPM", "propeller", "flaps 30", "knots on the glideslope", "throttle"]


## {entry, errors}: the challenge as the A320 flies it (ChallengeCatalog.find) and the load errors that name it.
func _entry(id: String) -> Dictionary:
	var e := ChallengeCatalog.find(id, "a320")
	var errs: Array = ChallengeCatalog.errors().filter(func(m): return str(m).begins_with(id))
	if e.is_empty():
		errs.append("%s does not resolve for the a320" % id)
		return {"entry": {"setup": {}, "abort": [], "grades": [], "steps": []}, "errors": errs}
	return {"entry": e, "errors": errs}


func _patch(id: String) -> Dictionary:
	ChallengeCatalog.load_all()  # the raw data fills on load
	return ChallengeCatalog._raw_of(id).get("per_aircraft", {}).get("a320", {})


func _texts(v: Variant) -> Array:
	var out := []
	if v is String:
		out.append(v)
	elif v is Array:
		for x in v:
			out.append_array(_texts(x))
	elif v is Dictionary:
		for k in v:
			if not k in ["when", "done"]:
				out.append_array(_texts(v[k]))
	return out


func test_the_a320_variants_resolve_without_errors() -> String:
	for id in IDS:
		if _patch(id).is_empty() or not "a320" in ChallengeFit.candidates(ChallengeCatalog.find(id)):
			return "%s: no per_aircraft.a320 block, or a320 is not in its aircraft list" % id
		var res := _entry(id)
		if not res.errors.is_empty():
			return "%s: %s" % [id, res.errors]
		var left := _texts(res.entry).filter(func(t): return "{" in str(t) and not ("{n}" in str(t) or "{step}" in str(t)))
		if not left.is_empty():
			return "%s: an unfilled template: %s" % [id, left[0]]
	return ""


func test_the_a320_fits_each_runway_and_the_weights_are_landing_weights() -> String:
	var def := AircraftDef.load_def("a320")
	var empty := float(def.data.get("empty_kg", 0.0))
	if empty < 30000.0:
		return "the A320's empty mass is missing from aircraft.json"
	for id in IDS:
		var e: Dictionary = _entry(id).entry
		var fit := ChallengeFit.check(e, "a320")
		if not fit.ok:
			return "%s: the A320 does not fit: %s" % [id, fit.reasons]
		var s: Dictionary = e.setup
		var mass := empty + float(s.fuel_gal) + float(s.cabin_kg) + float(s.cargo_kg) + float(s.get("copilot_kg", 0.0)) + float(s.get("rear_kg", 0.0)) + float(s.get("baggage_kg", 0.0))
		if mass > MLW_KG or mass < empty + 3000.0:
			return "%s: landing weight %.0f kg must be under %.0f kg (MLW) and carry at least the reserve" % [id, mass, MLW_KG]
		if float(s.fuel_gal) < float(def.section("payload").get("reserve_kg", 1800.0)):
			return "%s: less fuel than the reserve" % id
	return ""


func test_the_cards_vapp_is_the_speed_the_sim_shows_for_that_weight() -> String:
	# Vls follows the square root of the weight from the performance block's reference (vref at weight_kg): the factor in the vapp
	# expression ("vref*K+additive") is sqrt(landing weight / reference weight), within the fuel burnt on the way (0.006 = 0.8 kt)
	var def := AircraftDef.load_def("a320")
	var ref_kg := float(def.section("performance").get("weight_kg", 63700.0))
	for id in IDS:
		var e: Dictionary = _entry(id).entry
		var s: Dictionary = e.setup
		var mass := float(def.data.get("empty_kg", 0.0)) + float(s.fuel_gal) + float(s.cabin_kg) + float(s.cargo_kg)
		var expr := str(_patch(id).get("vars", {}).get("vapp", ""))
		var m := RegEx.create_from_string("vref\\*([0-9.]+)").search(expr)
		if m == null:
			return "%s: the vapp expression must read vref*K + the wind additive: %s" % [id, expr]
		var k := float(m.get_string(1))
		if absf(k - sqrt(mass / ref_kg)) > 0.006:
			return "%s: Vls factor %.3f, but the weight %.0f kg gives %.3f (the card's Vapp would not be what the PFD shows)" % [id, k, mass, sqrt(mass / ref_kg)]
	return ""


func test_air_start_and_weather_are_explicit_and_inside_the_aircraft_limits() -> String:
	var def := AircraftDef.load_def("a320")
	var lim: Dictionary = AirStart.of(def).limits
	var max_xw := float(def.section("limits").get("max_crosswind_kt", 33.0))
	for id in IDS:
		var e: Dictionary = _entry(id).entry
		var s: Dictionary = e.setup
		for k in ["air_ft", "air_nm", "air_kt", "temp_c", "qnh_hpa", "wind_kt", "wind_dir_deg", "gust_kt"]:
			if not s.has(k):
				return "%s: setup lacks %s" % [id, k]
		if float(s.air_ft) < lim.alt_ft[0] or float(s.air_ft) > lim.alt_ft[1] or float(s.air_nm) < lim.dist_nm[0] or float(s.air_nm) > lim.dist_nm[1]:
			return "%s: the air start %s ft / %s nm is outside the A320's start limits %s" % [id, s.air_ft, s.air_nm, lim]
		# on the 3 degree path (318 ft per nm + the 50 ft crossing height) within 150 ft: stable on final, not a dive or a climb to it
		var path_ft := float(s.air_nm) * 318.0 + 50.0
		if absf(float(s.air_ft) - path_ft) > 150.0 and not s.has("radios"):
			return "%s: a visual start belongs on the path: %.0f ft at %.1f nm, the path is %.0f ft" % [id, s.air_ft, s.air_nm, path_ft]
		if s.has("radios") and float(s.air_ft) > path_ft:
			return "%s: an ILS start is below the glideslope so that it captures from below (%.0f ft, path %.0f ft)" % [id, s.air_ft, path_ft]
		# the crosswind component of the gust must be inside the A320's limit (33 kt, gusts included)
		var rwy_hdg := float(e.setup.get("runway_hdg_check", 0.0))
		var snap := TrainingSnapshot.new()
		snap.find_runway(SetupChecks.runways(), str(s.airport), str(s.runway))
		rwy_hdg = float(snap.rw.hdg)
		var xw := absf(float(s.gust_kt) * sin(deg_to_rad(float(s.wind_dir_deg) - rwy_hdg)))
		if xw > max_xw:
			return "%s: crosswind in the gusts %.1f kt is over the A320's %.0f kt" % [id, xw, max_xw]
	return ""


func test_hand_flown_and_stable_approach_rules_are_there() -> String:
	for id in IDS:
		var e: Dictionary = _entry(id).entry
		var kinds := {"ap": false, "flaps": false, "fast": false, "slow": false, "sink": false}
		for r in e.abort:
			for c in r.when:
				if c[0] == "ap" and c[2] == 1:
					kinds.ap = true
				if c[0] == "flaps":
					kinds.flaps = true
				if c[0] == "ias" and c[1] == ">":
					kinds.fast = true
				if c[0] == "ias" and c[1] == "<":
					kinds.slow = true
				if c[0] == "vs":
					kinds.sink = true
		for k in kinds:
			if not kinds[k]:
				return "%s: no abort rule for %s (autopilot engaged, flaps not FULL, too fast, too slow, too much sink)" % [id, k]
		# the speed rules are written against Vapp, not against fixed knots: every number is above the stall speed at this weight
		var def := AircraftDef.load_def("a320")
		var s: Dictionary = e.setup
		var mass := float(def.data.get("empty_kg", 0.0)) + float(s.fuel_gal) + float(s.cabin_kg) + float(s.cargo_kg)
		var perf := def.section("performance")
		var vs1g := float(perf.get("vso_kias", 109.4)) * sqrt(mass / float(perf.get("weight_kg", 63700.0)))  # the stall speed follows the weight
		for r in e.abort:
			for c in r.when:
				if c[0] == "ias" and float(c[2]) < vs1g * 1.1:
					return "%s: an A320 speed limit of %s kt is below 1.1 x its stall speed at this weight (%.0f kt)" % [id, c[2], vs1g]
	return ""


func test_grades_use_the_a320_bands_and_the_sims_side_load_limit() -> String:
	var xw: Dictionary = _entry("xwind_pune").entry
	var by := {}
	for g in xw.grades:
		by[g.name] = g
	# the gear's side load is judged by the slip angle (heading against track at touchdown, damage.side_damage_deg: 6 degrees
	# for the A320, fdm/damage.gd slip_deg); the bands stay inside it
	var side_deg := float(AircraftDef.load_def("a320").section("damage").side_damage_deg)
	if float(by.td_crab.ok[1]) > side_deg or float(by.td_crab.good[1]) > float(by.td_crab.ok[1]):
		return "td_crab: the ok band must stay inside the %.1f degrees at which the gear is damaged: %s" % [side_deg, by.td_crab]
	var hard_fpm := float(AircraftDef.load_def("a320").section("damage").hard_landing_ms) * 196.85
	if float(by.td_sink.ok[1]) > hard_fpm:
		return "td_sink: the ok band must stay under the sim's hard landing (%.0f ft/min, damage.hard_landing_ms): %s" % [hard_fpm, by.td_sink]
	if float(by.td_along.good[0]) < 250.0 or float(by.td_along.good[1]) > 650.0:
		return "td_along: an airliner aims for the 300 to 600 m zone: %s" % [by.td_along]
	for id in IDS:
		for t in _texts(_entry(id).entry):
			for w in CESSNA_WORDS:
				if w.to_lower() in str(t).to_lower():
					return "%s: a Cessna word '%s' in the A320 text: %s" % [id, w, t]
	return ""


func test_the_light_aamby_strip_keeps_a_stop_line_and_a_margin_inside_the_runway() -> String:
	var e: Dictionary = _entry("strip_aamby").entry
	var fit := ChallengeFit.check(e, "a320")
	var length: float = fit.has.length_m
	if not "stop_line" in e.get("marks", []) or float(e.stop_m) <= 0.0 or float(e.stop_m) > length * 0.88:
		return "the red line must be inside the runway with at least 12 %% of it beyond (the sim stopped the light A320 at 795 to 971 m of 1,196): stop_m %s of %s" % [e.get("stop_m"), length]
	var m: Dictionary = e.fit
	if float(m.landing_m) > float(e.stop_m) or float(m.landing_m) * float(m.get("safety_factor", 1.0)) > length or float(m.get("safety_factor", 1.0)) < 1.1:
		return "the measured distance %s m x margin %s must be inside the runway and the red line not before it: %s" % [m.landing_m, m.get("safety_factor"), e.stop_m]
	if e.setup.air_kt != 160.0 or float(e.setup.fuel_gal) > 3000.0 or float(e.setup.cabin_kg) > 1500.0:
		return "a light A320: little fuel and a few passengers: %s" % [e.setup]
	if not "autobrake MAX" in str(e.goal) + str(e.crash_tip) or not "hand" in str(e.summary):
		return "the card says light weight, hand-flown, max autobrake and reverse"
	return ""


func test_the_fit_credits_the_variants_weight_and_its_measured_distance_but_not_for_the_book_rule() -> String:
	var def := AircraftDef.load_def("a320")
	var perf := def.section("performance")
	if absf(ChallengeFit.weight_scale(perf, 0.0) - 1.0) > 1e-6 or ChallengeFit.weight_scale(perf, 20000.0) != 0.6 or ChallengeFit.weight_scale(perf, 200000.0) != 1.5:
		return "no weight stated: 1; the scale is clamped to 0.6 .. 1.5"
	if absf(ChallengeFit.weight_scale(perf, 31850.0) - 0.6) > 1e-6 or absf(ChallengeFit.weight_scale(perf, 47775.0) - 0.75) > 1e-6:
		return "the landing distance follows the weight in proportion"
	var fit := ChallengeFit.check(ChallengeCatalog.find("strip_aamby"), "a320")
	if not fit.ok or not fit.needs.measured or absf(fit.needs.weight_kg - 46477.0) > 5.0 or fit.needs.required_m > fit.has.length_m:
		return "the light A320 fits Aamby by its measured distance: %s" % [fit]
	# the dispatch rule (book distance x 1.67 / sigma) with the weight credited still refuses it: the measured block is the exception
	var p: Dictionary = perf.duplicate()
	p.landing_distance_m = float(p.landing_distance_m) * ChallengeFit.weight_scale(perf, fit.needs.weight_kg)
	var dispatch := ChallengeFit.required_m(p, fit.needs.sigma)
	var at_ref := ChallengeFit.required_m(perf, fit.needs.sigma)
	if dispatch <= fit.has.length_m or dispatch >= at_ref:
		return "dispatch rule at 46.5 t: %.0f m, needs more than the runway (%.0f m) and less than at the reference weight (%.0f m)" % [dispatch, fit.has.length_m, at_ref]
	for id in ["xwind_pune", "ils_mumbai_night"]:  # the weight credit leaves Pune and Mumbai fitting
		var f := ChallengeFit.check(ChallengeCatalog.find(id), "a320")
		if not f.ok or f.needs.measured or f.needs.weight_scale >= 1.0:
			return "%s: the stated weight is credited (scale %.2f), no measured block: %s" % [id, f.needs.weight_scale, f]
	return ""


## Start `id` as the picker does (the listed Cessna entry, the A320 chosen), run `then`, give the Free-flight setup back.
func _in_a320(id: String, then: Callable) -> String:
	var keep_setup: Dictionary = Session.setup.duplicate(true)
	var keep_backup: Dictionary = Session._lesson_backup.duplicate(true)
	Session._lesson_backup = {}
	Session.setup.aircraft = "c172"
	ChallengeCatalog.begin(ChallengeCatalog.find(id), "a320")
	var err: String = then.call()
	Session.end_lesson()
	Session.setup = keep_setup
	Session._lesson_backup = keep_backup
	return err


func test_begin_keeps_the_a320_variants_own_payload_air_start_and_weather() -> String:
	return _in_a320("xwind_pune", func() -> String:
		var s: Dictionary = Session.setup
		if s.aircraft != "a320" or s.fuel_gal != 4500.0 or s.cabin_kg != 10500.0 or s.cargo_kg != 1500.0:
			return "the variant's payload (4,500 kg fuel, 10,500 cabin, 1,500 cargo), not the Cessna's 17 gal or the A320 defaults: %s" % [s]
		if s.air_ft != 1650.0 or s.air_nm != 5.0 or s.air_kt != 160.0:
			return "the variant's air start (1,650 ft, 5 nm, 160 kt), not the Cessna's 80 kt: %s %s %s" % [s.air_ft, s.air_nm, s.air_kt]
		if int(s.wind_kt) != 22 or s.gust_kt != 28.0 or s.turbulence != 0.15:
			return "the A320's own weather: %s kt gusting %s turbulence %s" % [s.wind_kt, s.gust_kt, s.turbulence]
		return "")


func test_an_aircraft_without_a_variant_gets_its_own_defaults_not_the_cessnas_payload() -> String:
	var keep_setup: Dictionary = Session.setup.duplicate(true)
	var keep_backup: Dictionary = Session._lesson_backup.duplicate(true)
	Session._lesson_backup = {}
	var ch := ChallengeCatalog.find("xwind_pune").duplicate(true)
	ch.id = "fake_no_variant"  # not in the file: no per_aircraft block, the Cessna's numbers must not reach the A320
	ChallengeCatalog.begin(ch, "a320")
	var def := AircraftDef.load_def("a320")
	var d: Dictionary = def.section("payload").get("defaults", {})
	var err := ""
	if float(Session.setup.fuel_gal) != float(d.get("fuel_gal", 0.0)) or float(Session.setup.air_kt) != float(AirStart.of(def).kias):
		err = "the A320's own defaults (fuel %s, air start %s kt), got %s / %s" % [d.get("fuel_gal"), AirStart.of(def).kias, Session.setup.fuel_gal, Session.setup.air_kt]
	Session.end_lesson()
	Session.setup = keep_setup
	Session._lesson_backup = keep_backup
	return err


func test_the_running_challenge_is_the_one_resolved_for_the_aircraft_flying_it() -> String:
	var a320_err := _in_a320("xwind_pune", func() -> String:
		var cur := TrainingLogic.current()
		if cur.is_empty() or int(cur.setup.wind_kt) != 22 or not cur.summary.contains("A320"):
			return "current() is the A320 variant (22 kt wind): %s" % [cur.get("setup", {}).get("wind_kt")]
		if not cur.abort.any(func(r): return r.when.any(func(c): return c[0] == "ap")):
			return "the A320 variant's hand-flown rule is in the running challenge"
		return "")
	if a320_err != "":
		return a320_err
	var keep_setup: Dictionary = Session.setup.duplicate(true)
	var keep_backup: Dictionary = Session._lesson_backup.duplicate(true)
	Session._lesson_backup = {}
	Session.setup.aircraft = "c172"
	ChallengeCatalog.begin(ChallengeCatalog.find("xwind_pune"), "c172")
	var cur := TrainingLogic.current()
	var err := "" if int(cur.get("setup", {}).get("wind_kt", 0)) == 15 else "current() for the Cessna is its own 15 kt challenge: %s" % [cur.get("setup", {}).get("wind_kt")]
	Session.end_lesson()
	Session.setup = keep_setup
	Session._lesson_backup = keep_backup
	return err
