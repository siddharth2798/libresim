extends Node
## The loading screen's briefing card (ui/loader_briefing.gd, UI plan C loading option 2): what you are about to fly, read
## from the setup; the three loading stages and the line following the real work (the flight scene and aircraft, then
## the ground and the airport from the flight scene's airfield wait); and the veil showing it, in place of the caption
## and spinner, only while a flight loads.

var _nodes: Array[Node] = []


func teardown() -> void:
	for n in _nodes:
		if is_instance_valid(n):
			n.free()
	_nodes.clear()


func _keep(n: Node) -> Node:
	add_child(n)
	_nodes.append(n)
	return n


func test_briefing_reads_the_setup() -> String:
	var b: LoaderBriefing = _keep(LoaderBriefing.new())
	var s: Dictionary = Session.DEFAULT.duplicate(true)
	s.merge({"aircraft": "c172", "airport": "VAPO", "start": "runway", "runway": "28", "time_h": 18.0, "wind_kt": 8.0,
		"wind_dir_deg": 270.0, "callsign": "VT-ABC"}, true)
	b.show_setup(s)
	if b.title.text != "VAPO" or b.where.text != "Runway 28":
		return "airport and where you start: '%s' / '%s'" % [b.title.text, b.where.text]
	if b.values.TIME.text != "18:00 IST" or b.values["CALL SIGN"].text != "VT-ABC" or not b.values.WIND.text.begins_with("270 at 8"):
		return "time, call sign, wind: %s / %s / %s" % [b.values.TIME.text, b.values["CALL SIGN"].text, b.values.WIND.text]
	if b.values.AIRCRAFT.text == "" or not b.values.FUEL.text.ends_with(" gal") or b.values.SKY.text == "":
		return "aircraft, fuel in the aircraft's unit, sky"
	return ""


func test_briefing_names_the_city() -> String:
	var b: LoaderBriefing = _keep(LoaderBriefing.new())
	var s: Dictionary = Session.DEFAULT.duplicate(true)
	for c in [["VAPO", "Pune"], ["VAJJ", "Mumbai (Juhu)"], ["VILH", "Leh"], ["VOCC", "Kochi (Willingdon Island)"]]:
		s.airport = c[0]
		b.show_setup(s)
		if b.title.text != c[0] or b.city.text != c[1]:
			return "the city beside the code: '%s' / '%s'" % [b.title.text, b.city.text]
	b.place(Vector2(1280, 720))
	if b.size.x > LoaderBriefing.W + 0.5 or b.city.autowrap_mode != TextServer.AUTOWRAP_OFF:
		return "the longest city keeps the card's width and one line: %s" % b.size
	var apts := [{"icao": "", "ident": "IN-1", "name": "Hill Strip"}, {"icao": "VXXX", "ident": "VXXX", "name": "Lake Field"}]
	if AirportData.name_in(apts, "VXXX") != "Lake Field" or AirportData.name_in(apts, "IN-1") != "Hill Strip" or AirportData.name_in(apts, "VZZZ") != "":
		return "no city listed: the airport's own name"
	return ""


func test_stages_follow_the_work() -> String:
	var b: LoaderBriefing = _keep(LoaderBriefing.new())
	b.set_progress(false, 0.0, 0.0)
	if not b.stage_labels[0].text.begins_with("▶") or b.bar.value != 0.0 or b.status.text != "Loading flight and aircraft…":
		return "first the flight and the aircraft, no percentage: '%s' %s" % [b.status.text, b.bar.value]
	b.set_progress(true, 1.0, 0.4)
	var marks: Array = b.stage_labels.map(func(l): return l.text.left(1))
	if marks != ["✓", "✓", "▶"] or absf(b.bar.value - 0.7) > 0.001 or not b.status.text.ends_with("70 %"):
		return "then the ground (done) and the airport: %s, %.2f, '%s'" % [marks, b.bar.value, b.status.text]
	if FlightProbe.ground(10, 30) != 0.25 or FlightProbe.ground(0, 5) != 0.0:
		return "the ground's part: shown nodes against those still waiting"
	return ""


func test_veil_shows_the_briefing_only_for_a_flight() -> String:
	var v: BusyOverlay = _keep(BusyOverlay.new())
	v.size = Vector2(1280, 720)
	v._brief(true)
	if v.briefing == null or not v.briefing.visible or v._center.visible:
		return "a flight loading: the briefing in place of the caption and spinner"
	if v.briefing.position.x + v.briefing.size.x > 1280.0 - LoaderBriefing.MARGIN + 0.5 or v.briefing.size.x > LoaderBriefing.W:
		return "on the right, at most %.0f wide: %s %s" % [LoaderBriefing.W, v.briefing.position, v.briefing.size]
	v.briefing.set_progress(true, 1.0, 0.4)  # the longest status line
	for t in LoaderBriefing.TIPS:  # the card picks one at random
		v.briefing.tip_label.text = t
		v.briefing.place(Vector2(1280, 720))
		if v.briefing.position.y < 100.0:
			return "720: the card clears the top bar (top at %.0f with '%s')" % [v.briefing.position.y, t]
	v.briefing.place(Vector2(1920, 1080))
	var b := v.briefing
	if b.size.y > b.get_combined_minimum_size().y + 0.5 or b.position.y < 100.0 or b.position.y + b.size.y > 1080.0 - LoaderBriefing.MARGIN:
		return "1080: as tall as its content, low on the right, clear of the top bar (%s %s)" % [b.position, b.size]
	v.set_progress(0.5, 0.5)
	if absf(v.briefing.bar.value - 0.5) > 0.001:
		return "the flight scene's progress reaches the card"
	v._brief(false)
	return "" if not v.briefing.visible and v._center.visible else "a menu load: no briefing, the caption and spinner"


class FlightProbe:
	static func ground(nodes: int, pending: int) -> float:
		return load("res://world/flight.gd").ground_fraction(nodes, pending)
