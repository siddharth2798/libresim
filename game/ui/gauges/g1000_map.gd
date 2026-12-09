class_name G1000Map
extends Control
## Moving map page of the G1000 NXi-style MFD (child of g1000_mfd.gd, clipped to the map area). It reuses the in-flight
## moving map (ui/moving_map.gd, the flight scene's UI/Map): its imagery tiles, nav database, runways and breadcrumb
## track, drawn with the same MapView / MapTiles / MapFeatures / MapRouteLayer code as the mini-map (ui/mini_map.gd).
## Heading up, the aircraft two thirds down, a range ring at controls/g1000/map_range_nm (nm from the aircraft to the
## ring; the MFD's wheel steps it). Without the flight scene's map (menus, tests) it draws the ring and the aircraft only.
## Drawn when the MFD is (it redraws this child from its own paint, so the panel's 30 Hz refresh drives both).

const RANGES := [1.0, 2.0, 5.0, 10.0, 20.0, 40.0, 80.0, 150.0]
const AHEAD := 0.17  # the aircraft sits this fraction of the height below the centre

var view := MapView.new()
var source: Control  # ui/moving_map.gd (found once in the flight scene)
var _looked := false
var _plan := RoutePlan.new()
var _plan_key := ""
var _font: Font


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE  # the MFD takes the wheel (range) and clicks
	clip_contents = true
	_font = ThemeDB.fallback_font


func _find_source() -> void:
	if _looked or not is_inside_tree():
		return
	_looked = true
	var scene := get_tree().current_scene
	var m := scene.get_node_or_null("UI/Map") if scene != null else null
	if m != null and "tiles" in m:
		source = m


static func range_nm() -> float:
	return clampf(Props.get_f("controls/g1000/map_range_nm", 10.0), RANGES[0], RANGES[-1])


## The next range step from `nm` (dir +1 = farther).
static func step_range(nm: float, dir: float) -> float:
	var i := RANGES.find(nm)
	if i < 0:
		i = 3
	return RANGES[clampi(i + (1 if dir > 0.0 else -1), 0, RANGES.size() - 1)]


func _draw() -> void:
	_find_source()
	var p3: Vector3 = Props.get_v("fdm/position_enu", Vector3.ZERO)
	var here := Vector2(p3.x, p3.y)
	var hdg := Props.get_f("fdm/heading_rad")
	var ring_px := size.y * (0.5 + AHEAD) * 0.62
	view.size = size
	view.m_per_px = range_nm() * MapView.NM / maxf(ring_px, 1.0)
	view.target_m_per_px = view.m_per_px
	view.rot = -hdg
	view.centre = here + Vector2(sin(hdg), cos(hdg)) * size.y * AHEAD * view.m_per_px
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.05, 0.1))
	var ok := source != null and source.get("tiles") != null and source.get("db") != null
	if ok:
		source.tiles.process()
		var level := MapView.level_for(view.m_per_px, source.tiles.cache.levels.size())
		source.tiles.draw(self, view, level, Color(0.62, 0.62, 0.62))
		var taken: Array = []
		var legs := _legs(here)
		MapRouteLayer.reserve(view, legs, _font, taken, MapFeatures.marker_rects(view, source.db))
		MapFeatures.draw_airports(self, view, source.db, source.runways, _font, taken)
		MapFeatures.draw_navaids(self, view, source.db, _font, taken)
		MapFeatures.draw_track(self, view, source.track())
		MapRouteLayer.draw(self, view, legs, Props.get_f("fdm/groundspeed_mps"), _font, taken)
	var me := view.to_px(here)
	draw_arc(me, ring_px, 0.0, TAU, 96, Color(0.9, 0.9, 0.9, 0.55), 1.5, true)
	var lab := "%s" % (("%.0f" % range_nm()) if range_nm() >= 1.0 else ("%.1f" % range_nm()))
	MapStyle.pill(self, _font, lab + " NM", me + Vector2(-ring_px * 0.7071, -ring_px * 0.7071), 13, Color.WHITE, MapStyle.PANEL)
	MapFeatures.draw_aircraft(self, me, hdg, view.rot)
	if not ok:
		MapStyle.text(self, _font, "MAP DATA NOT AVAILABLE", Vector2(12, size.y - 14), 13, Color(0.7, 0.7, 0.7))
	_fields()


## Data fields along the top: ground speed, track (magnetic), time to the active waypoint.
func _fields() -> void:
	var k := size.y / 536.0
	var fs := maxi(int(14.0 * k), 8)
	draw_rect(Rect2(Vector2(6, 6) * k, Vector2(330, 24) * k), Color(0.0, 0.0, 0.0, 0.7))
	var y := 23.0 * k
	var gs := Units.mps_to_kt(Props.get_f("fdm/groundspeed_mps"))
	var trk := G1000Data.mag_deg(Props.get_f("fdm/track_rad" if gs > 5.0 else "fdm/heading_rad"))
	var mag := Color(1.0, 0.25, 0.95)
	draw_string(_font, Vector2(12 * k, y), "GS", HORIZONTAL_ALIGNMENT_LEFT, -1, fs - 2, Color.WHITE)
	draw_string(_font, Vector2(36 * k, y), "%dKT" % roundi(gs), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, mag)
	draw_string(_font, Vector2(110 * k, y), "TRK", HORIZONTAL_ALIGNMENT_LEFT, -1, fs - 2, Color.WHITE)
	draw_string(_font, Vector2(142 * k, y), "%03d°" % posmod(roundi(trk), 360), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, mag)
	if Props.get_b("avionics/gps/valid"):
		draw_string(_font, Vector2(206 * k, y), "ETE", HORIZONTAL_ALIGNMENT_LEFT, -1, fs - 2, Color.WHITE)
		draw_string(_font, Vector2(238 * k, y), str(Props.get_v("avionics/gps/ete", "--")), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, mag)


func _legs(here: Vector2) -> Array:
	var next: Array = Props.get_v("controls/gps/route_next", [])
	var target := str(Props.get_v("controls/gps/target", ""))
	var key := "%s|%s|%d" % [target, ",".join(PackedStringArray(next)), int(Props.get_v(RouteSetup.REV_PROP, 0))]
	if key != _plan_key:
		_plan_key = key
		_plan = RoutePlan.from_idents(target, next, source.db.position_of)
	return _plan.legs(here)
