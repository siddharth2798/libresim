extends Node
## The A320's callouts: ground proximity modes (common/egpws.gd), automatic heights, minimums and RETARD (height_calls.gd), the
## one-voice arbiter (voice_arbiter.gd), altitude alert, and the audio.gpws gate. Windshear, terrain ahead: test_windshear.gd. docs/A320-CALLOUTS.md.

const DT := 1.0 / 30.0


## Level flight at 2,000 ft, clean and fast enough: nothing to say.
func _i(over := {}) -> Dictionary:
	var i := {"ra": 2000.0, "alt": 2000.0, "vs": 0.0, "cas": 200.0, "kt": 200.0, "wow": false, "gear": false, "flaps": false, "conf": 0,
		"gs_valid": false, "gs_dots": 0.0, "loc_dots": 0.0, "toga": false, "idle": false, "takeoff": false, "autoland": false,
		"minimum": NAN, "field_nm": INF}
	i.merge(over, true)
	return i


## Holds `i` for `t` seconds and returns every alert seen: key -> highest counter.
func _hold(e: Egpws, i: Dictionary, t := 0.2) -> Dictionary:
	var seen := {}
	for _n in ceili(t / DT):
		var on := e.step(i, DT)
		for k in on:
			seen[k] = maxi(int(on[k]), int(seen.get(k, 0)))
	return seen


func _only(e: Egpws, over: Dictionary, want: Array) -> String:
	var got := _hold(e, _i(over)).keys()
	got.sort()
	want.sort()
	return "" if got == want else "%s: expected %s, got %s" % [over, want, got]


func test_gpws_mode1_sink_rate_then_pull_up() -> String:
	var land := {"gear": true, "flaps": true, "cas": 140.0}
	for c in [[900.0, -2000.0, []], [600.0, -2000.0, ["sink_rate"]], [300.0, -2000.0, ["pull_up"]], [100.0, -1000.0, []],
			[1500.0, -4000.0, ["sink_rate"]], [1000.0, -4000.0, ["pull_up"]]]:
		var err := _only(Egpws.new(), land.merged({"ra": c[0], "vs": c[1]}), c[2])
		if err != "":
			return err
	# above the beam the sink rate alert waits (coming down onto it), PULL UP does not
	var beam := land.merged({"ra": 600.0, "vs": -2000.0, "gs_valid": true, "gs_dots": -2.0})
	if _only(Egpws.new(), beam, []) != "":
		return "capturing the glide slope from above should desensitise SINK RATE"
	return _only(Egpws.new(), beam.merged({"ra": 300.0}, true), ["pull_up"])


func test_gpws_alert_repeats_only_when_20_percent_worse() -> String:
	var e := Egpws.new()
	var land := {"gear": true, "flaps": true, "cas": 140.0, "vs": -2000.0}
	if int(_hold(e, _i(land.merged({"ra": 610.0})), 5.0).get("sink_rate", -1)) != 0:
		return "a steady SINK RATE must not repeat"
	if int(_hold(e, _i(land.merged({"ra": 480.0}))).get("sink_rate", -1)) != 1:
		return "SINK RATE must come again when 20 % worse"
	return ""


func test_gpws_mode2_terrain_then_pull_up() -> String:
	var e := Egpws.new()
	var ra := 1800.0
	var order := []
	while ra > 400.0:  # level flight at 250 kt over ground rising at 4,000 ft/min
		ra -= 4000.0 / 60.0 * DT
		for k in e.step(_i({"ra": ra, "cas": 250.0}), DT):
			if not order.has(k):
				order.append(k)
	if order.slice(0, 2) != ["terrain", "pull_up"]:
		return "rising ground: expected TERRAIN then PULL UP, got %s" % [order]
	var l := Egpws.new()
	ra = 1000.0
	while ra > 100.0:  # set to land: TERRAIN at the most
		ra -= 3000.0 / 60.0 * DT
		if l.step(_i({"ra": ra, "cas": 140.0, "gear": true, "flaps": true}), DT).has("pull_up"):
			return "no mode 2 PULL UP with the gear down and landing flaps"
	return ""


