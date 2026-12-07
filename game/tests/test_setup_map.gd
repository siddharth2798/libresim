extends Node
## The setup map (UI plan C, phase C2: ui/menu/setup_map.gd, setup_map_airport.gd, setup_map_draw.gd): it frames the
## selected airport, picks airports by click and by the centre cross, tells a click from a drag, and up close picks the
## selected airport's stands and runway ends with the same maths as the old airport diagram. Headless (no imagery).

var _nodes: Array[Node] = []


func teardown() -> void:
	for n in _nodes:
		if is_instance_valid(n):
			n.free()
	_nodes.clear()


func _map() -> SetupMap:
	var m := SetupMap.new()
	m.size = Vector2(900, 600)
	add_child(m)
	m.size = Vector2(900, 600)
	m.set_data(RouteEdit.db(), RoutePageData.airports())
	_nodes.append(m)
	return m


func _click(m: SetupMap, at: Vector2, to := Vector2.INF) -> void:
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	down.position = at
	m._gui_input(down)
	if to != Vector2.INF:
		var mv := InputEventMouseMotion.new()
		mv.position = to
		mv.relative = to - at
		m._gui_input(mv)
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	up.position = to if to != Vector2.INF else at
	m._gui_input(up)


func _key(m: SetupMap, code: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = true
	m._gui_input(e)


func test_frames_the_selected_airport() -> String:
	var m := _map()
	if m.airport_pos("VABB") == null:
		return "no nav data for VABB"
	m.show_airport("VABB")
	if not m.view.centre.is_equal_approx(m.airport_pos("VABB")):
		return "the view should centre on the selected airport"
	if absf(m.view.across_nm() - SetupMap.FIT_NM) > 0.5:
		return "the view should be %.0f nm across, is %.1f" % [SetupMap.FIT_NM, m.view.across_nm()]
	m.view.pan_px(Vector2(300, 200))
	_key(m, KEY_HOME)
	return "" if m.view.centre.is_equal_approx(m.airport_pos("VABB")) else "Home should frame the airport again"


func test_click_picks_an_airport_and_a_drag_only_pans() -> String:
	var m := _map()
	m.show_airport("VABB")
	var got := []
	m.airport_picked.connect(func(id): got.append(id))
	var pune: Vector2 = m.view.to_px(m.airport_pos("VAPO"))
	if m.airport_at(pune) != "VAPO":
		return "the airport under its ring should be VAPO, got '%s'" % m.airport_at(pune)
	_click(m, pune)
	if got != ["VAPO"]:
		return "a click on Pune should pick it: %s" % [got]
	var before := m.view.centre
	_click(m, pune, pune + Vector2(120, 40))
	if got.size() != 1:
		return "a drag must not pick"
	if m.view.centre.is_equal_approx(before):
		return "a drag should pan the map"
	if m.airport_at(Vector2(2, 2)) != "":
		return "a corner far from any airport picks nothing"
	return ""


func test_enter_picks_under_the_centre_cross_and_keys_zoom() -> String:
	var m := _map()
	m.show_airport("VAJJ")
	var got := []
	m.airport_picked.connect(func(id): got.append(id))
	_key(m, KEY_ENTER)
	if got != ["VAJJ"]:
		return "Enter should pick the airport under the centre: %s" % [got]
	var t := m.view.target_m_per_px
	_key(m, KEY_EQUAL)
	if m.view.target_m_per_px >= t:
		return "+ should zoom in"
	_key(m, KEY_MINUS)
	_key(m, KEY_MINUS)
	return "" if m.view.target_m_per_px > t else "- should zoom out"


func test_close_zoom_picks_stands_and_runway_ends() -> String:
	var m := _map()
	var apt: Dictionary = m._by_icao.get("VABB", {})
	if apt.is_empty() or apt.stands.is_empty():
		return "VABB has no stands in the data"
	m.show_airport("VABB")
	m.stands = apt.stands.slice(0, 6)
	var st: Dictionary = m.stands[3]
	var far := m.pick_at(m.view.to_px(Vector2(st.x, st.y)))
	if far.get("kind", "") == "stand":
		return "at the region scale stands are not picked"
	m.frame_close()
	if not SetupMapAirport.close(m.view):
		return "frame_close should zoom in past CLOSE_NM"
	m.view.centre = Vector2(st.x, st.y)
	var got := []
	m.stand_picked.connect(func(s): got.append(s.get("name", "")))
	m.runway_picked.connect(func(id): got.append("rw " + id))
	_click(m, m.view.to_px(Vector2(st.x, st.y)))
	if got != [str(st.get("name", ""))]:
		return "a click on the stand's dot should pick it: %s" % [got]
	var w: Dictionary = apt.runways[0]
	m.view.centre = Vector2(w.ends[0].x, w.ends[0].y)
	var h := m.pick_at(m.view.to_px(Vector2(w.ends[0].x, w.ends[0].y)))
	if h.get("kind", "") != "runway" or h.get("ident", "") != str(w.ends[0].ident):
		return "the runway end should pick %s, got %s" % [w.ends[0].ident, h]
	return ""


func test_airport_layer_uses_the_diagram_maths() -> String:
	var view := MapView.new()
	view.size = Vector2(640, 480)
	view.centre = Vector2(-55997, 37576)
	view.set_across_nm(2.0)
	var v := SetupMapAirport.view_dict(view)
	for p in [Vector2(-55990, 37580), Vector2(-56500, 37000), Vector2(-55000, 38000)]:
		if not AirportMapMath.to_screen(v, p).is_equal_approx(view.to_px(p)):
			return "AirportMapMath and MapView disagree at %s: %s vs %s" % [p, AirportMapMath.to_screen(v, p), view.to_px(p)]
	view.set_across_nm(SetupMapAirport.CLOSE_NM + 1.0)
	return "" if not SetupMapAirport.close(view) else "wider than CLOSE_NM is not close"


func test_hover_names_the_airport() -> String:
	var m := _map()
	m.show_airport("VABB")
	var tip := m._get_tooltip(m.view.to_px(m.airport_pos("VABB")))
	return "" if tip.begins_with("VABB · ") and tip.contains("longest runway") else "tooltip: '%s'" % tip


func test_draws_headless_without_errors() -> String:
	var m := _map()
	m.show_airport("VABB")
	m.queue_redraw()
	m.frame_close()
	m.stands = m._by_icao["VABB"].stands.slice(0, 3)
	m.sel = {"stand": str(m.stands[0].get("name", "")), "runway": "27"}
	m.start = {"pos": Vector2(m.stands[0].x, m.stands[0].y), "heading": 90.0, "from": Vector2.INF}
	m.queue_redraw()
	return "" if m._imagery() == null else "headless runs load no imagery"
