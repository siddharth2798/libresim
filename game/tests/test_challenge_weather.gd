extends Node
## The same wind and gusts in every attempt of a challenge (world/weather.gd seed_noise, training/training_session.gd): the gust and
## turbulence stream starts from the challenge's seed at each attempt, differs between challenges and aircraft, and a free flight or
## a lesson stays random. Props are restored after each test.

const DT := 1.0 / 120.0

var _snap := {}
var _nodes: Array[Node] = []
var _keep_ac := ""


func teardown() -> void:
	for n in _nodes:
		if is_instance_valid(n):
			n.free()
	_nodes.clear()
	if not _snap.is_empty():
		Props._p = _snap
		_snap = {}
	if _keep_ac != "":
		Session.setup.aircraft = _keep_ac
		_keep_ac = ""


## A gusty, turbulent afternoon at 30 m above the ground (what the strip challenge is like).
func _weather() -> Weather:
	_snap = Props._p.duplicate(true)
	SimHold.publish(false, false)
	for k in Weather.DEFAULTS:
		Props.set_v("weather/" + k, Weather.DEFAULTS[k])
	for k in ["wind_kt", "gust_kt", "turbulence"]:
		Props.set_v("weather/" + k, {"wind_kt": 12.0, "gust_kt": 28.0, "turbulence": 0.4}[k])
	Props.set_v("weather/wind_table", [])
	Props.set_v("fdm/position_enu", Vector3(0.0, 0.0, 30.0))
	Props.set_v("fdm/agl_m", 30.0)
	Props.set_v("fdm/tas_mps", 35.0)
	Props.set_v("fdm/wingspan_m", 11.0)
	var w := Weather.new()
	w._ready()
	_nodes.append(w)
	return w


## The wind (NED) the weather publishes, every 40 ticks of `ticks`.
func _wind(w: Weather, ticks := 2400) -> Array:
	var out := []
	for i in ticks:
		w._physics_process(DT)
		if i % 40 == 0:
			var v: Vector3 = Props.get_v("environment/wind_ned", Vector3.ZERO)
			out.append([snappedf(v.x, 0.0001), snappedf(v.y, 0.0001), snappedf(v.z, 0.0001)])
	return out


func test_a_seeded_challenge_repeats_its_gusts_in_every_attempt() -> String:
	var w := _weather()
	w.seed_noise("spot_juhu|c172")
	var first := _wind(w)
	_wind(w, 777)  # the pilot flew on for a while, then pressed Try again
	w.seed_noise("spot_juhu|c172")
	var second := _wind(w)
	if first != second:
		return "two attempts of the same challenge must see the same wind and gusts"
	var distinct := {}
	for s in first:
		distinct[str(s)] = true
	return "" if distinct.size() > 20 else "the wind should gust and be turbulent (%d distinct samples)" % distinct.size()


func test_another_challenge_or_aircraft_has_other_gusts() -> String:
	var w := _weather()
	w.seed_noise("spot_juhu|c172")
	var a := _wind(w)
	w.seed_noise("xwind_pune|c172")
	var b := _wind(w)
	w.seed_noise("spot_juhu|a320")
	var c := _wind(w)
	return "" if a != b and a != c and b != c else "each challenge and aircraft has its own sequence"


func test_a_data_seed_picks_other_gusts_and_repeats_them() -> String:
	var w := _weather()
	w.seed_noise(ChallengeGust.key({"id": "spot_juhu", "gust_seed": {"c172": 3}}, "c172", PackedStringArray(), true))
	var a := _wind(w)
	w.seed_noise(ChallengeGust.key({"id": "spot_juhu", "gust_seed": {"c172": 3}}, "c172", PackedStringArray(), true))
	var again := _wind(w)
	w.seed_noise(ChallengeGust.key({"id": "spot_juhu"}, "c172", PackedStringArray(), true))
	var default := _wind(w)
	w.seed_noise(ChallengeGust.key({"id": "spot_juhu", "gust_seed": {"c172": 4}}, "c172", PackedStringArray(), true))
	var other := _wind(w)
	if a != again:
		return "the same data seed must give the same gusts"
	return "" if a != default and a != other and default != other else "each seed has its own gusts, and the default is one more"


func test_the_session_seeds_from_the_challenges_data_seed() -> String:
	_snap = Props._p.duplicate(true)
	_keep_ac = str(Session.setup.get("aircraft", "c172"))
	Session.setup.aircraft = "c172"
	var flight := Node.new()
	var w := Weather.new()
	w.name = "Weather"
	flight.add_child(w)
	var ts := TrainingSession.new()
	flight.add_child(ts)
	add_child(flight)
	_nodes.append(flight)
	ts._lesson = {"id": "spot_juhu", "gust_seed": {"c172": 5}}
	ts._seed_weather()
	if w.seeded_key != "spot_juhu|c172|5":
		return "the session seeds with the data seed: '%s'" % w.seeded_key
	ts._lesson = {"id": "spot_juhu"}
	ts._seed_weather()
	return "" if w.seeded_key == "spot_juhu|c172" else "no data seed: the id-derived key as before: '%s'" % w.seeded_key


func test_a_free_flight_stays_random() -> String:
	var w := _weather()
	if w.seeded_key != "":
		return "a new weather is not seeded"
	var a := _wind(w, 800)
	var w2 := _weather()
	var b := _wind(w2, 800)
	if a == b:
		return "two free flights must not see the same gusts"
	w.seed_noise("x")
	w.randomize_noise()
	return "" if w.seeded_key == "" else "randomize_noise() ends the repeat"


func test_the_training_session_seeds_a_challenge_and_leaves_a_lesson_random() -> String:
	_snap = Props._p.duplicate(true)  # Weather._ready() adds its default settings
	_keep_ac = str(Session.setup.get("aircraft", "c172"))
	Session.setup.aircraft = "c172"
	var flight := Node.new()
	var ui := Control.new()
	ui.name = "UI"
	flight.add_child(ui)
	var w := Weather.new()
	w.name = "Weather"
	flight.add_child(w)
	var ts := TrainingSession.new()
	flight.add_child(ts)
	add_child(flight)
	_nodes.append(flight)
	ts._lesson = TrainingLogic.find("landing")
	ts._hud = TrainingHud.new()
	ui.add_child(ts._hud)
	ts._hud.setup(ts._lesson, "off")
	ts.restart()  # a lesson
	if w.seeded_key != "" or ts.same_weather():
		return "a lesson stays random and does not claim the same weather"
	var ch := ChallengeCatalog.find("spot_juhu")
	ts.challenge = true
	ts._lesson = ch
	ts._hud.free()
	ts._hud = ChallengeHud.new()
	ui.add_child(ts._hud)
	ts._hud.setup(ch, "off")
	ts.restart()
	var want := "spot_juhu|c172|%d" % ChallengeGust.from_data(ch, "c172")  # Juhu states its gust_seed for the C172
	if w.seeded_key != want or not ts.same_weather():
		return "a challenge seeds its weather with the challenge, the aircraft and its gust seed '%s': '%s'" % [want, w.seeded_key]
	Session.setup.aircraft = "a320"
	ts.restart()
	return "" if w.seeded_key == "spot_juhu|a320" else "another aircraft, another (here default) seed: '%s'" % w.seeded_key