func test_gpws_mode3_dont_sink_after_takeoff() -> String:
	var e := Egpws.new()
	_hold(e, _i({"ra": 0.0, "alt": 0.0, "wow": true}))
	_hold(e, _i({"ra": 500.0, "alt": 500.0, "vs": 1500.0}), 1.0)
	if _hold(e, _i({"ra": 470.0, "alt": 470.0, "vs": -300.0})).has("dont_sink"):
		return "30 ft lost at 470 ft is allowed (49 ft)"
	if not _hold(e, _i({"ra": 430.0, "alt": 430.0, "vs": -300.0})).has("dont_sink"):
		return "70 ft lost at 430 ft must give DON'T SINK"
	if _hold(e, _i({"ra": 430.0, "alt": 430.0, "vs": 500.0})).has("dont_sink"):
		return "a climb ends DON'T SINK"
	_hold(e, _i({"ra": 1600.0, "alt": 1600.0, "vs": 1500.0}))
	return "" if not _hold(e, _i({"ra": 1400.0, "alt": 1400.0, "vs": -500.0})).has("dont_sink") else "above 1,500 ft the take-off is over"


func test_gpws_mode4_too_low() -> String:
	for c in [[{"ra": 480.0, "cas": 170.0}, ["too_low_gear"]], [{"ra": 480.0, "cas": 220.0}, ["too_low_terrain"]],
			[{"ra": 520.0, "cas": 170.0}, []], [{"ra": 240.0, "cas": 150.0, "gear": true}, ["too_low_flaps"]],
			[{"ra": 240.0, "cas": 170.0, "gear": true}, ["too_low_terrain"]], [{"ra": 260.0, "cas": 150.0, "gear": true}, []],
			[{"ra": 240.0, "cas": 140.0, "flaps": true}, ["too_low_gear"]], [{"ra": 100.0, "cas": 140.0, "gear": true, "flaps": true}, []]]:
		var err := _only(Egpws.new(), c[0], c[1])
		if err != "":
			return err
	var e := Egpws.new()  # after take-off (4C): the clearance reached must not melt away
	_hold(e, _i({"ra": 0.0, "alt": 0.0, "wow": true}))
	_hold(e, _i({"ra": 600.0, "alt": 600.0, "vs": 500.0}), 40.0)
	return "" if _hold(e, _i({"ra": 300.0, "alt": 650.0, "vs": 100.0})).has("too_low_terrain") else "ground rising under a climb must give TOO LOW TERRAIN"


func test_gpws_mode5_glide_slope() -> String:
	var ils := {"gear": true, "flaps": true, "cas": 140.0, "vs": -700.0, "gs_valid": true}
	for c in [[800.0, 1.2, []], [800.0, 1.5, ["glideslope"]], [1100.0, 1.5, []], [250.0, 2.2, ["glideslope_hard"]], [250.0, 1.5, ["glideslope"]],
			[800.0, -2.5, []]]:
		var err := _only(Egpws.new(), ils.merged({"ra": c[0], "gs_dots": c[1]}), c[2])
		if err != "":
			return err
	return _only(Egpws.new(), ils.merged({"ra": 800.0, "gs_dots": 1.5, "loc_dots": 2.5}), [])


func test_gpws_clearance_floor() -> String:
	var land := {"gear": true, "flaps": true, "cas": 140.0, "vs": -600.0, "ra": 300.0}
	var err := _only(Egpws.new(), land.merged({"field_nm": 6.0}), ["too_low_terrain"])
	return err if err != "" else _only(Egpws.new(), land.merged({"field_nm": 1.2}), [])


## Flies down from 2,600 ft at `fpm`; returns the calls in order.
func _approach(fpm: float, over: Dictionary, idle_below := 25.0, stop := 0.0) -> Array:
	var h := HeightCalls.new()
	var out := []
	var ra := 2600.0
	while ra > stop:
		ra = maxf(ra - fpm / 60.0 * DT, 0.0)
		out.append_array(h.step(_i({"ra": ra, "alt": ra, "vs": -fpm, "kt": 140.0, "idle": ra < idle_below, "wow": ra <= 0.0}.merged(over, true)), DT))
	return out


