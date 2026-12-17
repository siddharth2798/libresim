class_name SetupMapDraw
extends RefCounted
## How the setup map (setup_map.gd) is drawn, back to front: the sea colour, dimmed imagery, the planned route, runways of the airports in
## view (from SHOW_RUNWAYS_NM in), every pickable airport as a ring with its code (labels never overlap: MapStyle.text_free),
## the selected departure in the accent colour, the selected airport up close (SetupMapAirport), the centre cross while
## the map has the keyboard focus (Enter picks under it), the scale bar and the focus frame. Pure statics.

const SHOW_RUNWAYS_NM := 40.0
const RING := Color(0.80, 0.86, 0.92)
const PIN := Color("f5b73b")  # a lesson or challenge starts here (SetupMapAirport.BAY's amber)
const PIN_R := 10.0


static func draw(ci: Control, view: MapView, tiles: MapTiles, db: NavDatabase, by_icao: Dictionary, selected: String,
		stands: Array, sel: Dictionary, start: Dictionary, scale_at: Vector2, legs: Array = []) -> void:
	var size := ci.size
	ci.draw_rect(Rect2(Vector2.ZERO, size), ScenicTheme.MAP_SEA)
	if tiles != null:
		var level := MapView.level_for(view.physical_m_per_px(UiScale.factor), tiles.cache.levels.size())
		tiles.draw(ci, view, level, SetupMap.IMAGERY_TINT)
	var font := ScenicTheme.font("medium")
	var code_font := ScenicTheme.condensed()
	var rect := Rect2(Vector2.ZERO, size).grow(40.0)
	var close := SetupMapAirport.close(view)
	if view.across_nm() <= SHOW_RUNWAYS_NM and not close:
		for id in by_icao:
			for w in by_icao[id].get("runways", []):
				var a := view.to_px(Vector2(w.ends[0].x, w.ends[0].y))
				var z := view.to_px(Vector2(w.ends[1].x, w.ends[1].y))
				if rect.has_point(a) or rect.has_point(z):
					ci.draw_line(a, z, Color(1, 1, 1, 0.85), maxf(2.0, float(w.get("width", 30.0)) / view.m_per_px), true)
	for l in legs:  # the planned route, under the airports (edited on the route map, C3d)
		var a := view.to_px(l.a)
		var b := view.to_px(l.b)
		ci.draw_line(a, b, MapStyle.OUTLINE, 6.0, true)
		ci.draw_line(a, b, MapStyle.ROUTE, 3.0, true)
	var taken: Array = []
	var sel_px := Vector2.INF
	var sp = db.position_of(selected) if db != null and selected != "" else null
	if sp != null:
		sel_px = view.to_px(sp)
		taken.append(Rect2(sel_px - Vector2(22, 22), Vector2(44, 44)))  # the selected ring and its code come first
		taken.append(MapStyle.text_rect(code_font, selected, sel_px + Vector2(28.0, 8.0), 22))
	if db != null and not close:
		for a in db.airports:
			var id := MapFeatures.airport_ident(a)
			if not by_icao.has(id) or id == selected:
				continue
			var p := view.to_px(Vector2(a.x, a.y))
			if not rect.has_point(p):
				continue
			ci.draw_arc(p, 7.0, 0.0, TAU, 20, Color(0, 0, 0, 0.6), 4.0, true)
			ci.draw_arc(p, 7.0, 0.0, TAU, 20, RING, 2.0, true)
			if not MapStyle.text_free(ci, code_font, id, p + Vector2(11.0, 6.0), 16, RING, taken):  # right of the ring, else left
				var w := code_font.get_string_size(id, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
				MapStyle.text_free(ci, code_font, id, p + Vector2(-11.0 - w, 6.0), 16, RING, taken)
	if not close and not start.is_empty() and start.get("from", Vector2.INF) != Vector2.INF:
		SetupMapAirport.draw_start(ci, view, start)  # an air start shows at any zoom: where you begin and the line in
	if close:
		SetupMapAirport.draw(ci, view, by_icao.get(selected, {}), stands, sel, start, font)
	elif sel_px != Vector2.INF and rect.has_point(sel_px):
		ci.draw_circle(sel_px, 20.0, Color(ScenicTheme.ACCENT, 0.2))
		ci.draw_arc(sel_px, 20.0, 0.0, TAU, 32, ScenicTheme.ACCENT, 2.0, true)
		ci.draw_circle(sel_px, 7.0, ScenicTheme.ACCENT)
		MapStyle.text(ci, code_font, selected, sel_px + Vector2(28.0, 8.0), 22, ScenicTheme.TEXT)
	if ci.has_focus():
		var c := size * 0.5
		ci.draw_line(c - Vector2(10, 0), c + Vector2(10, 0), ScenicTheme.ACCENT, 1.5)
		ci.draw_line(c - Vector2(0, 10), c + Vector2(0, 10), ScenicTheme.ACCENT, 1.5)
	MapFeatures.draw_scale_bar(ci, view, scale_at, font)
	ci.draw_rect(Rect2(Vector2.ZERO, size), ScenicTheme.ACCENT if ci.has_focus() else ScenicTheme.LINE, false, 2.0 if ci.has_focus() else 1.0)


## The download symbol by the selected airport when its scenery is not installed: above it, or under it where a pin stands.
static func draw_mark(ci: Control, view: MapView, db: NavDatabase, selected: String, pinned: bool) -> void:
	var lacks := RegionMark.lacks(selected)
	var at = db.position_of(selected) if lacks != "" and db != null else null
	if at != null and Rect2(Vector2.ZERO, ci.size).has_point(view.to_px(at)):
		RegionMark.draw_on_map(ci, view.to_px(at) + Vector2(0.0, 64.0 if pinned else -26.0), lacks)


## Training and Challenges (lesson_map_page.gd): a pin over each airport something starts from, with how many start
## there; the selected airport's pin in the accent colour. Hidden at close zoom, where the airport itself is drawn.
static func draw_pins(ci: Control, view: MapView, db: NavDatabase, pins: Dictionary, selected: String) -> void:
	if db == null or SetupMapAirport.close(view):
		return
	var font := ScenicTheme.font("semibold")
	for icao in pins:
		var at = db.position_of(str(icao))
		if at == null:
			continue
		var p := view.to_px(at)
		if not Rect2(Vector2.ZERO, ci.size).grow(30.0).has_point(p):
			continue
		var head := pin_head(p)
		var col := ScenicTheme.ACCENT if str(icao) == selected else PIN
		ci.draw_line(p, head, Color(0, 0, 0, 0.6), 4.0, true)
		ci.draw_line(p, head, col, 2.0, true)
		ci.draw_circle(head, PIN_R + 1.5, Color(0, 0, 0, 0.6))
		ci.draw_circle(head, PIN_R, col)
		var t := str(pins[icao])
		var w := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		ci.draw_string(font, head + Vector2(-w * 0.5, 5.0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, ScenicTheme.ACCENT_INK)


## Where a pin's head sits for an airport drawn at `p`: up and to the left, clear of the ring and its code.
static func pin_head(p: Vector2) -> Vector2:
	return p + Vector2(-16.0, -26.0)
