extends RefCounted
## Live and preset weather relative to the aerodrome (docs/knowledge/cpl/FINDINGS.md F-08a, F-09, F-15b): the METAR
## parser reads only the observation (no trend, no vicinity weather), the live clamps keep a high field's cloud and
## cold air, and the start screen's cloud base is a height above the departure airport.

const TREND := "METAR VILH 210300Z 25005KT 9999 FEW040 M05/M15 Q1020 TEMPO 3000 TSRA BKN015CB"
const VICINITY := "METAR VABB 210300Z 27010KT 6000 VCSH SCT030 30/24 Q1008"


func test_metar_trend_group_is_not_present_weather() -> String:
	var o := LiveMetar.parse(TREND)
	if (o.layers as Array).size() != 1 or str(o.wx) != "" or bool(o.cb):
		return "TEMPO read as now: layers %s wx '%s' cb %s" % [o.layers, o.wx, o.cb]
	if float(o.get("vis_m", 0.0)) != 12000.0 or float(o.get("temp_c", 0.0)) != -5.0 or float(o.get("qnh_hpa", 0.0)) != 1020.0:
		return "the observation before TEMPO: %s" % o
	var r := LiveMetar.parse("METAR VAPO 210300Z 27008KT 8000 SCT025 28/18 Q1010 RMK BKN010 RA")
	if (r.layers as Array).size() != 1 or str(r.wx) != "":
		return "remarks read as weather: %s '%s'" % [r.layers, r.wx]
	return ""


func test_metar_vicinity_and_recent_weather_bring_no_rain() -> String:
	var o := LiveMetar.parse(VICINITY)
	var m := LiveMap.map(o, {})
	if str(o.wx) != "" or float(m.precip) != 0.0:
		return "VCSH: wx '%s', precip %.2f" % [o.wx, float(m.precip)]
	if LiveMetar.precip_of("VCSH RERA") >= 0.0 or LiveMetar.precip_of("-RA VCTS") != 0.25:
		return "precip_of: VCSH RERA %.2f, -RA VCTS %.2f" % [LiveMetar.precip_of("VCSH RERA"), LiveMetar.precip_of("-RA VCTS")]
	var j := LiveMetar.parse({"rawOb": "", "wxString": "VCSH -RA"})
	return "" if str(j.wx) == "-RA" else "JSON wxString: '%s'" % j.wx


func test_live_clamp_keeps_a_high_field_cloud_and_cold_air() -> String:
	var w := LiveApply.for_sim({"cloud_base_ft": 13839.0, "temp_c": 1.5})
	if float(w.cloud_base_ft) != 13839.0:
		return "Leh BKN030 (13,839 ft AMSL) clamped to %.0f" % float(w.cloud_base_ft)
	if float(w.temp_c) != 1.5:
		return "Leh -20 C (sea-level +1.5) clamped to %.1f" % float(w.temp_c)
	return ""


func test_setup_cloud_base_unknown_field_is_unchanged() -> String:
	var s := {"airport": "NOWHERE", "cloud_base_ft": 3000.0}
	return "" if LiveApply.base_amsl_ft(s) == 3000.0 else "unknown field: %.0f" % LiveApply.base_amsl_ft(s)


## Needs data/ (airports.json elevations): needs_data.gd.
func test_preset_cloud_bases_are_above_the_departure_field() -> String:
	for icao in ["VAPO", "VILH"]:
		var elev := FieldElev.ft(icao)
		if elev < 1500.0:
			return "%s elevation %.0f ft from airports.json" % [icao, elev]
		for n in Session.WEATHER:
			var s := {"airport": icao, "cloud_base_ft": float(Session.WEATHER[n].cloud_base_ft)}
			var amsl := LiveApply.base_amsl_ft(s)
			if absf(amsl - elev - float(Session.WEATHER[n].cloud_base_ft)) > 0.5:
				return "%s at %s: base %.0f ft AMSL, field %.0f" % [n, icao, amsl, elev]
	var setup := {"airport": "VILH", "cloud_base_ft": 4500.0}
	LiveApply.into_setup(setup, {"cloud_base_ft": FieldElev.ft("VILH") + 3000.0, "cloud_cover": 0.75})
	if absf(float(setup.cloud_base_ft) - 3000.0) > 0.5 or absf(float(setup.live_pack.cloud_base_ft) - FieldElev.ft("VILH") - 3000.0) > 0.5:
		return "live BKN030 at Leh: slider %.0f (want 3000 above the field), pack %.0f AMSL" % [float(setup.cloud_base_ft), float(setup.live_pack.cloud_base_ft)]
	return ""
