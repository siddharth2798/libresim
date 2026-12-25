extends Node
## The A320 callouts from the property tree to the call (aircraft/common/callout_feed.gd, gpws_player.gd): units and signs of what is
## read, no false alarm on a normal approach, the warnings a pilot can provoke, and sound in the cockpit view only.

const DT := 1.0 / 30.0
const DEPTH := 3.6  # wheels below the centre of gravity, m
const FT := 0.3048
const KT := 0.514444

var _dump := {}
var _said: Array = []
var _count := 0


func setup() -> void:
	_dump = Props.dump()


func teardown() -> void:
	Props._p.clear()  # restore() only adds
	Props.restore(_dump)


## Level at 2,000 ft over flat ground at sea level, clean, 200 kt, thrust set.
func _air(over := {}) -> void:
	Props._p.clear()
	var p := {"fdm/agl_m": 2000.0 * FT + DEPTH, "fdm/wheel_depth_m": DEPTH, "instruments/pfd/alt_ft": 2000.0, "fdm/vs_mps": 0.0, "fdm/cas_mps": 200.0 * KT,
		"fdm/groundspeed_mps": 200.0 * KT, "fdm/wow": false, "fdm/gear_pos": [0.0, 0.0, 0.0], "fdm/flap_lever": 0, "fdm/pitch_rad": 0.04, "fdm/alpha_rad": 0.05,
		"fdm/position_enu": Vector3(0, 0, 2000.0 * FT), "fdm/track_rad": 0.0, "engine/count": 2, "controls/throttle": 0.556, "controls/throttle_1": 0.556,
		"controls/throttle_2": 0.556, "fcs/alpha_prot_deg": 12.0, "controls/fcu/alt_ft": 2000.0, "environment/wind_ned": Vector3.ZERO}
	p.merge(over, true)
	for k in p:
		Props.set_v(k, p[k])
	_said = []
	_count = 0


func _landing(ra: float, over := {}) -> void:
	_air({"fdm/cas_mps": 137.0 * KT, "fdm/groundspeed_mps": 137.0 * KT, "fdm/gear_pos": [1.0, 1.0, 1.0], "fdm/flap_lever": 5, "avionics/nav2/kind": "ILS",
		"avionics/nav2/valid": true, "avionics/nav2/gs_valid": true, "avionics/nav2/gs_raw": 0.0, "avionics/nav2/cdi_raw": 0.0, "avionics/nav2/threshold_m": 0.0}.merged(over, true))
	_height(ra)


func _height(ra: float) -> void:
	Props.set_v("fdm/agl_m", ra * FT + DEPTH)
	Props.set_v("instruments/pfd/alt_ft", ra)
	var p: Vector3 = Props.get_v("fdm/position_enu")
	Props.set_v("fdm/position_enu", Vector3(p.x, p.y, ra * FT))


## Runs the feed for t seconds at `fpm`, moving the aircraft; notes what is said. Returns the last answer.
func _fly(f: CalloutFeed, t: float, fpm := 0.0, idle_below := -1.0) -> Dictionary:
	var o := {}
	Props.set_v("fdm/vs_mps", fpm * FT / 60.0)
	for _k in ceili(t / DT):
		var ra := maxf((Props.get_f("fdm/agl_m") - DEPTH) / FT + fpm / 60.0 * DT, 0.0)
		_height(ra)
		if ra < idle_below:
			for k in ["controls/throttle", "controls/throttle_1", "controls/throttle_2"]:
				Props.set_v(k, 0.0)
		o = f.step(DT)
		if str(o.say) != "":
			_said.append(o.say)
	return o


func test_feed_normal_ils_landing_is_free_of_warnings() -> String:
	var f := CalloutFeed.new()
	_landing(2600.0)
	_fly(f, 222.0, -700.0, 25.0)
	var want := ["h2500", "h1000", "h500", "h400", "h300", "hundred_above", "h200", "minimum", "h100", "h50", "h40", "h30", "h20", "retard"]
	var got := _said.filter(func(k): return k != "h10" and k != "h5")
	return "" if got == want else "a normal landing: %s" % [_said]


func test_feed_warnings_a_pilot_can_provoke() -> String:
	var cases := [
		["sink rate then pull up", func(): _landing(1200.0), -3500.0, "pull_up"],
		["no gear", func(): _landing(280.0, {"fdm/gear_pos": [0.0, 0.0, 0.0]}), -700.0, "too_low_gear"],
		["no flaps", func(): _landing(280.0, {"fdm/flap_lever": 2}), -700.0, "too_low_flaps"],
		["CONF 2 is not landing flaps", func(): _landing(280.0, {"fdm/flap_lever": 3}), -700.0, "too_low_flaps"],
		["low on the glide slope", func(): _landing(900.0, {"avionics/nav2/gs_raw": 0.8}), -700.0, "glideslope"],
		["stall", func(): _air({"fcs/stall_warning": true}), 0.0, "stall"],
		["low energy", func(): _landing(900.0, {"fdm/alpha_rad": deg_to_rad(12.5)}), -300.0, "speed"],
		["nose high in the flare", func(): _landing(40.0, {"fdm/pitch_rad": deg_to_rad(11.0)}), -100.0, "pitch"]]
	for c in cases:
		var f := CalloutFeed.new()
		(c[1] as Callable).call()
		_fly(f, 6.0, c[2])
		if not _said.has(c[3]):
			return "%s: expected %s, said %s" % [c[0], c[3], _said]
	return ""


