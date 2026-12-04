extends RefCounted
## The sun and moon follow the aircraft (world/sky_site.gd), not a fixed point: IST is the clock all over India, so only
## latitude and longitude change. Real-world reference (timeanddate.com): 14 Feb sunrise Kochi about 06:47, Mumbai about 07:10.
## Every test restores the whole property tree through _guard (even properties it created).

const VOCI := "VOCI"  # Cochin International, about 10.15 N 76.40 E
const VABB := "VABB"  # Mumbai, about 19.09 N 72.87 E
const EQUINOX := 80.0
const FEB := 45.0
const JUN := 172.0


static func _guard(f: Callable) -> String:
	var snap: Dictionary = Props._p.duplicate(true)
	SkySite.clear()
	var err: String = f.call()
	Props._p = snap
	return err


## Highest sun elevation (deg) of the day at a place, searched around local noon in 1 min steps.
static func _noon_elevation(day: float, ll: Vector2) -> float:
	var best := -90.0
	for i in range(11 * 60, 14 * 60):
		best = maxf(best, DayMath.elevation_deg(float(i) / 60.0, day, ll.x, ll.y))
	return best


func test_the_airport_sites_are_where_the_airports_are() -> String:
	var k := SkySite.of_airport(VOCI)
	var m := SkySite.of_airport(VABB)
	if absf(k.x - 10.15) > 0.2 or absf(k.y - 76.40) > 0.2:
		return "VOCI should be near 10.15 N 76.40 E, got %s" % k
	if absf(m.x - 19.09) > 0.2 or absf(m.y - 72.87) > 0.2:
		return "VABB should be near 19.09 N 72.87 E, got %s" % m
	if SkySite.of_airport("ZZZZ") != Vector2(SkyTime.LAT, SkyTime.LON) or SkySite.of_setup({}) != Vector2(SkyTime.LAT, SkyTime.LON):
		return "an unknown airport, or none, is the default site (Mumbai-Pune)"
	if SkySite.of_setup({"airport": VOCI}) != k:
		return "of_setup follows Session.setup.airport"
	return ""


func test_noon_sun_at_an_equinox_differs_by_the_latitude_gap() -> String:
	var k := SkySite.of_airport(VOCI)
	var m := SkySite.of_airport(VABB)
	var ek := _noon_elevation(EQUINOX, k)
	var em := _noon_elevation(EQUINOX, m)
	var gap := m.x - k.x  # degrees of latitude between them (about 8.9)
	if gap < 8.0:
		return "the test needs the two airports 8+ degrees apart, got %.2f" % gap
	if absf((ek - em) - gap) > 0.4:
		return "noon sun at the equinox: Kochi %.2f deg, Mumbai %.2f deg, the difference should be the %.2f deg latitude gap" % [ek, em, gap]
	if ek < 78.0 or em > 72.0:
		return "equinox noon should be about 90 - latitude: Kochi %.1f (want ~80), Mumbai %.1f (want ~71)" % [ek, em]
	return ""


func test_sunrise_at_kochi_is_earlier_than_at_mumbai_in_february() -> String:
	var k := SkySite.of_airport(VOCI)
	var m := SkySite.of_airport(VABB)
	var rk := DayMath.sun_times(FEB, k.x, k.y)
	var rm := DayMath.sun_times(FEB, m.x, m.y)
	if absf(rk.x - (6.0 + 47.0 / 60.0)) > 0.1:
		return "Kochi 14 Feb sunrise should be about 06:47, got %s" % DayMath.clock(rk.x)
	if absf(rm.x - (7.0 + 10.0 / 60.0)) > 0.1:
		return "Mumbai 14 Feb sunrise should be about 07:10, got %s" % DayMath.clock(rm.x)
	var minutes := (rm.x - rk.x) * 60.0
	if minutes < 16.0 or minutes > 30.0:
		return "Kochi sunrise should be about 23 min before Mumbai's, got %.1f min" % minutes
	if rm.y - rk.y < 0.03 or rm.y - rk.y > 0.3 or (rk.y - rk.x) - (rm.y - rm.x) < 0.1:
		return "Kochi sunset is a few minutes before Mumbai's (east is earlier) and its February day is longer, got %s-%s vs %s-%s" % [
			DayMath.clock(rk.x), DayMath.clock(rk.y), DayMath.clock(rm.x), DayMath.clock(rm.y)]
	# the strip's phases follow: 06:55 is day at Kochi and still twilight at Mumbai
	if DayMath.phase_at(6.9, FEB, k.x, k.y) != DayMath.Phase.DAY or DayMath.phase_at(6.9, FEB, m.x, m.y) != DayMath.Phase.TWILIGHT:
		return "06:54 in February: day at Kochi, twilight at Mumbai"
	return ""


