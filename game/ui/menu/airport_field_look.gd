class_name AirportFieldLook
extends RefCounted
## The look of the airport search box (airport_search.gd) as a drop-down field: a bordered box (accent border while the
## list is open), and while it is not being typed in, the chosen airport as an ICAO badge, its name and a second line
## (the city), with a chevron at the right that points up while the list is open. Pure drawing, no state.

const HEIGHT := 60.0
const PAD_SHOW := 78.0  # left room for the badge while the box shows the chosen airport
const PAD_EDIT := 14.0
const PAD_R := 40.0  # the chevron


## The box: `open` gives the accent border, `edit` the plain text margins (typing) instead of the badge's room.
static func box(open: bool, edit: bool) -> StyleBoxFlat:
	var s := MenuTheme.box(Color(1, 1, 1, 0.07), 12, ScenicTheme.ACCENT if open else Color(1, 1, 1, 0.3), 8.0)
	s.content_margin_left = PAD_EDIT if edit else PAD_SHOW
	s.content_margin_right = PAD_R
	return s


static func apply(f: LineEdit, open: bool, edit: bool) -> void:
	f.add_theme_stylebox_override("normal", box(open, edit))
	f.add_theme_stylebox_override("focus", MenuTheme.box(Color(0, 0, 0, 0), 12, ScenicTheme.ACCENT, 0.0))  # keyboard focus ring
	f.add_theme_color_override("font_color", ScenicTheme.TEXT if edit else Color(0, 0, 0, 0))  # shown: drawn by draw()


## The second line under the name: the city, unless the name already says it.
static func sub_line(e: Dictionary) -> String:
	var city := str(e.get("city", ""))
	return "" if city == "" or city.to_lower() in str(e.get("name", "")).to_lower() else city


## Draw onto the field (from its _draw). `e` is the chosen airport's item ({} if none), `title` its short name.
static func draw(f: LineEdit, e: Dictionary, title: String, open: bool, edit: bool) -> void:
	var h := f.size.y
	_chevron(f, Vector2(f.size.x - PAD_R * 0.5 - 2.0, h * 0.5), open)
	if edit or e.is_empty():
		return
	var bold := ScenicTheme.font("bold")
	var semi := ScenicTheme.font("semibold")
	var reg := ScenicTheme.font("regular")
	var ident := str(e.get("ident", ""))
	var bs := 12
	var bw := bold.get_string_size(ident, HORIZONTAL_ALIGNMENT_LEFT, -1, bs).x + 14.0
	var badge := Rect2(Vector2(12.0, h * 0.5 - 12.0), Vector2(maxf(bw, 50.0), 24.0))
	f.draw_style_box(MenuTheme.box(ScenicTheme.ACCENT, 6, Color(0, 0, 0, 0), 0.0), badge)
	f.draw_string(bold, Vector2(badge.position.x + (badge.size.x - bw) * 0.5 + 7.0, h * 0.5 + bold.get_ascent(bs) * 0.5 - 1.0), ident,
		HORIZONTAL_ALIGNMENT_LEFT, -1, bs, ScenicTheme.ACCENT_INK)
	var x := PAD_SHOW
	var lacks := RegionMark.lacks(str(e.get("id", "")))
	if lacks != "":  # its scenery is not installed: the download symbol, left of the chevron
		RegionMark.draw(f, mark_rect(f).get_center(), lacks)
	var w := maxf(f.size.x - x - PAD_R - (RegionMark.W if lacks != "" else 0.0), 10.0)
	var sub := sub_line(e)
	var ns := 16
	var ss := 13
	var y := h * 0.5 + semi.get_ascent(ns) * 0.5 - 1.0
	if sub != "":
		y = h * 0.5 - 2.0
	f.draw_string(semi, Vector2(x, y), fit(semi, title, ns, w), HORIZONTAL_ALIGNMENT_LEFT, -1, ns, ScenicTheme.TEXT)
	if sub != "":
		f.draw_string(reg, Vector2(x, y + reg.get_height(ss) + 1.0), fit(reg, sub, ss, w), HORIZONTAL_ALIGNMENT_LEFT, -1, ss, ScenicTheme.DIM)


## Where the download symbol sits in the field (a press there asks for the scenery).
static func mark_rect(f: LineEdit) -> Rect2:
	return Rect2(f.size.x - PAD_R - RegionMark.W, 0.0, RegionMark.W, f.size.y)


## `t` cut with "…" to fit `w`.
static func fit(font: Font, t: String, fs: int, w: float) -> String:
	if font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x <= w:
		return t
	while t.length() > 1 and font.get_string_size(t + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w:
		t = t.left(-1)
	return t.strip_edges() + "…"


static func _chevron(f: LineEdit, c: Vector2, up: bool) -> void:
	var d := -1.0 if up else 1.0  # the open list turns it over
	f.draw_polyline(PackedVector2Array([c + Vector2(-5.0, -2.5 * d), c + Vector2(0.0, 2.5 * d), c + Vector2(5.0, -2.5 * d)]),
		ScenicTheme.TEXT, 2.0, true)
