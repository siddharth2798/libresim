extends "res://tests/ils_test_base.gd"
## Which NAV radio the ILS auto-tune (avionics/ils_autotune.gd) works, per aircraft: aircraft.json "radios" {"ils": 1 | 2}.
## The C172's glide slope needle is on NAV1, so tuning NAV2 gave a localizer and no glide slope.

const RADIO := {"c172": 1, "c208": 1, "a320": 2}
const OTHER_MHZ := 116.6  # a VOR channel on both radios at the start
const MANUAL_MHZ := 117.5

var _snap := {}


func teardown() -> void:
	super()
	if not _snap.is_empty():
		Props._p = _snap
		_snap = {}


func _start(s: Dictionary, nm: float) -> void:
	if _snap.is_empty():
		_snap = Props._p.duplicate(true)
		_opt = UserOptions.get_v("ils_autotune")
	UserOptions.set_v("ils_autotune", true)
	begin()
	for n in [1, 2]:
		Props.set_v("controls/nav%d/freq_mhz" % n, OTHER_MHZ)
		Props.set_v("avionics/nav%d/valid" % n, false)
	plan_of(s)
	fly(final(s, nm), float(s.course_true))


## The node as world/flight.gd adds it for aircraft `id`.
func _node(id: String) -> IlsAutotune:
	stations()
	var parent := Node.new()
	_made.append(parent)
	return IlsAutotune.add(parent, _db, AircraftDef.load_def(id))


func _radios() -> NavRadios:
	var radios := NavRadios.new()
	radios._ready()
	_made.append(radios)
	return radios


func _freq(n: int) -> float:
	return Props.get_f("controls/nav%d/freq_mhz" % n)


## The NAV receivers whose dial has a glide slope needle on aircraft `id`'s panel (panel.json meta {nav, gs}).
func _gs_dials(id: String) -> Array:
	var out := []
	var gauges: Dictionary = AircraftDef.load_def(id).json("panel").get("gauges", {})
	for g in gauges.values():
		var meta: Dictionary = g.get("meta", {})
		if meta.get("gs", false):
			out.append(int(meta.nav))
	return out


## The data agrees with the cockpit: the radio of a dial with a glide slope needle, and NAV2 on an airliner (PfdIls.source,
## the MCDU RAD NAV page and the autoflight look there first).
func test_the_ils_radio_matches_the_cockpit() -> String:
	for id in AircraftDef.list_ids():
		var def := AircraftDef.load_def(id)
		if not def.section("radios").has("ils"):
			return "%s: aircraft.json needs radios.ils" % id
		var dials := _gs_dials(id)
		if not dials.is_empty() and not def.ils_radio() in dials:
			return "%s: the ILS is tuned on NAV%d but the glide slope needle is on NAV%s" % [id, def.ils_radio(), dials]
		if AirlinerNodes.wanted(def) and def.ils_radio() != 2:
			return "%s: an airliner's ILS is on NAV2" % id
	return ""


## Flown down the ILS with the option on, the C172's own dials get the localizer and the glide slope.
func test_c172_auto_tune_moves_the_glide_slope_needle() -> String:
	var dials := _gs_dials("c172")
	if dials.size() != 1:
		return "the C172 has one dial with a glide slope needle: %s" % [dials]
	var n: int = dials[0]
	var s: Dictionary = stations()[0]
	_start(s, 6.0)
	_node("c172").update(0.25)
	_radios().update(0.1)
	var b := "avionics/nav%d/" % n
	if not Props.get_b(b + "valid") or not Props.get_b(b + "gs_valid") or str(Props.get_v(b + "ident")) != str(s.ident):
		return "the glide slope dial (NAV%d, %.2f MHz) should receive %s: LOC %s GS %s" % [n, _freq(n), s.ident,
			Props.get_b(b + "valid"), Props.get_b(b + "gs_valid")]
	return ""


## Each aircraft's own radio is tuned, with its course, and the other radio is left to the pilot.
func test_each_aircraft_tunes_its_ils_radio_only() -> String:
	var s: Dictionary = stations()[0]
	for id in RADIO:
		if not AircraftDef.installed(id):
			continue
		_start(s, 6.0)
		_node(id).update(0.25)
		var n: int = RADIO[id]
		if absf(_freq(n) - float(s.mhz)) > 0.001 or absf(_freq(3 - n) - OTHER_MHZ) > 0.001:
			return "%s: NAV%d should be on %.2f and the other left alone, got NAV1 %.2f NAV2 %.2f" % [id, n, s.mhz, _freq(1), _freq(2)]
		if absf(wrapf(Props.get_f("controls/nav%d/obs_deg" % n) - NavDatabase.ils_course_mag(s), -180.0, 180.0)) > 0.01:
			return "%s: the course of NAV%d follows" % [id, n]
		if not Props.get_b("avionics/ils_auto/active"):
			return "%s: the tuning should show as active" % id
	return ""


## The manual override watches the radio that is auto-tuned: NAV2 is free on the C172, NAV1 is the pilot's once touched.
func test_c172_manual_tune_is_seen_on_nav1_only() -> String:
	var s: Dictionary = stations()[0]
	_start(s, 6.0)
	var n := _node("c172")
	n.update(0.25)
	Props.set_v("controls/nav2/freq_mhz", MANUAL_MHZ)
	n.update(0.25)
	if Props.get_b("avionics/ils_auto/manual") or absf(_freq(2) - MANUAL_MHZ) > 0.001:
		return "tuning NAV2 is not an override and stays: manual %s, NAV2 %.2f" % [Props.get_b("avionics/ils_auto/manual"), _freq(2)]
	Props.set_v("controls/nav1/freq_mhz", MANUAL_MHZ)
	n.update(0.25)
	n.update(0.25)
	if not Props.get_b("avionics/ils_auto/manual") or absf(_freq(1) - MANUAL_MHZ) > 0.001:
		return "NAV1 tuned by the pilot stays: %.2f" % _freq(1)
	return ""


## "In use" is the auto-tuned radio too: while NAV1 receives the ILS a change of plan does not retune it.
func test_c172_is_not_retuned_while_nav1_receives_the_ils() -> String:
	var p := pair()
	if p.is_empty():
		return "no airport with two ILS runways in the data"
	_start(p[0], 6.0)
	fly(far(p[0], 60.0), float(p[0].course_true))  # not lined up with either runway: the plan decides
	var n := _node("c172")
	n.update(0.25)
	Props.set_v("avionics/nav1/kind", "ILS")
	Props.set_v("avionics/nav1/valid", true)
	Props.set_v("avionics/nav1/ident", p[0].ident)
	plan_of(p[1])
	n.update(0.25)
	if absf(_freq(1) - float(p[0].mhz)) > 0.001:
		return "receiving %s: no retune, NAV1 %.2f" % [p[0].ident, _freq(1)]
	Props.set_v("avionics/nav1/valid", false)
	n.update(0.25)
	return "" if absf(_freq(1) - float(p[1].mhz)) < 0.001 else "signal gone: NAV1 %.2f, want %.2f" % [_freq(1), p[1].mhz]
