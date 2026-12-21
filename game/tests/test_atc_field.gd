extends RefCounted
## ATC values relative to the aerodrome, not to sea level (docs/knowledge/cpl/FINDINGS.md F-01, F-02, F-07, F-08,
## F-09a, F-15): altitudes clear the field, the field's own temperature and cloud height, Leh's one-way runways and
## the Annex 3 rounding of wind, visibility and QNH. Elevations are the AIP's (no data/ needed).

const VAPO_FT := 1943.0
const VOBL_FT := 3003.0
const VILH_FT := 10839.0


func _w(icao: String, elev_ft: float, over := {}) -> Dictionary:
	var w := AtcWorld.blank()
	w.merge({"apt": icao, "apt_name": icao, "apt_elev_m": Units.ft_to_m(elev_ft), "rwy": "27"}, true)
	w.merge(over, true)
	return w


func _slots(w: Dictionary) -> Dictionary:
	return AtcSlots.build(AtcController.new("VT-FSM", null, 1), w)


func test_atc_vfr_limit_clears_the_field() -> String:
	if float(_slots(_w("VABB", 40.0)).alt_limit) != 2000.0:
		return "a sea-level field keeps 2000 ft, got %s" % _slots(_w("VABB", 40.0)).alt_limit
	for e in [["VAPO", VAPO_FT], ["VOBL", VOBL_FT], ["VILH", VILH_FT]]:
		var lim := float(_slots(_w(e[0], e[1])).alt_limit)
		if lim < float(e[1]) + 1000.0 or fmod(lim, 500.0) != 0.0:
			return "%s: VFR 'not above' %.0f ft for a field at %.0f ft" % [e[0], lim, e[1]]
	return ""


func test_atc_airline_altitudes_clear_the_field_and_use_flight_levels_above_the_ta() -> String:
	var sea := _slots(_w("VABB", 40.0))
	if float(sea.alt_init) != 5000.0 or float(sea.alt_next) != 3000.0 or int(sea.fl) != 100:
		return "Mumbai keeps 5000 ft / 3000 ft / FL100: %s %s %s" % [sea.alt_init, sea.alt_next, sea.fl]
	for e in [["VOBL", VOBL_FT, 7000.0], ["VILH", VILH_FT, 24000.0], ["VOCI", 30.0, 11000.0]]:
		var sl := _slots(_w(e[0], e[1]))
		if float(sl.alt_next) <= float(e[1]) + 1500.0 or float(sl.alt_init) <= float(e[1]) + 1500.0:
			return "%s: approach %s / initial %s ft do not clear the field at %.0f" % [e[0], sl.alt_next, sl.alt_init, e[1]]
		if float(sl.alt_init) > float(e[2]):
			return "%s: initial climb %s ft is above the TA %.0f (an altitude must be at or below it)" % [e[0], sl.alt_init, e[2]]
		if int(sl.fl) * 100 <= int(e[2]):
			return "%s: climb FL%d is not above the TA %.0f ft" % [e[0], sl.fl, e[2]]
	return ""


func test_atc_reports_the_field_temperature() -> String:
	var t := float(_slots(_w("VILH", VILH_FT, {"temp": 30.0})).temp)
	if absf(t - 8.5) > 0.5:
		return "Leh with 30 C at sea level: ATIS temperature %.1f, want about 8.5" % t
	if absf(float(_slots(_w("VABB", 40.0, {"temp": 30.0})).temp) - 30.0) > 0.2:
		return "a sea-level field keeps the sea-level value"
	return ""


func test_atc_cloud_is_height_above_the_field_rounded_down() -> String:
	var sl := _slots(_w("VAPO", VAPO_FT, {"cloud_cover": 0.5, "cloud_base_ft": 4500.0}))
	if float(sl.clouds[1]) != 2500.0:
		return "Pune, base 4500 ft AMSL: cloud %s ft above the field, want 2500" % sl.clouds[1]
	var phr := AtcPhraseology.new()
	var atis := phr.fill(phr.template("controller", "atis", "ATIS"), sl)
	if not atis.contains("scattered 2500 feet"):
		return "ATIS: " + atis
	if float(_slots(_w("VILH", VILH_FT, {"cloud_cover": 0.9, "cloud_base_ft": 9000.0})).clouds[1]) != 0.0:
		return "a deck below the field is not a negative height"
	return ""


func _leh_runways() -> Array:  # one runway 07/25, 3 km, centred on the origin
	var h := deg_to_rad(70.0)
	var d := Vector2(sin(h), cos(h)) * 1500.0
	return [{"airport": "VILH", "width": 45.0, "length": 3000.0, "ends": [
		{"ident": "07", "x": -d.x, "y": -d.y, "heading_true": 70.0},
		{"ident": "25", "x": d.x, "y": d.y, "heading_true": 250.0}]}]


