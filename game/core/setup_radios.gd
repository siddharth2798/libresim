class_name SetupRadios
extends RefCounted
## Radios at the start of a flight (world/flight.gd _reset):
##   an air start tunes COM1 to the arrival airport's approach / tower frequency;
##   a lesson or challenge setup's "radios" tunes NAV1: {"nav1": {"ils": ["VABB", "27"]}} picks that runway's ILS from
##   the nav database (ils.json) and sets the frequency and the OBS to its course. An unknown ILS leaves NAV1 alone.


static func apply(setup: Dictionary, db: NavDatabase, airport: String, airborne: bool) -> void:
	if airborne:
		var mhz := AtcFacilities.arrival_mhz(db.coms.get(airport, []))
		if mhz > 0.0:
			Props.set_v("controls/com1/freq_mhz", mhz)
	var nav1: Dictionary = (setup.get("radios", {}) as Dictionary).get("nav1", {})
	if nav1.has("ils"):
		tune_ils(db.ils, 1, str(nav1.ils[0]), str(nav1.ils[1]))


## Tune NAV`n` to the ILS of `airport` runway `runway`; returns the station ({} when there is none).
static func tune_ils(stations: Array, n: int, airport: String, runway: String) -> Dictionary:
	var s := IlsPick.for_runway(stations, [airport], runway)
	if s.is_empty():
		push_warning("setup radios: no ILS for %s %s" % [airport, runway])
		return s
	Props.set_v("controls/nav%d/freq_mhz" % n, float(s.mhz))
	Props.set_v("controls/nav%d/obs_deg" % n, float(roundi(NavDatabase.ils_course_mag(s))))  # the published magnetic course
	return s
