extends Node
## The 2D panel of the outside views on every aircraft (panel.json "overlay" and "pieces"): the Full layout leaves the middle of
## the screen, where the aircraft and the runway are, clear, and Options > Screen layout can move, resize and switch every
## piece, with every panel instrument in one of them. Uses a throw-away ui.cfg.

const CFG := "user://test_panel_layouts.cfg"
const CLEAR := Rect2(0.38, 0.12, 0.24, 0.67)  # fractions of the screen: the aircraft in the chase view and what is ahead of it
const SCREENS := [Vector2(1280, 720), Vector2(1280, 800), Vector2(1920, 1080), Vector2(960, 540), Vector2(640, 360)]  # the small ones: UI scale 2

var _made: Array = []
var _old_cfg := ""
var _old_aircraft: String = ""


func _begin() -> void:
	if _old_cfg == "":
		_old_cfg = ScreenLayout.cfg_path
		_old_aircraft = Session.setup.aircraft
	ScreenLayout.cfg_path = CFG
	DirAccess.remove_absolute(ProjectSettings.globalize_path(CFG))


func teardown() -> void:  # run_tests.gd calls this after every test
	for n in _made:
		if is_instance_valid(n):
			n.free()
	_made.clear()
	if _old_cfg == "":
		return
	DirAccess.remove_absolute(ProjectSettings.globalize_path(CFG))
	ScreenLayout.cfg_path = _old_cfg
	Session.setup.aircraft = _old_aircraft
	InstrumentPanel.clear_cache()


func _overlay() -> Control:
	var ov: Control = load("res://ui/panel_overlay.gd").new()
	_made.append(ov)
	return ov


func test_the_full_layout_leaves_the_middle_of_the_screen_clear() -> String:
	_begin()
	var ov := _overlay()
	ov.layout = ov.LAYOUTS.find("Full")
	for id in AircraftDef.list_ids():
		Session.setup.aircraft = id
		InstrumentPanel.clear_cache()
		for vs: Vector2 in SCREENS:
			var clear := Rect2(CLEAR.position * vs, CLEAR.size * vs)
			var seen := []
			for pl in ov.placements(vs):
				var r: Rect2 = pl[1]
				if r.intersects(clear):
					return "%s on %s: %s covers the middle of the view (%s)" % [id, vs, pl[0], r]
				if not Rect2(Vector2.ZERO, vs).grow(1.0).encloses(r):
					return "%s on %s: %s is off screen (%s)" % [id, vs, pl[0], r]
				for o in seen:
					if r.intersects(o[1]):
						return "%s on %s: %s overlaps %s" % [id, vs, pl[0], o[0]]
				seen.append(pl)
	return ""


## The map credits (licence text, always shown) once lay over the switch labels.
func test_the_full_layout_and_the_map_credits_do_not_overlap() -> String:
	_begin()
	var ov := _overlay()
	ov.layout = ov.LAYOUTS.find("Full")
	for vs: Vector2 in [Vector2(1280, 720), Vector2(1280, 800), Vector2(1920, 1080)]:
		var sv := SubViewport.new()
		sv.size = Vector2i(vs)
		add_child(sv)
		_made.append(sv)
		var credits := Control.new()
		credits.set_script(load("res://ui/credits_screen.gd"))
		sv.add_child(credits)
		var line: Label = credits._attr
		var top := vs.y + line.offset_bottom - line.get_line_count() * line.get_line_height()  # the laid-out text, before a frame
		if line.get_line_count() < 1 or top > vs.y - 10.0:
			return "the credits line was not laid out on %s" % vs
		for id in AircraftDef.list_ids():
			Session.setup.aircraft = id
			InstrumentPanel.clear_cache()
			for pl in ov.placements(vs):
				var r: Rect2 = pl[1]
				if absf(r.get_center().x - vs.x * 0.5) < 1.0 and r.end.y > top:
					return "%s on %s: %s ends at %.0f, the credits start at %.0f" % [id, vs, pl[0], r.end.y, top]
	return ""


func test_the_full_layout_still_shows_the_whole_panel() -> String:
	_begin()
	for id in AircraftDef.list_ids():
		var raw: Dictionary = AircraftDef.load_def(id).json("panel")
		var got := []
		for piece in raw.overlay.Full:
			got.append_array(piece.items)
		for item in InstrumentPanel.rects_of(InstrumentPanel.normalize(raw)):
			if got.count(item) != 1:
				return "%s: %s is in the Full layout %d times" % [id, item, got.count(item)]
	return ""


func test_every_instrument_can_be_placed_on_every_aircraft() -> String:
	for id in AircraftDef.list_ids():
		var def := AircraftDef.load_def(id)
		var offered := []
		for c in ScreenLayout.catalog(def):
			offered.append_array(c.items)
		for item in InstrumentPanel.rects_of(InstrumentPanel.normalize(def.json("panel"))):
			if not item in offered:
				return "%s: Options > Screen layout has no piece with %s" % [id, item]
	return ""


## Through the options page itself, with the mouse, and then in the flight's overlay.
func test_every_piece_moves_resizes_and_switches_on_every_aircraft() -> String:
	_begin()
	var sv := SubViewport.new()
	sv.size = Vector2i(1280, 720)
	add_child(sv)
	_made.append(sv)
	var tab := ScreenLayoutTab.new()
	sv.add_child(tab)
	var ov := _overlay()
	ov.layout = ov.LAYOUTS.find("Custom")
	for id in AircraftDef.list_ids():
		tab.select_aircraft(id)
		var p := tab.preview
		p.size = Vector2(640, 360)
		if p.def == null or p.def.id != id:
			return "the options page does not offer %s" % id
		Session.setup.aircraft = id
		InstrumentPanel.clear_cache()
		for c in ScreenLayout.catalog(p.def):
			for other in p.pieces:  # one piece at a time, so nothing lies on top of it
				p.pieces[other].on = false
			p.hud_on = false
			tab.set_piece_on(true, c.id)
			p.pieces[c.id].merge({"x": 0.1, "y": 0.1, "h": 0.08}, true)
			var b := p.box(c.id)
			_drag(p, b.get_center(), b.get_center() + Vector2(30, 40))
			var moved := p.box(c.id)
			if not moved.position.is_equal_approx(b.position + Vector2(30, 40)):
				return "%s %s: a drag moved it from %s to %s" % [id, c.id, b.position, moved.position]
			_drag(p, moved.end - Vector2(1, 1), moved.end + Vector2(0, 8))
			var big := p.box(c.id)
			if big.size.y < moved.size.y + 4.0:
				return "%s %s: dragging the corner did not resize it (%s, was %s)" % [id, c.id, big.size, moved.size]
			var shown: Array = ov.placements(Vector2(1920, 1080))
			var want := Rect2(big.position * 3.0, big.size * 3.0)  # the preview is a third of that screen
			if shown.size() != 1 or shown[0][0] != c.items or not (shown[0][1] as Rect2).is_equal_approx(want):
				return "%s %s: the flight shows %s, the options page %s" % [id, c.id, shown, want]
	return ""


func _drag(p: Control, from: Vector2, to: Vector2) -> void:
	for step in [[from, true], [to, null], [to, false]]:
		var e: InputEventMouse
		if step[1] == null:
			e = InputEventMouseMotion.new()
		else:
			e = InputEventMouseButton.new()
			e.button_index = MOUSE_BUTTON_LEFT
			e.pressed = step[1]
		e.position = step[0]
		p._gui_input(e)
