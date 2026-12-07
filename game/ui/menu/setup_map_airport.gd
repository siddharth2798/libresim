class_name SetupMapAirport
extends RefCounted
## The selected airport drawn up close on the setup map (UI plan C, 4.2): below CLOSE_NM across, its taxiways, runways
## with idents and the stands on offer are drawn on the region map and can be picked there, as on the old airport
## diagram. The hit maths is AirportMapMath's: a MapView at rot 0 is the same north-up mapping, so `view_dict` hands
## it {scale, center, size}. Pure statics; setup_map.gd draws with them and tests call them headless.

const CLOSE_NM := 3.0  # below this view width the airport's own detail shows and picks
const GATE := Color("7cc8ff")  # stand with a jet bridge (ScenicTheme.ACCENT)
const BAY := Color("f5b73b")  # remote or GA stand
const MARK := Color("ff6b57")  # your start
const TAXI := Color(0.77, 0.67, 0.36, 0.7)
const RUNWAY := Color(0.86, 0.88, 0.9)


static func close(view: MapView) -> bool:
	return view.across_nm() <= CLOSE_NM


## AirportMapMath's view of a MapView (north up: rot must be 0, as on the setup map).
static func view_dict(view: MapView) -> Dictionary:
	return {"scale": 1.0 / view.m_per_px, "center": view.centre, "size": view.size}


## What is under `px` at this airport: {} for nothing, {kind: "stand", stand} or {kind: "runway", ident}.
static func pick(view: MapView, apt: Dictionary, stands: Array, px: Vector2) -> Dictionary:
	if apt.is_empty() or not close(view):
		return {}
	var h := AirportMapMath.pick(view_dict(view), apt.get("runways", []), stands, px)
	match str(h.get("kind", "")):
		"stand":
			return {"kind": "stand", "stand": stands[int(h.index)]}
		"runway":
			return {"kind": "runway", "ident": str(h.ident)}
	return {}


## Draws the airport's taxiways, runways with idents, stands and the chosen start (only when close()).
## sel: {runway: ident, stand: name}; start: {pos, heading, from (Vector2.INF unless an air start)} or {}.
static func draw(ci: CanvasItem, view: MapView, apt: Dictionary, stands: Array, sel: Dictionary, start: Dictionary, font: Font) -> void:
	if apt.is_empty() or not close(view):
		return
	var v := view_dict(view)
	for t in apt.get("taxiways", []):
		var pts := PackedVector2Array()
		for p in t:
			pts.append(AirportMapMath.to_screen(v, p))
		if pts.size() > 1:
			ci.draw_polyline(pts, TAXI, maxf(15.0 * float(v.scale), 1.5))
	for w in apt.get("runways", []):
		var a := AirportMapMath.to_screen(v, Vector2(w.ends[0].x, w.ends[0].y))
		var z := AirportMapMath.to_screen(v, Vector2(w.ends[1].x, w.ends[1].y))
		ci.draw_line(a, z, RUNWAY, AirportMapMath.strip_px(v, w))
		for i in 2:
			var id := str(w.ends[i].ident)
			var on := id == str(sel.get("runway", ""))
			_text(ci, font, AirportMapMath.end_label_pos(v, w, i), id, ScenicTheme.ACCENT if on else ScenicTheme.TEXT)
	for st in stands:
		var p := AirportMapMath.to_screen(v, Vector2(st.x, st.y))
		var on := str(st.get("name", "")) == str(sel.get("stand", "")) and str(sel.get("stand", "")) != ""
		ci.draw_circle(p, 6.0 if on else 3.5, GATE if st.get("jetbridge", false) else BAY)
		if on:
			ci.draw_arc(p, 7.0, 0.0, TAU, 20, Color.WHITE, 1.5, true)
	if not start.is_empty():
		draw_start(ci, view, start)


## The start: an arrow along the heading, and for an air start the dashed approach line from where you begin.
static func draw_start(ci: CanvasItem, view: MapView, start: Dictionary) -> void:
	var p := view.to_px(start.pos)
	var from: Vector2 = start.get("from", Vector2.INF)
	if from != Vector2.INF:
		var q := view.to_px(from)
		var n := maxi(int(q.distance_to(p) / 12.0), 1)
		for i in n:
			if i % 2 == 0:
				ci.draw_line(q.lerp(p, float(i) / n), q.lerp(p, float(i + 1) / n), Color(MARK, 0.9), 2.0)
	var h := deg_to_rad(float(start.get("heading", 0.0)))
	var f := Vector2(sin(h), -cos(h))
	var r := f.orthogonal()
	var tri := PackedVector2Array([p + f * 14.0, p - f * 9.0 + r * 8.0, p - f * 9.0 - r * 8.0])
	ci.draw_colored_polygon(tri, MARK)
	ci.draw_polyline(tri + PackedVector2Array([tri[0]]), Color.WHITE, 1.5)


static func _text(ci: CanvasItem, font: Font, centre: Vector2, t: String, col: Color, size := 15) -> void:
	var w := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	ci.draw_string(font, centre + Vector2(-w * 0.5, size * 0.35), t, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)
