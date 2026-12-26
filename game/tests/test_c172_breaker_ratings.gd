extends RefCounted
## The C172 breakers' ratings and trip times against the published ones (aircraft/c172/breakers.json _doc; FINDINGS_c172_2
## C172-27). Before, NAV/COM stood at 5 A and most ratings were estimates.

const PATH := "controls/electrical/breakers/"


## Ratings from Cessna's wiring diagrams (the file's _doc): NAV/COM 8 A each; landing and taxi lights share 15 A.
func test_the_ratings_are_the_published_ones() -> String:
	var err := ""
	for b in CircuitBreakers.data(AircraftDef.load_def("c172")).breakers:
		var want: float = {"flap": 10.0, "ldg_lt": 15.0, "radio_1": 8.0, "radio_2": 8.0}.get(b.id, 5.0)
		if err == "" and (float(b.amps) != want or not "published" in b.source):
			err = "%s is %s A (%s), published %s A" % [b.id, b.amps, b.source, want]
	return err


## Seconds to trip at a multiple of the rating: the Mechanical Products Series 16 data sheet, 25 C, [5-7.5 A, 8-70 A].
func test_the_trip_times_are_in_the_published_band() -> String:
	var saved := Props.dump("")
	var err := ""
	var bands := {2.0: [[4.0, 15.0], [5.0, 30.0]], 3.0: [[1.4, 5.2], [1.5, 7.5]], 4.0: [[0.75, 3.0], [0.8, 4.5]],
		5.0: [[0.5, 1.8], [0.5, 2.8]], 6.0: [[0.35, 1.25], [0.4, 1.9]], 8.0: [[0.2, 0.8], [0.2, 1.1]],
		10.0: [[0.16, 0.66], [0.15, 0.78]], 1.35: [[0.0, 3600.0], [0.0, 3600.0]], 1.0: [[INF, INF], [INF, INF]]}
	for i in 2:
		for m in bands:
			var t := _trip_s(["pitot_heat", "flap_motor"][i], ["pitot_ht", "flap"][i], [5.0, 10.0][i] * m)
			if err == "" and (t < bands[m][i][0] or t > bands[m][i][1]):
				err = "%s times the rating trips in %.2f s, published %s" % [m, t, bands[m][i]]
	Props._p.clear()
	Props.restore(saved)
	return err


func _trip_s(load_name: String, id: String, amps: float) -> float:
	Props.set_v(PATH + id, 1)
	var b := CircuitBreakers.new(AircraftDef.load_def("c172"))
	for i in 36000:  # ten minutes
		b.begin()
		b.draw(load_name, amps)
		b.finish(1.0 / 60.0, 28.0)
		if Props.get_f(PATH + id, -1.0) != 1.0:
			return (i + 1) / 60.0
	return INF
