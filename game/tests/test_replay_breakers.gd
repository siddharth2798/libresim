extends RefCounted
## The C172's circuit breakers in a replay (systems/replay_breakers.gd). Before, a replay left them as they were at its start.

const TICK := 1.0 / 120.0
const PATH := "controls/electrical/breakers/"
const FEED := "systems/electrical/feeds/"

var _saved := {}
var _aircraft: Variant = null
var _fdm: FDM
var _node: FdmNode
var _r: Replay
var _el: Electrical


func _begin(id := "c172") -> void:
	_saved = Props.dump("")
	_aircraft = Session.setup.get("aircraft", null)
	Session.setup["aircraft"] = id
	for prefix in ["failures/", PATH, FEED]:
		for p in Props.dump(prefix):
			Props.erase(p)
	for k in ["master_bat", "master_alt", "avionics"]:
		Props.set_v("controls/electrical/" + k, true)
	Props.set_v("engine/rpm", 2300.0)
	_fdm = FDM.new(AircraftDef.load_def(id))
	_fdm.set_airborne(0.0, 0.0, 1000.0, 0.0, 50.0)
	_node = FdmNode.new()
	_node.fdm = _fdm
	_r = Replay.new()
	_r.setup(_node)
	_el = Electrical.new()
	_el._ready()


func _end() -> void:
	_el.free()
	_r.free()
	_node.free()
	Props._p.clear()
	Props.restore(_saved)
	if _aircraft == null:
		Session.setup.erase("aircraft")
	else:
		Session.setup["aircraft"] = _aircraft


## Record `secs` of flight (the aircraft itself stands still), the electrical system running as in a flight.
func _fly(secs: float) -> void:
	for i in int(round(secs / TICK)):
		if i % 2 == 0:
			_el.update(2.0 * TICK)
		_r.record_tick(TICK)


func _ids() -> Array:
	return _el.breakers.list.map(func(b): return str(b.id))


func _out() -> Array:
	return _ids().filter(func(id): return Props.get_f(PATH + id, 1.0) < 0.5)


## "" when exactly `out` are out and every feed agrees with its breaker.
func _check(when: String, out: Array) -> String:
	if _out() != out:
		return "%s: out %s, expected %s" % [when, _out(), out]
	for b in _el.breakers.list:
		for c in b.get("feeds", []):
			if CircuitBreakers.feed(c) == (b.id in out):
				return "%s: feed %s is %s with %s %s" % [when, c, CircuitBreakers.feed(c), b.id, "out" if b.id in out else "in"]
	return ""


func test_a_replay_shows_every_breaker_as_it_was() -> String:
	_begin()
	var ids := _ids()
	var err := "" if ids.size() == 16 else "%d breakers" % ids.size()
	_fly(1.0)
	for id in ids:  # one after the other out, half a second each, then in again
		Props.set_v(PATH + id, 0)
		_fly(0.5)
		Props.set_v(PATH + id, 1)
		_fly(0.5)
	Props.set_v(PATH + "nav_lt", 0)  # and this one is out at the end of the flight
	_fly(1.0)
	var live := _check("live", ["nav_lt"])
	if err == "":
		err = live
	if not _r.start_replay(60.0):
		err = "start_replay refused"
	for i in ids.size():
		if err == "":
			_r.seek(1.0 + i + 0.3)
			err = _check("replay, %s out" % ids[i], [ids[i]])
		if err == "":
			_r.seek(1.0 + i + 0.8)
			err = _check("replay, %s in again" % ids[i], [])
	if err == "":  # backwards, and a click during the replay does not stay
		_r.seek(1.3)
		Props.set_v(PATH + "flap", 0)
		_r._process(0.0)
		err = _check("back at the first", [ids[0]])
	_r.stop_replay()
	if err == "":
		err = _check("back to the live flight", ["nav_lt"])
	_end()
	return err


func test_taking_control_keeps_the_breakers_of_that_moment() -> String:
	_begin()
	_fly(1.0)
	Props.set_v(PATH + "flap", 0)
	Props.set_v(PATH + "radio_1", 0)
	_fly(1.0)
	Props.set_v(PATH + "flap", 1)
	Props.set_v(PATH + "radio_1", 1)
	_fly(1.0)
	var err := "" if _r.start_replay(60.0) else "start_replay refused"
	_r.seek(1.5)
	_r.take_control()
	_fly(0.5)  # the electrical system runs again
	if err == "":
		err = _check("after take control", ["flap", "radio_1"])
	if err == "" and Props.get_b("systems/electrical/flaps_powered"):
		err = "the flap motor has power with its breaker out"
	if err == "" and _r.breakers.at(99.0) != _r.breakers.now():
		err = "the changes after the take-over point must be gone from the recording"
	_end()
	return err


## A recording made before the breakers were in it: the frames play, the breakers stay as they are.
func test_a_recording_without_breakers_still_plays() -> String:
	_begin()
	_fly(1.0)
	_fdm.pos_n += 50.0
	_fly(1.0)
	_r.breakers.clear()
	Props.set_v(PATH + "ldg_lt", 0)
	_el.update(TICK)
	var err := "" if _r.channels.count() == 23 + _r.channels.keys.size() else "the frame layout has grown"
	if not _r.start_replay(60.0):
		err = "start_replay refused"
	_r.seek(0.5)
	if err == "" and absf(_fdm.pos_n) > 1.0:
		err = "the frame was not played (north %.1f m)" % _fdm.pos_n
	if err == "":
		err = _check("old recording", ["ldg_lt"])
	_r.stop_replay()
	if err == "":
		err = _check("after it", ["ldg_lt"])
	_end()
	return err


func test_only_changes_are_kept_and_old_ones_go() -> String:
	_begin()
	_r.buffer = ReplayBuffer.new(_r.channels.kinds, 5.0, Replay.RATE_HZ)  # a five second recording
	_fly(20.0)
	var err := "" if _r.breakers.size() == 1 else "%d entries without a change" % _r.breakers.size()
	for i in 6:
		Props.set_v(PATH + "flap", i % 2)
		_fly(2.0)
	if err == "" and _r.breakers.size() > 4:
		err = "%d entries for a 5 s recording with a change every 2 s" % _r.breakers.size()
	if err == "" and _r.breakers.at(_r.buffer.start_time()) < 0:
		err = "the state at the oldest frame is lost"
	_r.clear()
	if err == "" and _r.breakers.size() != 0:
		err = "a restart must forget them"
	_end()
	return err


func test_an_aircraft_without_breakers_records_none() -> String:
	_begin("c208")
	_fly(1.0)
	var err := "" if _r.breakers.size() == 0 and _r.breakers.now() == -1 else "the Caravan recorded breakers"
	if not _r.start_replay(60.0):
		err = "start_replay refused"
	_r.seek(0.5)
	_r.stop_replay()
	if err == "" and not (Props.dump(PATH).is_empty() and Props.dump(FEED).is_empty()):
		err = "a Caravan replay wrote breakers"
	_end()
	return err