func test_atc_leh_lands_07_and_departs_25_whatever_the_wind() -> String:
	for wind in [250.0, 70.0]:
		var w := _w("VILH", VILH_FT, {"pos": Vector2(0, 5000), "wow": false, "hdg": 180.0, "wind_dir": wind, "wind_kt": 15.0})
		AtcWorld.geometry(w, _leh_runways(), {}, "VILH")
		if w.rwy != "25" or w.rwy_land != "07":
			return "Leh wind %03d: take-off %s (want 25), landing %s (want 07)" % [int(wind), w.rwy, w.rwy_land]
		var c := AtcController.new("VT-FSM", null, 1)
		if AtcReplies.arrival_runway(c, w) != "07":
			return "Leh wind %03d: arrival runway %s" % [int(wind), AtcReplies.arrival_runway(c, w)]
		c.s.airport = "VILH"
		c.s.runway = "25"  # departed from 25 earlier
		c.s.state = "inbound"
		if c.runway_for(w) != "07" or AtcReplies.arrival_runway(c, w) != "07":
			return "Leh inbound after a 25 departure: %s / %s" % [c.runway_for(w), AtcReplies.arrival_runway(c, w)]
		c.s.runway = "07"  # landed on 07, now departing
		c.s.state = "taxi"
		if c.runway_for(w) != "25":
			return "Leh departure after landing on 07: " + c.runway_for(w)
	var other := _w("TEST", 0.0, {"wind_dir": 250.0, "wind_kt": 15.0})
	AtcWorld.geometry(other, _leh_runways(), {}, "TEST")
	if other.rwy != "25" or other.rwy_land != "25":
		return "an aerodrome without a rule uses the into-wind runway both ways: %s %s" % [other.rwy, other.rwy_land]
	return ""


func test_atc_leh_lined_up_with_25_is_still_given_07() -> String:
	var w := _w("VILH", VILH_FT, {"wind_dir": 250.0, "wind_kt": 3.0, "wow": false, "hdg": 250.0})
	var rw := _leh_runways()
	var e25: Dictionary = rw[0].ends[1]
	w.pos = Vector2(e25.x, e25.y) - Vector2(sin(deg_to_rad(250.0)), cos(deg_to_rad(250.0))) * 4000.0
	AtcWorld.geometry(w, rw, {}, "VILH")
	if (w.appr as Dictionary).get("ident", "") != "25":
		return "set-up: the aircraft should be in the 25 corridor: %s" % [w.appr]
	var got := AtcReplies.arrival_runway(AtcController.new("VT-FSM", null, 1), w)
	return "" if got == "07" else "lined up with 25 at Leh, given %s" % got


func test_atc_wind_visibility_and_qnh_follow_annex_3_rounding() -> String:
	var cases := [
		[AtcSpeech.wind(270.0, 0.8, 0.0, false), "calm"],
		[AtcSpeech.wind(270.0, 1.5, 0.0, false), "270 degrees 2 knots"],
		[AtcSpeech.wind(270.0, 1.2, 0.0, false), "270 degrees 1 knot"],
		[AtcSpeech.wind(270.0, 10.0, 14.0, false), "270 degrees 10 knots"],
		[AtcSpeech.wind(270.0, 10.0, 20.0, false), "270 degrees 10 knots gusting 20"],
		[AtcSpeech.visibility(1250.0, false), "1200 metres"],
		[AtcSpeech.visibility(680.0, false), "650 metres"],
		[AtcSpeech.visibility(680.0, true), "six hundred fifty metres"],
		[AtcSpeech.visibility(7900.0, false), "7 kilometres"],
		[AtcSpeech.qnh(1012.7, false), "1012"],
		[AtcSpeech.qnh(998.9, true), "niner niner eight"],
	]
	for c in cases:
		if c[0] != c[1]:
			return "'%s' should be '%s'" % [c[0], c[1]]
	return ""


## F-11: the ATIS gives the UTC observation time (rounded down to :00 / :30) and a transition level set from the TA and QNH.
func test_atc_atis_has_time_and_transition_level() -> String:
	var hi := _w("VABB", 40.0, {"qnh": 1013.0, "time_h": 12.25})  # 12:15 IST = 06:45 UTC
	var lo := _w("VABB", 40.0, {"qnh": 995.0, "time_h": 3.0})  # 03:00 IST = 21:30 UTC the day before
	if AtcAerodrome.obs_time(hi) != "0630" or AtcAerodrome.obs_time(lo) != "2130":
		return "observation times %s / %s, want 0630 / 2130" % [AtcAerodrome.obs_time(hi), AtcAerodrome.obs_time(lo)]
	if AtcAerodrome.transition_level_fl(hi) != 70 or AtcAerodrome.transition_level_fl(lo) != 75:
		return "VABB TL %d on 1013, %d on 995: want 70, 75" % [AtcAerodrome.transition_level_fl(hi), AtcAerodrome.transition_level_fl(lo)]
	var txt := AtcPhraseology.new().text("controller", "atis", "ATIS", _slots(hi))
	return "" if txt.contains("time 0630Z") and txt.contains("Transition level FL70") else "ATIS: " + txt


## F-12: no "squawk VFR" (India: keep the last code), and the generator never assigns 2000 (code of an unassigned aircraft).
func test_atc_squawks_are_discrete_codes() -> String:
	var p := AtcPhraseology.new()
	for role in ["pilot", "controller"]:
		if p.text(role, "depart_vfr", "TWR", AtcPhraseology.SAMPLE).contains("VFR"):
			return role + " depart_vfr still says squawk VFR"
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for k in 20000:
		var code := AtcController.draw_squawk(rng)
		if code == "2000" or code.begins_with("7") or code.length() != 4:
			return "drew squawk " + code
	return ""