func test_the_start_screen_presets_use_the_chosen_airport() -> String:
	var k := SkySite.of_airport(VOCI)
	var dawn_k := WeatherChoices.preset_time(-1.0, FEB, k)
	var dawn_default := WeatherChoices.preset_time(-1.0, FEB)
	if dawn_default - dawn_k < 0.2:
		return "Dawn at Kochi (%s) should be 15+ min before the default's (%s)" % [DayMath.clock(dawn_k), DayMath.clock(dawn_default)]
	var s := {"airport": VOCI, "day_of_year": FEB, "time_h": dawn_k}
	if WeatherChoices.time_match(s) != "Dawn":
		return "a Kochi setup at the Kochi dawn should highlight Dawn, got '%s'" % WeatherChoices.time_match(s)
	s.airport = VABB
	if WeatherChoices.time_match(s) == "Dawn":
		return "the same time at Mumbai is not Mumbai's dawn"
	var strip := DayStrip.new()
	strip.set_state(10.0, FEB, k)
	if strip.site != k:
		return "the day strip keeps the site it is given"
	strip.free()
	return ""


func test_defaults_are_the_old_mumbai_pune_sky() -> String:
	return _guard(func():
		if SkySite.latlon() != Vector2(18.75, 73.4):
			return "no position: the site is Mumbai-Pune, got %s" % SkySite.latlon()
		for hd in [[6.5, FEB], [12.0, FEB], [18.5, JUN], [0.5, 4.0]]:
			var a := SkyTime.sun_position(hd[0], hd[1])
			var b := SkyTime.sun_position(hd[0], hd[1], 18.75, 73.4)
			if a != b:
				return "the default arguments are the old constants: %s vs %s" % [a, b]
			var sk := SkySite.latlon()
			var mo := NightSky.moon_position(hd[0], hd[1])  # (the site is a Vector2: 32-bit floats, hence the tolerance)
			var ms := NightSky.moon_position(hd[0], hd[1], sk.x, sk.y)
			if absf(mo.x - ms.x) > 1e-4 or absf(mo.y - ms.y) > 1e-4:
				return "the moon follows the same default: %s vs %s" % [mo, ms]
		if DayMath.sun_times(FEB) != WeatherVisuals.sun_rise_set(FEB, 18.75, 73.4):
			return "DayMath.sun_times default"
		if SkySite.follow():
			return "no fdm/position_enu: follow() changes nothing"
		return "")