func test_heights_normal_landing() -> String:
	var want := ["h2500", "h1000", "h500", "h400", "h300", "h200", "h100", "h50", "h40", "h30", "h20", "retard", "h10", "h5"]
	var got := _approach(700.0, {})
	if got != want:
		return "manual landing: %s" % [got]
	want.erase("retard")
	want.insert(want.find("h10") + 1, "retard")
	got = _approach(700.0, {"autoland": true}, 12.5)
	want.erase("h10")  # RETARD speaks over TEN and FIVE
	want.erase("h5")
	got = got.filter(func(k): return k != "h5")
	return "" if got == want else "autoland: expected %s, got %s" % [want, got]


func test_retard_until_the_levers_are_idle() -> String:
	var got := _approach(300.0, {"idle": false}, -1.0)
	if got.count("retard") < 3 or got.has("h10") or got.has("h5"):
		return "RETARD must repeat over the last heights while the levers are up: %s" % [got.slice(-6)]
	if _approach(300.0, {"idle": false, "toga": true}).has("retard"):
		return "no RETARD in a go-around"
	var h := HeightCalls.new()
	h.step(_i({"ra": 30.0, "vs": -600.0}), DT)
	h.step(_i({"ra": 15.0, "vs": -600.0}), DT)
	var n := 0
	for _k in 90:
		n += h.step(_i({"ra": 0.0, "wow": true, "kt": 130.0}), DT).count("retard")
	if n < 2:
		return "RETARD must go on after the touchdown, got %d in 3 s" % n
	return "" if h.step(_i({"ra": 0.0, "wow": true, "kt": 130.0, "idle": true}), DT) == [] else "idle levers end RETARD"


func test_minimum_calls() -> String:
	var got := _approach(700.0, {"minimum": 200.0})
	var a := got.find("hundred_above")
	var b := got.find("minimum")
	if a < 0 or b < a or got.count("minimum") != 1:
		return "HUNDRED ABOVE then MINIMUM once: %s" % [got]
	return "" if not _approach(700.0, {}).has("minimum") else "no MINIMUM without one set"


func test_height_is_repeated_when_the_aircraft_hangs() -> String:
	var h := HeightCalls.new()
	h.step(_i({"ra": 35.0, "vs": -300.0}), DT)
	var got := h.step(_i({"ra": 31.0, "vs": -300.0}), DT)
	for _k in 270:
		got.append_array(h.step(_i({"ra": 27.0, "vs": -40.0}), DT))
	if got != ["h30", "h27", "h27"]:
		return "hanging at 27 ft for 9 s: %s" % [got]
	return "" if HeightCalls.words("h27") == "27" and HeightCalls.words("h50") == "Fifty" else "words"


func test_heights_are_quiet_in_the_climb() -> String:
	var h := HeightCalls.new()
	for ra in range(0, 3000, 5):
		if h.step(_i({"ra": float(ra), "vs": 2000.0, "takeoff": true}), DT) != []:
			return "a height was called in the climb at %d ft" % ra
	return ""