## CONF 3 lands without TOO LOW FLAPS, and SPEED needs CONF 2: at 1+F it stays quiet.
func test_feed_flap_lever_detents() -> String:
	var f := CalloutFeed.new()
	_landing(280.0, {"fdm/flap_lever": 4})
	_fly(f, 6.0, -700.0)
	if _said.has("too_low_flaps"):
		return "CONF 3 is a landing setting: %s" % [_said]
	for c in [[2, false], [3, true]]:
		f = CalloutFeed.new()
		_landing(900.0, {"fdm/flap_lever": c[0], "fdm/alpha_rad": deg_to_rad(12.5)})
		_fly(f, 6.0, -300.0)
		if _said.has("speed") != c[1]:
			return "SPEED at lever detent %d: said %s" % [c[0], _said]
	return ""


## A take-off with the levers at FLX (below TOGA): no RETARD and no heights as the wheels leave the ground.
func test_feed_flex_take_off_is_silent() -> String:
	var f := CalloutFeed.new()
	_air({"fdm/wow": true, "fdm/cas_mps": 145.0 * KT, "fdm/groundspeed_mps": 145.0 * KT, "fdm/gear_pos": [1.0, 1.0, 1.0], "fdm/flap_lever": 2,
		"controls/fcu/alt_ft": 5000.0, "controls/throttle": 0.778, "controls/throttle_1": 0.778, "controls/throttle_2": 0.778})
	_height(0.0)
	_fly(f, 1.0)
	Props.set_v("fdm/wow", false)
	_fly(f, 8.0, 1500.0)
	return "" if _said == [] else "a normal take-off: %s" % [_said]


func test_feed_terrain_ahead_looks_along_the_track() -> String:
	var f := CalloutFeed.new()
	f.height_fn = func(e: float, _n: float) -> float: return 800.0 if e > 2500.0 else 0.0  # a ridge to the east
	_air()
	_fly(f, 3.0)
	if _said != []:
		return "flying north beside the ridge: %s" % [_said]
	Props.set_v("fdm/track_rad", PI / 2.0)
	_fly(f, 3.0)
	return "" if _said.has("terrain_pull_up") else "flying at the ridge: %s" % [_said]


func test_feed_windshear_shows_on_the_pfd() -> String:
	var f := CalloutFeed.new()
	_landing(900.0)
	_fly(f, 2.0, -700.0)
	for k in 420:  # 25 kt of tail wind builds up over 1 km (14 s), in 1,000 ft/min of sinking air
		Props.set_v("environment/wind_ned", Vector3(13.0 * k / 420.0, 0.0, 5.0))
		_fly(f, DT, -700.0)
	if not _said.has("windshear") or Props.get_v("gpws/windshear") != "WINDSHEAR" or not Props.get_b("gpws/windshear_red"):
		return "expected WINDSHEAR, said %s, PFD %s" % [_said, Props.get_v("gpws/windshear")]
	return ""


func test_feed_tones() -> String:
	var f := CalloutFeed.new()
	_air({"ap/disconnect_warning": true, "ap/fma/approach": "CAT3 DUAL"})
	if not _fly(f, 0.1).cavalry:
		return "autopilot off: the cavalry charge"
	Props.set_v("ap/fma/approach", "CAT1")
	if not f.step(DT).click or f.step(DT).click:
		return "a capability downgrade clicks once"
	Props.set_v("fcs/stall_warning", true)
	return "" if f.step(DT).cricket else "the cricket goes with STALL"


func test_player_is_heard_in_the_cockpit_only() -> String:
	var p := GpwsPlayer.new()
	add_child(p)
	p.setup("res://aircraft/a320/sounds")
	_air({"fcs/stall_warning": true, "view/mode": "Chase"})
	for _k in 12:
		p._physics_process(1.0 / 120.0)
	var outside: bool = p._players.cricket.playing
	Props.set_v("view/mode", "Cockpit")
	for _k in 12:
		p._physics_process(1.0 / 120.0)
	var inside: bool = p._players.cricket.playing
	Props.set_v("view/mode", "Tower")
	for _k in 12:
		p._physics_process(1.0 / 120.0)
	var after: bool = p._players.cricket.playing
	p.free()
	if outside or after:
		return "the cockpit's warnings must not sound outside"
	return "" if inside else "the cricket must sound in the cockpit"
