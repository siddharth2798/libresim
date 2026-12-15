class_name ChallengeWindCard
extends PanelContainer
## The wind card of the Challenges page's briefing (challenges_page.gd): a small compass with the runway at its true heading
## and an arrow for the wind, and beside it what the wind does on that runway ("Crosswind from the right", "Headwind",
## "Tailwind", "Calm"), the main component big ("22 kt") with "gusts 28" in the warning colour, and a bar: the steady
## crosswind filled, the gust crosswind lighter, a red tick at the chosen aircraft's crosswind limit with a caption.
## The numbers are the sim's own: ChallengeSetup.facts (headwind_kt, xwind_kt, gust_xwind_kt, wind_side, runway_hdg) and the
## aircraft's limits.max_crosswind_kt (as SetupChecks reads it); an aircraft without one shows no tick and no caption.
## Everything is drawn (no image assets). info() is pure and tested headless (tests/test_challenges_page.gd).

const COMPASS := 104.0
const BAR_H := 10.0

var info := {}  # the last shown info()
var compass: Compass
var bar: Bar
var _what: Label
var _big: Label
var _gust: Label
var _caption: Label


func _init() -> void:
	var sb := ScenicTheme.glass(true, ScenicTheme.RADIUS_CARD, 12.0)
	sb.bg_color = Color(1, 1, 1, 0.05)
	add_theme_stylebox_override("panel", sb)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	add_child(row)
	compass = Compass.new()
	compass.custom_minimum_size = Vector2(COMPASS, COMPASS)
	compass.size_flags_vertical = SIZE_SHRINK_CENTER
	row.add_child(compass)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = SIZE_EXPAND_FILL
	col.size_flags_vertical = SIZE_SHRINK_CENTER
	col.add_theme_constant_override("separation", 6)
	row.add_child(col)
	_what = LessonMapPage.note("")
	col.add_child(_what)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 10)
	col.add_child(line)
	_big = Label.new()
	ScenicTheme.use_font(_big, "bold", 26)
	line.add_child(_big)
	_gust = Label.new()
	_gust.size_flags_vertical = SIZE_SHRINK_END
	_gust.add_theme_color_override("font_color", ScenicTheme.WARN)
	ScenicTheme.use_font(_gust, "medium", 15)
	line.add_child(_gust)
	bar = Bar.new()
	bar.custom_minimum_size = Vector2(80, BAR_H + 8.0)
	bar.size_flags_horizontal = SIZE_EXPAND_FILL
	col.add_child(bar)
	_caption = LessonMapPage.note("")
	col.add_child(_caption)


## Show the wind of facts `f` for an aircraft (`limit_kt` < 0: it states no crosswind limit).
func show_wind(f: Dictionary, limit_kt: float, aircraft_name: String) -> void:
	info = info_of(f, limit_kt, aircraft_name)
	_what.text = info.what
	_big.text = "%d kt" % int(info.kt)
	_gust.text = "gusts %d" % int(info.gust) if info.gust > 0 else ""
	_gust.visible = info.gust > 0
	_caption.text = info.caption
	_caption.visible = info.caption != ""
	bar.set_values(info.xwind, info.gust_xwind, info.limit)
	compass.set_wind(info.runway_hdg, info.wind_dir, info.wind_kt, info.runway)
	tooltip_text = "Wind %03d° at %d kt" % [int(info.wind_dir), int(info.wind_kt)]


## Is the red limit tick drawn (tests)?
func tick_shown() -> bool:
	return bar.limit >= 0.0


## The aircraft's crosswind limit in knots (limits.max_crosswind_kt), -1 when its aircraft.json states none.
static func limit_of(ac: AircraftDef) -> float:
	if ac == null or not ac.section("limits").has("max_crosswind_kt"):
		return -1.0
	return SetupChecks.max_crosswind_kt(ac)


