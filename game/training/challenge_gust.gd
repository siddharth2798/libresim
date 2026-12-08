class_name ChallengeGust
extends RefCounted
## Which gusts a challenge flies (world/weather.gd seed_noise, training/training_session.gd). The gust and turbulence stream of a
## challenge is seeded so every attempt sees the same air and scores compare. The key that is hashed into the seed is
## "<challenge id>|<aircraft>" by default; a challenge can pick its own stream in challenges.json:
##   "gust_seed": {"c172": 3}   the key becomes "<id>|<aircraft>|3" for that aircraft (a whole number from 0; other aircraft keep the default)
## Debug override: `--gust-seed=N` on the command line (probes and command-line flights, never a game started from the menu, which is
## interactive) replaces the data seed, to try seeds without editing data (tests/landing_probe.gd --challenge=ID --gust-seed=N).
## Pure functions.

const ARG := "gust-seed"


## The key to hand to Weather.seed_noise for challenge `ch` flown in `aircraft`.
## `args`: the command-line user arguments; `interactive`: Session.interactive() (a real player's game ignores the override).
static func key(ch: Dictionary, aircraft: String, args: PackedStringArray, interactive: bool) -> String:
	var base := "%s|%s" % [ch.get("id", ""), aircraft]
	var n := -1
	if not interactive:
		n = from_args(args)
	if n < 0:
		n = from_data(ch, aircraft)
	return base if n < 0 else "%s|%d" % [base, n]


## The seed the challenge's data states for this aircraft; -1 when it states none.
static func from_data(ch: Dictionary, aircraft: String) -> int:
	var d = ch.get("gust_seed", null)
	if d is Dictionary and d.has(aircraft) and valid(d[aircraft]):
		return int(d[aircraft])
	return -1


## The --gust-seed=N of `args`; -1 when absent or not a whole number from 0.
static func from_args(args: PackedStringArray) -> int:
	for a in args:
		var kv := a.trim_prefix("--").split("=", true, 1)
		if kv[0] == ARG and kv.size() > 1 and kv[1].is_valid_int() and int(kv[1]) >= 0:
			return int(kv[1])
	return -1


## True for a seed the data may hold: a whole number from 0.
static func valid(v: Variant) -> bool:
	return (v is int or v is float) and float(v) >= 0.0 and is_equal_approx(float(v), floorf(float(v)))
