extends RefCounted
## Which gusts a challenge flies (training/challenge_gust.gd, challenges.json "gust_seed", challenge_validate.gd): the default key stays
## "<id>|<aircraft>", the data seed adds its number for that aircraft only, the --gust-seed=N override wins in a non-interactive run and
## is ignored in a player's game, bad values are refused by the validator, and the shipped challenges state the seeds picked by flying
## the probe (docs/CHALLENGES-PLAN.md).

var NONE := PackedStringArray()  # no command-line arguments


func _ch(seed_data: Variant = null) -> Dictionary:
	var c := {"id": "spot_juhu", "aircraft": ["c172", "a320"]}
	if seed_data != null:
		c.gust_seed = seed_data
	return c


func _gust_errors(seed_data: Variant) -> Array:
	var errs := []
	ChallengeValidate.check_raw(_ch(seed_data), errs)
	return errs.filter(func(e): return "gust_seed" in str(e))


func test_the_default_key_is_the_challenge_and_the_aircraft() -> String:
	if ChallengeGust.key(_ch(), "c172", NONE, false) != "spot_juhu|c172":
		return "without a gust_seed the key stays the id-derived one"
	if ChallengeGust.key(_ch(), "a320", NONE, true) != "spot_juhu|a320":
		return "the aircraft is part of the default key"
	return ""


func test_a_data_seed_is_used_for_its_aircraft_only() -> String:
	var c := _ch({"c172": 7})
	if ChallengeGust.key(c, "c172", NONE, true) != "spot_juhu|c172|7":
		return "the data seed is used (also in a player's game): '%s'" % ChallengeGust.key(c, "c172", NONE, true)
	if ChallengeGust.key(c, "a320", NONE, true) != "spot_juhu|a320":
		return "an aircraft without a seed keeps the default"
	if ChallengeGust.key(_ch({"c172": 0}), "c172", NONE, true) != "spot_juhu|c172|0":
		return "seed 0 is a seed"
	if ChallengeGust.key(_ch({"c172": 7.0}), "c172", NONE, true) != "spot_juhu|c172|7":
		return "JSON numbers are floats: 7.0 is seed 7"
	return ""


func test_the_command_line_override_wins_in_a_test_and_probe_run() -> String:
	var c := _ch({"c172": 7})
	if ChallengeGust.key(c, "c172", PackedStringArray(["--challenge=spot_juhu", "--gust-seed=12"]), false) != "spot_juhu|c172|12":
		return "--gust-seed=12 replaces the data seed in a non-interactive run"
	if ChallengeGust.key(_ch(), "c172", PackedStringArray(["--gust-seed=12"]), false) != "spot_juhu|c172|12":
		return "--gust-seed=12 also picks a seed where the data has none"
	return ""


func test_a_players_game_ignores_the_override() -> String:
	var args := PackedStringArray(["--gust-seed=12"])
	if ChallengeGust.key(_ch({"c172": 7}), "c172", args, true) != "spot_juhu|c172|7":
		return "an interactive game keeps the data seed whatever the command line says"
	if ChallengeGust.key(_ch(), "c172", args, true) != "spot_juhu|c172":
		return "an interactive game keeps the default key whatever the command line says"
	return ""


func test_a_bad_override_is_ignored() -> String:
	for bad in ["--gust-seed=", "--gust-seed=x", "--gust-seed=-3", "--gust-seed=2.5", "--gust-seed"]:
		if ChallengeGust.key(_ch({"c172": 7}), "c172", PackedStringArray([bad]), false) != "spot_juhu|c172|7":
			return "'%s' must leave the data seed alone" % bad
	return ""


func test_the_validator_accepts_a_good_gust_seed_and_names_a_bad_one() -> String:
	if not _gust_errors({"c172": 3, "a320": 0}).is_empty():
		return "good seeds were refused: %s" % str(_gust_errors({"c172": 3, "a320": 0}))
	if not _gust_errors(null).is_empty():
		return "no gust_seed is fine"
	for bad in [{"c172": -1}, {"c172": 1.5}, {"c172": "3"}, {"b738": 2}, 5, [3]]:
		if _gust_errors(bad).is_empty():
			return "%s must be refused" % str(bad)
	return ""


func test_the_shipped_challenges_state_their_seeds() -> String:
	if not ChallengeCatalog.errors().is_empty():
		return "challenges.json does not validate: %s" % str(ChallengeCatalog.errors())
	for id in ["spot_juhu", "short_konkan", "strip_aamby"]:
		var ch := ChallengeCatalog.find(id)
		if ChallengeGust.from_data(ch, "c172") < 0:
			return "%s states no gust_seed for the c172" % id
	return ""