## {what, kt, gust, xwind, gust_xwind, limit, caption, runway_hdg, wind_dir, wind_kt, runway} from the setup facts.
## The big number is the component that dominates (crosswind when it is at least the head or tail wind); gust is that
## component in the gusts (0 when the gusts add less than a knot).
static func info_of(f: Dictionary, limit_kt: float, aircraft_name: String) -> Dictionary:
	var head := float(f.get("headwind_kt", 0.0))
	var xw := float(f.get("xwind_kt", 0.0))
	var gx := maxf(float(f.get("gust_xwind_kt", xw)), xw)
	var kt := float(f.get("wind_kt", 0.0))
	var g := maxf(float(f.get("gust_kt", 0.0)), kt)
	var what := "Calm"
	var big := 0.0
	var gust := 0.0
	if xw >= 0.5 and xw >= absf(head):
		what = "Crosswind from the %s" % str(f.get("wind_side", "right"))
		big = xw
		gust = gx
	elif absf(head) >= 0.5:
		what = "Headwind" if head > 0.0 else "Tailwind"
		big = absf(head)
		gust = big * g / kt if kt > 0.0 else big
		if xw >= 0.5:
			what += ", %d kt across from the %s" % [roundi(xw), str(f.get("wind_side", "right"))]
	var caption := ""
	if limit_kt >= 0.0:
		caption = "Red mark: the %s crosswind limit, %d kt" % [aircraft_name, roundi(limit_kt)]
	return {"what": what, "kt": roundf(big), "gust": roundf(gust) if roundf(gust) > roundf(big) else 0.0,
		"xwind": xw, "gust_xwind": gx, "limit": limit_kt, "caption": caption,
		"runway_hdg": float(f.get("runway_hdg", 0.0)), "wind_dir": float(f.get("wind_dir_deg", 0.0)), "wind_kt": kt,
		"runway": str(f.get("runway", ""))}


## The bar's full scale: the largest of the three with some room past it.
static func bar_top(steady: float, gust: float, limit: float) -> float:
	return maxf(maxf(steady, gust), maxf(limit, 1.0)) * 1.15


## The crosswind bar: steady filled, gusts lighter, the limit a red tick.
class Bar extends Control:
	var steady := 0.0
	var gust := 0.0
	var limit := -1.0

	func set_values(s: float, g: float, lim: float) -> void:
		steady = s
		gust = g
		limit = lim
		queue_redraw()

	func _draw() -> void:
		var top := ChallengeWindCard.bar_top(steady, gust, limit)
		var y := (size.y - BAR_H) * 0.5
		var w := size.x
		draw_rect(Rect2(0, y, w, BAR_H), Color(1, 1, 1, 0.1))
		draw_rect(Rect2(0, y, w * gust / top, BAR_H), Color(ScenicTheme.WARN, 0.35))
		draw_rect(Rect2(0, y, w * steady / top, BAR_H), ScenicTheme.WARN)
		if limit >= 0.0:
			draw_rect(Rect2(w * limit / top - 1.5, 0, 3, size.y), ScenicTheme.BAD)


## The compass: north up, the runway at its true heading (its number at the threshold), the wind blowing in from its direction.
class Compass extends Control:
	var hdg := 0.0
	var wind_dir := 0.0
	var wind_kt := 0.0
	var ident := ""

	func set_wind(h: float, d: float, kt: float, rwy: String) -> void:
		hdg = h
		wind_dir = d
		wind_kt = kt
		ident = rwy
		queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5 - 1.0
		var font := ScenicTheme.font("semibold")
		draw_circle(c, r, Color("17222e"))
		draw_arc(c, r, 0.0, TAU, 48, Color(1, 1, 1, 0.12), 1.0, true)
		draw_string(font, c + Vector2(-4, -r + 13), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, ScenicTheme.FAINT)
		var along := r * 1.3
		draw_set_transform(c, deg_to_rad(hdg))  # local -y is the runway heading
		draw_rect(Rect2(-r * 0.13, -along * 0.5, r * 0.26, along), Color("4a5866"))
		draw_dashed_line(Vector2(0, -along * 0.5 + 6), Vector2(0, along * 0.5 - 16), ScenicTheme.TEXT, 1.5, 5.0)
		draw_string(font, Vector2(-r * 0.13, along * 0.5 - 3), ident, HORIZONTAL_ALIGNMENT_CENTER, r * 0.26, 9, ScenicTheme.TEXT)
		draw_set_transform(Vector2.ZERO)
		if wind_kt < 0.5:
			return
		var u := WindMath.offset_of(wind_dir)  # where the wind comes from
		var tail := c + u * r * 0.92
		var tip := c + u * r * 0.42
		draw_line(tail, tip, ScenicTheme.WARN, 4.0, true)
		var side := Vector2(-u.y, u.x) * 7.0
		draw_polyline(PackedVector2Array([tip + u * 9.0 + side, tip, tip + u * 9.0 - side]), ScenicTheme.WARN, 4.0, true)
