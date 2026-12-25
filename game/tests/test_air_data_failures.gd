extends RefCounted
## The A320's air data failures as the failure list arms them (failures/adr_1, adr_2, adr_3), which nothing read before:
## the PFD's source, the control law, autopilot and autothrust, flight director, attitude, E/WD lines and altitude callouts.

const F := preload("res://tests/airliner_fixtures.gd")
const IDS := ["adr_1", "adr_2", "adr_3"]


## The lines of ewd/warnings with `ids` lost, in the air.
func _lines() -> Array:
	var w := AirlinerWarnings.new()
	w.def = AircraftDef.make("a320", {}, "res://aircraft/a320")
	w._ready()
	w.update()
	w.free()
	return (Props.get_v("ewd/warnings") as Array).map(func(l: Array) -> String: return l[0])


func test_air_data_ids_are_in_the_failure_list() -> String:
	for g in FailureCatalog.AIRLINER_EXTRA:
		if g[0] == "Air data":
			var ids: Array = g[1].map(func(x: Array) -> String: return x[0])
			return "" if ids == IDS else "the list arms %s" % [ids]
	return "no Air data group"


## Every combination: source on the PFD, readings valid, law clean and with the gear down.
func test_air_data_every_combination_selects_source_and_law() -> String:
	return F.guard(func() -> String:
		var a := AirlinerAirData.new()
		var err := ""
		for m in 8:
			var n := 0
			for k in 3:
				var out := bool(m & (1 << k))
				n += int(out)
				Props.set_v("failures/" + IDS[k], out)
			a.publish(0.03)
			var law: int = FbwReversion.evaluate(0.0)[0]
			var down: int = FbwReversion.evaluate(1.0)[0]
			var want_src := 1 if not m & 1 else (3 if not m & 4 else (2 if not m & 2 else 0))
			if AirDataSource.selected() != want_src or Props.get_b("instruments/pfd/valid") != (n < 3) \
					or law != (1 if n >= 2 else 0) or down != (2 if n >= 2 else 0):
				err = "mask %d: source %d (want %d), valid %s, law %d, gear down %d" % [m, AirDataSource.selected(), want_src, Props.get_b("instruments/pfd/valid"), law, down]
		var why: String = FbwReversion.evaluate(0.0)[1]
		a.free()
		return err if err != "" else ("" if why == "ADR 1+2+3" else "reason " + why))


func test_air_data_loss_leaves_attitude_and_heading() -> String:
	return F.guard(func() -> String:
		var a := Adirs.new()
		for id: String in IDS:
			Props.set_v("failures/" + id, true)
		Props.set_v("fdm/pitch_rad", 0.1)
		a.publish()
		var ok := Props.get_b("instruments/adirs/valid") and Props.get_f("instruments/adirs/pitch_rad") == 0.1
		a.free()
		return "" if ok else "the inertial part should go on without air data")


## One lost: everything stays. Two: AP and A/THR off and refused, the flight director stays. Three: no flight director either.
func test_air_data_loss_drops_autopilot_and_autothrust() -> String:
	return F.guard(func() -> String:
		for k in ["environment/wind_ned", "environment/gust_pqr"]:
			Props.set_v(k, Vector3.ZERO)
		var r := AfRig.new(250.0, 10000.0, 0.0, 0, false, FbwLaw.for_def(AircraftDef.make("a320", {}, "res://aircraft/a320")))
		r.run(0.2)
		Props.set_v("controls/throttle_1", AfThrust.CL)
		Props.set_v("controls/throttle_2", AfThrust.CL)
		r.fcu("ap1", true)
		r.fcu("athr", true)
		r.run(0.5)
		var got := []
		for id: String in [""] + IDS:
			if id != "":
				Props.set_v("failures/" + id, true)
			r.run(0.3)
			if got.size() >= 2:  # refused when pressed again
				r.fcu("ap1", true)
				r.fcu("athr", true)
				r.run(0.3)
			got.append([Props.get_b("ap/ap1"), Props.get_b("ap/athr"), Props.get_b("ap/fd")])
		var want := [[true, true, true], [true, true, true], [false, false, true], [false, false, false]]
		var warned := Props.get_b("ap/disconnect_warning")
		return "" if got == want and warned else "[AP1, A/THR, FD] with 0..3 lost: %s, warning %s" % [got, warned])


func test_air_data_and_law_lines_on_the_ewd() -> String:
	return F.guard(func() -> String:
		F.engines(60.0, 60.0, false)
		Props.set_v("fdm/agl_m", 3000.0)
		Props.set_v("ap/disconnect_warning", false)
		Props.set_v("failures/adr_1", true)
		var one := _lines()
		Props.set_v("failures/adr_3", true)
		Props.set_v("fcs/law_id", 1)
		var two := _lines()
		var caution := Props.get_b("ewd/master_caution")
		Props.set_v("fcs/law_id", 2)
		var direct := _lines()
		if one != ["NAV ADR 1 FAULT"]:
			return "one lost: %s" % [one]
		if two != ["F/CTL ALTN LAW", " MAX SPEED 320 KT", "NAV ADR 1+3 FAULT"] or not caution:
			return "two lost: %s, caution %s" % [two, caution]
		return "" if direct[0] == "F/CTL DIRECT LAW" and direct[1] == " MAX SPEED 320/.77" else "direct: %s" % [direct])


## The PFD altitude falls to 0 with the last reference: not a loss of height for the EGPWS and the altitude alert.
func test_air_data_loss_does_not_drop_the_callout_altitude() -> String:
	return F.guard(func() -> String:
		var a := AirlinerAirData.new()
		var feed := CalloutFeed.new()
		Props.set_v("atmosphere/pressure_pa", 84300.0)
		a.publish(0.03)
		var before: float = feed._inputs().alt
		for id: String in IDS:
			Props.set_v("failures/" + id, true)
		a.publish(0.03)
		var after: float = feed._inputs().alt
		a.free()
		return "" if before > 3000.0 and after == before else "callout altitude %.0f -> %.0f ft" % [before, after])
