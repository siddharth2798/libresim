extends RefCounted
## The altimeter's temperature error (docs/knowledge/cpl/FINDINGS.md F-03; fdm/atmosphere_isa.gd station_m, world/live/field_elev.gd
## around, instruments/altimetry.gd): cold air reads high, warm air reads low, by the height above the station; on the field and in
## the standard atmosphere nothing changes. Also the F10 cloud base slider, which is a height above the departure aerodrome.

const LEH := 3304.0


func _reads(h: float, station: float, dt: float, qnh := AtmosphereISA.P0) -> float:
	var a := AtmosphereISA.new()
	a.delta_t = dt
	a.station_m = station
	a.qnh_pa = qnh
	a.update(h)
	return AtmosphereISA.indicated_altitude(a.pressure, qnh)


func test_cold_air_reads_high_and_warm_air_reads_low() -> String:
	var cold := _reads(LEH + 1000.0, LEH, -30.0) - (LEH + 1000.0)
	if cold < 100.0 or cold > 150.0:
		return "1,000 m above Leh at ISA -30 the altimeter should read 100 to 150 m high, not %+.1f m" % cold
	var warm := _reads(1500.0, 10.0, 15.0) - 1500.0
	if warm > -60.0 or warm < -90.0:
		return "1,490 m above Mumbai at ISA +15 it should read 60 to 90 m low (about 5 %%), not %+.1f m" % warm
	return ""


func test_no_error_on_the_field_or_in_the_standard_atmosphere() -> String:
	for dt in [-30.0, 0.0, 20.0]:
		for qnh in [99000.0, 101325.0, 103000.0]:
			var e := _reads(LEH, LEH, dt, qnh) - LEH
			if absf(e) > 0.1:
				return "on the field at ISA %+.0f, QNH %.0f Pa: %.2f m off" % [dt, qnh, e]
	if absf(_reads(LEH + 1000.0, LEH, 0.0) - (LEH + 1000.0)) > 0.1:
		return "ISA air: %.2f m off" % (_reads(LEH + 1000.0, LEH, 0.0) - LEH - 1000.0)
	# a rig that names no station flies pressure altitudes, as the book cards need
	return "" if absf(_reads(2438.4, NAN, 20.0) - 2438.4) < 0.1 else "no station: %.2f m" % _reads(2438.4, NAN, 20.0)


func test_true_and_shown_altitude_are_inverse() -> String:
	for dt in [-30.0, 15.0]:
		var back := AtmosphereISA.true_m(AtmosphereISA.altimeter_m(4100.0, LEH, dt), LEH, dt)
		if absf(back - 4100.0) > 0.01:
			return "ISA %+.0f: 4100 m came back as %.2f" % [dt, back]
	return ""


func test_the_station_is_the_field_and_changes_smoothly_between_fields() -> String:
	var f := PackedVector3Array([Vector3(0, 0, 11), Vector3(120000, 0, 592)])
	if absf(FieldElev.blend(f, Vector2.ZERO) - 11.0) > 0.1 or absf(FieldElev.blend(f, Vector2(120000, 500)) - 592.0) > 0.1:
		return "at the fields: %.1f and %.1f" % [FieldElev.blend(f, Vector2.ZERO), FieldElev.blend(f, Vector2(120000, 500))]
	var last := 11.0
	for x in range(100, 120001, 100):  # the weather node works it out every 100 m
		var s := FieldElev.blend(f, Vector2(x, 0))
		if absf(s - last) > 2.5:
			return "%.1f m step at %d m: the altimeter would jump" % [s - last, x]
		last = s
	return "" if FieldElev.blend(PackedVector3Array(), Vector2.ZERO) == 0.0 else "no fields: not 0"


## The weather node publishes the station and the FDM takes it; the flight-data bar agrees with the pressure altimeter.
func test_the_flight_reads_the_station_and_the_bar_agrees_with_the_gauge() -> String:
	var keep := {}
	for k in ["environment/station_m", "environment/delta_t", "environment/qnh_pa", "fdm/alt_m", "fdm/position_enu"]:
		keep[k] = Props.get_v(k, null)
	Props.erase("environment/station_m")
	Props.set_v("fdm/position_enu", Vector3(0, 0, 1500))
	var w := Weather.new()
	w._publish_station()
	var published := Props.has("environment/station_m")
	w.free()
	Props.set_v("environment/station_m", 100.0)
	Props.set_v("environment/delta_t", 15.0)
	Props.set_v("environment/qnh_pa", 100500.0)
	Props.set_v("fdm/alt_m", 1500.0)
	var f := FDM.new(AircraftDef.load_def("c172"))
	FdmAir.read(f)
	f.atmo.update(1500.0)
	var gauge := AtmosphereISA.indicated_altitude(f.atmo.pressure, 100500.0)
	var bar := Altimetry.shown_m()
	for k in keep:
		if keep[k] == null:
			Props.erase(k)
		else:
			Props.set_v(k, keep[k])
	if not published:
		return "the weather node does not publish environment/station_m"
	if gauge > 1450.0:
		return "the flight model ignores the station: %.1f m at 1500 m on a warm day" % gauge
	return "" if absf(gauge - bar) < 0.1 else "gauge %.1f m, bar %.1f m" % [gauge, bar]


func test_the_f10_cloud_base_is_a_height_above_the_departure_field() -> String:
	var keep_apt: Variant = Session.setup.get("airport", "")
	var keep_base: Variant = Props.get_v("weather/cloud_base_ft", null)
	FieldElev._load()
	FieldElev._elev["ZZALT"] = Units.ft_to_m(10800.0)
	Session.setup["airport"] = "ZZALT"
	Props.set_v("weather/cloud_base_ft", 13800.0)
	var m: Control = load("res://ui/settings_menu.gd").new()
	m.embedded = true
	Engine.get_main_loop().root.add_child(m)
	m.refresh()
	var s: HSlider = m._sliders["weather/cloud_base_ft"]
	var shown := s.value
	s.value = 4000.0
	var written := Props.get_f("weather/cloud_base_ft")
	m.free()
	FieldElev._elev.erase("ZZALT")
	Session.setup["airport"] = keep_apt
	if keep_base == null:
		Props.erase("weather/cloud_base_ft")
	else:
		Props.set_v("weather/cloud_base_ft", keep_base)
	if absf(shown - 3000.0) > 0.5:
		return "a base of 13,800 ft AMSL over a 10,800 ft field shows as %.0f" % shown
	return "" if absf(written - 14800.0) < 0.5 else "4,000 ft above the field wrote %.0f ft AMSL" % written