func test_one_voice_by_priority() -> String:
	var v := VoiceArbiter.new()
	if v.step({"sink_rate": 0}, [], DT) != "sink_rate" or v.step({"sink_rate": 0}, ["h100"], DT) != "h100":
		return "a height call goes before SINK RATE"
	if v.step({"sink_rate": 0, "pull_up": 0}, [], DT) != "pull_up":
		return "PULL UP cuts everything below it off"
	if v.step({"stall": 0, "pull_up": 0}, [], DT) != "stall" or v.step({"stall": 0, "windshear": 0, "pull_up": 0}, [], DT) != "":
		return "STALL is the first of all"
	var n := 0
	for _k in 150:  # 5 s
		n += 1 if v.step({"pull_up": 0}, [], DT) == "pull_up" else 0
	if n < 3 or n > 4:
		return "PULL UP repeats about every 1.3 s: %d in 5 s" % n
	var dive := VoiceArbiter.new()
	for k in 150:
		var s := dive.step({"pull_up": 0, "sink_rate": k / 20, "too_low_terrain": 0}, ["h500"] if k == 40 else [], DT)
		if s != "" and s != "pull_up":
			return "nothing lower between two PULL UPs, got " + s
	var order := VoiceArbiter.new()
	var said := []
	for k in 60:
		var s := order.step({}, ["h20", "retard"] if k == 0 else [], DT)
		if s != "":
			said.append(s)
	if said != ["h20", "retard"]:
		return "TWENTY, then RETARD: %s" % [said]
	var late := VoiceArbiter.new()
	late.step({"terrain_pull_up": 0}, ["h30"], DT)
	for _k in 60:
		if late.step({}, [], DT) != "":
			return "a height more than a second old must be dropped"
	for k in VoiceArbiter.ALERTS:
		if k != "height" and VoiceArbiter.words(k) == "":
			return "no words for " + k
	return ""


func test_altitude_alert() -> String:
	var a := AltitudeAlert.new()
	if a.step(3000.0, 5000.0, false, false, false, DT) != AltitudeAlert.OFF or a.step(4300.0, 5000.0, false, false, false, DT) != AltitudeAlert.SHORT:
		return "a short chord 750 ft before the altitude in manual flight"
	for _k in 60:
		a.step(4950.0, 5000.0, false, false, false, DT)
	if a.step(4700.0, 5000.0, false, false, false, DT) != AltitudeAlert.CONTINUOUS:
		return "leaving the altitude by 300 ft sounds on"
	if a.step(4700.0, 5000.0, false, false, true, DT) != AltitudeAlert.OFF or a.step(4650.0, 5000.0, false, false, false, DT) != AltitudeAlert.OFF:
		return "MASTER WARN silences it"
	if a.step(4650.0, 3000.0, false, false, false, DT) != AltitudeAlert.OFF:
		return "a new altitude ends it"
	var b := AltitudeAlert.new()
	b.step(3000.0, 5000.0, true, false, false, DT)
	return "" if b.step(4300.0, 5000.0, true, false, false, DT) == AltitudeAlert.OFF else "the autopilot captures it: no chord"


func test_gpws_player_only_on_a320() -> String:
	if AircraftDef.load_def("c172").section("audio").get("gpws", false):
		return "c172 must not set audio.gpws"
	if not AircraftDef.load_def("a320").section("audio").get("gpws", false):
		return "a320 audio.gpws must be true"
	for t in GpwsPlayer.TONES:
		if not ResourceLoader.exists("res://aircraft/a320/sounds/" + str(GpwsPlayer.TONES[t][0])):
			return "missing tone " + str(GpwsPlayer.TONES[t][0])
	var off := _spawn({"audio": {}})
	var on := _spawn({"audio": {"gpws": true}})
	var off_has: bool = off.get_children().any(func(c): return c is GpwsPlayer)
	var on_has: bool = on.get_children().any(func(c): return c is GpwsPlayer)
	var on_layers := on.layers != null  # no audio.layers: no layer engine, the GPWS player still runs
	for n: Node in [off, on]:
		remove_child(n)
		n.free()
	if off_has or not on_has:
		return "audio.gpws must decide whether there is a player"
	return "gpws without audio.layers builds no layer engine" if on_layers else ""


func _spawn(data: Dictionary) -> AircraftAudio:
	var prev = Session.setup.get("aircraft")
	AircraftDef._cache["gpws_probe"] = AircraftDef.make("gpws_probe", data, "res://aircraft/none")
	Session.setup["aircraft"] = "gpws_probe"
	var a := AircraftAudio.new()
	add_child(a)
	AircraftDef._cache.erase("gpws_probe")
	if prev == null:
		Session.setup.erase("aircraft")
	else:
		Session.setup["aircraft"] = prev
	return a
