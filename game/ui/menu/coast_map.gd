class_name CoastMap
extends Control
## The small map of the scenery regions (core/scenery/regions.json): the coast from Kutch to Kanyakumari, each region filled by what
## it is doing: chosen (accent), installed (green), on its way (faint accent), not there (a dashed outline). Drawn once per
## change; no images.

const SIZE := Vector2(190, 330)
const LON_0 := 68.3
const LAT_0 := 24.1
const K := 20.0  # px a degree of latitude

var states := {}:  # region id -> "on" | "ok" | "half"; missing = not there
	set(v):
		if v != states:
			states = v
			queue_redraw()


func _init() -> void:
	custom_minimum_size = SIZE
	size_flags_vertical = SIZE_SHRINK_BEGIN
	mouse_filter = MOUSE_FILTER_IGNORE


static func px(lon: float, lat: float) -> Vector2:
	return Vector2((lon - LON_0) * 0.966 * K + 6.0, (LAT_0 - lat) * K)


## A region's outline in map pixels; a region with "inset": [x, y, w, h] (Ladakh, 1,700 km north) fills that box instead.
static func outline_px(r: Dictionary) -> PackedVector2Array:
	var ll: Array = r.outline
	if not r.has("inset"):
		return PackedVector2Array(ll.map(func(p): return px(float(p[0]), float(p[1]))))
	var lons: Array = ll.map(func(p): return float(p[0]))
	var lats: Array = ll.map(func(p): return float(p[1]))
	var lo := Vector2(lons.min(), lats.min())
	var span := Vector2(maxf(lons.max() - lo.x, 1e-6), maxf(lats.max() - lo.y, 1e-6))
	var b: Array = r.inset
	return PackedVector2Array(ll.map(func(p): return Vector2(float(b[0]) + (float(p[0]) - lo.x) / span.x * float(b[2]),
		float(b[1]) + (lo.y + span.y - float(p[1])) / span.y * float(b[3]))))


func _draw() -> void:
	draw_style_box(MenuTheme.box(ScenicTheme.MAP_SEA, 12, ScenicTheme.LINE, 0.0), Rect2(Vector2.ZERO, SIZE))
	for r in SceneryRegions.all():
		var pts := outline_px(r)
		var st := str(states.get(r.id, ""))
		var tone: Color = {"on": ScenicTheme.ACCENT, "ok": ScenicTheme.OK, "half": ScenicTheme.ACCENT}.get(st, Color.WHITE)
		draw_colored_polygon(pts, Color(tone, {"on": 0.75, "ok": 0.6, "half": 0.32}.get(st, 0.10)))
		for i in pts.size():
			var a := pts[i]
			var b := pts[(i + 1) % pts.size()]
			if st == "":
				draw_dashed_line(a, b, Color(tone, 0.6), 1.2, 3.0)
			else:
				draw_line(a, b, Color(tone, 0.9), 1.2, true)
	var font := ScenicTheme.font("regular")
	for r in SceneryRegions.all().filter(func(q): return q.has("inset")):  # far off the coast: its name under its box
		var b: Array = r.inset
		draw_string(font, Vector2(float(b[0]), float(b[1]) + float(b[3]) + 13.0), str(r.label), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, ScenicTheme.TEXT)
	for t in SceneryRegions.data().towns:
		var p := px(float(t[1]), float(t[2]))
		var w := font.get_string_size(str(t[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		var inside: bool = t[0] == "Mumbai"  # its region is wide: the name goes to the right of it
		draw_circle(p, 2.6, ScenicTheme.ACCENT_INK if inside and states.has(SceneryRegions.starter()) else ScenicTheme.TEXT)
		draw_string(font, Vector2(px(74.2, 0.0).x if inside else p.x - 6.0 - w, p.y + (12.0 if inside else 4.0)), str(t[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, ScenicTheme.TEXT)