func test_a_flight_start_takes_the_site_before_the_first_frame() -> String:
	return _guard(func():
		var ko := Geo.to_enu(10.15, 76.40)
		Props.set_v("fdm/position_enu", Vector3(0.0, 0.0, 0.0))  # stale: the previous flight
		SkySite.start_at(Vector3(ko.x, ko.y, 5.0))
		var ll := SkySite.latlon()
		if absf(ll.x - 10.15) > 0.01 or absf(ll.y - 76.40) > 0.01:
			return "start_at(Kochi): the site should be 10.15 N 76.40 E, got %s" % ll
		if Props.get_v("fdm/position_enu") != Vector3(ko.x, ko.y, 5.0):
			return "start_at publishes the start position, so the first frame does not read the old one"
		if SkySite.follow():
			return "the first follow() after a start has nothing to change"
		Props.set_v("weather/time_h", 12.0)
		Props.set_v("weather/day_of_year", EQUINOX)
		var el := LightLogic.sun_elev_now()
		var want := DayMath.elevation_deg(12.0, EQUINOX, 10.15, 76.40)
		var old := DayMath.elevation_deg(12.0, EQUINOX)
		if absf(el - want) > 0.05 or absf(el - old) < 5.0:
			return "the cockpit light logic reads the Kochi sun: %.2f deg, want %.2f (Mumbai %.2f)" % [el, want, old]
		return "")


func test_the_site_changes_only_after_a_5_km_move() -> String:
	return _guard(func():
		var a := Geo.to_enu(18.75, 73.40)
		Props.set_v("fdm/position_enu", Vector3(a.x, a.y, 600.0))
		if not SkySite.follow():
			return "the first position takes a site"
		var ll := SkySite.latlon()
		if absf(ll.x - 18.75) > 0.01:
			return "site at the origin, got %s" % ll
		Props.set_v("fdm/position_enu", Vector3(a.x + 1000.0, a.y + 3900.0, 800.0))  # 4.03 km
		if SkySite.follow() or SkySite.latlon() != ll:
			return "4 km from the site: nothing is written"
		Props.set_v("fdm/position_enu", Vector3(a.x, a.y - 5100.0, 800.0))  # 5.1 km south
		if not SkySite.follow():
			return "5.1 km from the site: the site is taken again"
		var moved := SkySite.latlon()
		if ll.x - moved.x < 0.04 or ll.x - moved.x > 0.05:
			return "5.1 km south is 0.046 deg of latitude, got %.4f" % (ll.x - moved.x)
		if Props.get_v(SkySite.KEY_ENU) != Vector2(a.x, a.y - 5100.0):
			return "the point the site was taken at is kept for the next comparison"
		return "")


func test_a_100_km_flight_south_moves_the_sun_without_steps() -> String:
	return _guard(func():
		var a := Geo.to_enu(19.0, 73.0)
		var prev := DayMath.elevation_deg(10.0, FEB, 19.0, 73.0)
		var worst := 0.0
		var writes := 0
		for i in range(0, 1001):  # 100 km in 100 m steps, a step is 1.5 s at 130 kt
			Props.set_v("fdm/position_enu", Vector3(a.x, a.y - 100.0 * i, 600.0))
			if SkySite.follow():
				writes += 1
			var ll := SkySite.latlon()
			var el := DayMath.elevation_deg(10.0, FEB, ll.x, ll.y)
			worst = maxf(worst, absf(el - prev))
			prev = el
		if writes < 18 or writes > 22:
			return "100 km is about 20 site updates of 5 km, got %d" % writes
		if worst > 0.06:
			return "the sun steps %.3f deg at a site update (a 5 km move is 0.045 deg)" % worst
		if absf(SkySite.latlon().x - (19.0 - 100000.0 / 111000.0)) > 0.1:
			return "after 100 km south the site is 0.9 degrees south, got %s" % SkySite.latlon()
		return "")


func test_the_moon_follows_the_site() -> String:
	var k := SkySite.of_airport(VOCI)
	var m := SkySite.of_airport(VABB)
	var a := NightSky.moon_position(0.5, 4.0, k.x, k.y)  # a full moon high around midnight
	var b := NightSky.moon_position(0.5, 4.0, m.x, m.y)
	var gap := rad_to_deg(a.x - b.x)
	if absf(absf(gap) - 8.9) > 2.5:
		return "the full moon at midnight is about the latitude gap higher or lower at Kochi, got %.1f deg" % gap
	return ""
