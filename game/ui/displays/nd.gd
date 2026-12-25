class_name ND
extends Display
## Navigation display in the five EFIS modes (NdModes: ARC, ROSE NAV, ROSE VOR, ROSE LS, PLAN). ARC and ROSE are
## heading up with the compass scale, heading / track / selected-heading marks, range rings, weather radar (forward
## sweep; dry cloud stays black), route (magenta) and nearby airports and VORs; ROSE VOR / LS swap the map for the
## radio's course pointer and deviation (NdModes.draw_radio); PLAN is north up, centred on the active waypoint, map
## only, the aircraft drawn where it is. Header: ground speed / TAS, wind, the active waypoint.
## Reads Props only: instruments/adirs/{heading_deg,
## track_deg}, instruments/pfd/tas_kt, fdm/{groundspeed_mps, position_enu}, controls/fcu/hdg_deg,
## avionics/gps/{valid, ident, dist_nm, ete}, instruments/nd/{route, near, wind_dir_deg, wind_kt}
## (instruments/nd_feed.gd). Writes controls/nd/mode (NdModes) and controls/nd/range_nm
## when the mode / range labels (top left / right under the header) are clicked or wheeled.

const RANGES := [10, 20, 40, 80, 160, 320]
const NM := 1852.0
const TRACK_HOLD_KT := 2.0  # below this ground speed the track is the heading: a parked aircraft's velocity is noise
var _c := Vector2.ZERO
var _r := 0.0
var _rose := false  # a full disc (ROSE modes and PLAN); false = ARC
var _mode := NdModes.ARC
var _range_m := 40.0 * NM
var _hdg := 0.0
var _rot := 0.0  # map rotation, rad: the heading, 0 in PLAN (north up)
var _ref := Vector2.ZERO  # world point (ENU m) at the display centre: the aircraft, in PLAN the active waypoint
var _ac := Vector2.ZERO  # the aircraft on the display
var _wx_key := ""
var _wx: Array = []
var _wx_on := false


func _init() -> void:
	design = Vector2(600, 560)


func _press(id: String, b: int, _p: Vector2) -> void:
	if id == "mode":
		Props.set_v("controls/nd/mode", NdModes.step(NdModes.mode_of(Props.get_f("controls/nd/mode")), -1 if b == MOUSE_BUTTON_RIGHT else 1))
	elif id == "range":
		var i := RANGES.find(int(Props.get_f("controls/nd/range_nm", 40.0)))
		Props.set_v("controls/nd/range_nm", float(RANGES[(i + 1) % RANGES.size()]))


func _wheel(id: String, dir: float) -> void:
	if id == "mode":
		var m := NdModes.mode_of(Props.get_f("controls/nd/mode"))
		var i := clampi(NdModes.KNOB_ORDER.find(m) + int(dir), 0, NdModes.KNOB_ORDER.size() - 1)
		Props.set_v("controls/nd/mode", NdModes.KNOB_ORDER[i])
	elif id == "range":
		var i := maxi(RANGES.find(int(Props.get_f("controls/nd/range_nm", 40.0))), 0)
		Props.set_v("controls/nd/range_nm", float(RANGES[clampi(i + int(dir), 0, RANGES.size() - 1)]))


func _paint() -> void:
	_mode = NdModes.mode_of(Props.get_f("controls/nd/mode"))
	_rose = _mode != NdModes.ARC
	_range_m = Props.get_f("controls/nd/range_nm", 40.0) * NM
	_hdg = Props.get_f("instruments/adirs/heading_deg")
	_c = Vector2(300, 318) if _rose else Vector2(300, 490)
	_r = 200.0 if _rose else 380.0
	var p3: Vector3 = Props.get_v("fdm/position_enu", Vector3.ZERO)
	var me := Vector2(p3.x, p3.y)
	_rot = 0.0 if _mode == NdModes.PLAN else deg_to_rad(_hdg)
	_ref = plan_centre(me, Array(Props.get_v("instruments/nd/route", []))) if _mode == NdModes.PLAN else me
	_ac = DispMath.nd_project(me - _ref, _rot, _range_m, _c, _r)
	if _mode == NdModes.PLAN:
		_rings()
		NdModes.draw_plan_rose(self, _c, _r)
		_map()
		if _vis(_ac):
			NdModes.draw_plan_aircraft(self, _ac, _hdg)
	else:
		_weather()
		_rings()
		if _mode != NdModes.VOR and _mode != NdModes.LS:
			_map()
		_compass()
		NdModes.draw_radio(self, _mode, _c, _r, _hdg)
		_ownship()
	_header()


## PLAN centre: the active waypoint (the first route point), else the aircraft. Pure.
static func plan_centre(me: Vector2, route: Array) -> Vector2:
	return Vector2(route[0].x, route[0].y) if not route.is_empty() else me


## The track to draw: the measured one when moving, the heading when parked (the creep of a parked aircraft on
## its springs points anywhere, and the mark flashed at random angles).
static func track_shown(track_deg: float, hdg_deg: float, gs_kt: float) -> float:
	return track_deg if gs_kt >= TRACK_HOLD_KT else hdg_deg


func _ang(deg: float) -> float:
	return deg_to_rad(DispMath.wrap180(deg - _hdg))


func _vis(p: Vector2) -> bool:
	return p.distance_to(_c) <= _r and (_rose or p.y <= _c.y + 4.0)


## Nose radar under the rings: the forward sweep, blank when the cloud is dry.
func _weather() -> void:
	_wx_on = false
	if not Props.has("fdm/position_enu"):
		return
	var p3: Vector3 = Props.get_v("fdm/position_enu", Vector3.ZERO)
	var me := Vector2(p3.x, p3.y)
	var step := int(roundf(_hdg / WxRadar.BEAM_DEG))
	var key := "%d|%d|%d|%.2f|%.2f|%.2f|%d|%d" % [int(me.x / 2000.0), int(me.y / 2000.0), int(_range_m / 2000.0), Props.get_f("weather/storms"), Props.get_f("weather/precip"), Props.get_f("weather/cloud_cover"), int(Props.get_f("environment/storm_clock_s") / 20.0), step]
	if key != _wx_key:
		_wx_key = key
		_wx = WxRadar.sweep(me, _hdg, _range_m)
	var h := deg_to_rad(_hdg)
	for c in _wx:
		var pts := PackedVector2Array()
		var shown := false
		for rel in WxRadar.corners(float(c.az), float(c.r0), float(c.r1)):
			var s := DispMath.nd_project(rel, h, _range_m, _c, _r)
			pts.append(s)
			if s.distance_to(_c) <= _r and (_rose or s.y <= _c.y + 6.0):
				shown = true
		if not shown:
			continue
		poly(pts, WxRadar.colour(int(c.level)))
		_wx_on = true


func _rings() -> void:
	var span := Vector2(-PI, PI) if _rose else Vector2(-deg_to_rad(52), deg_to_rad(52))
	for k in [0.25, 0.5, 0.75]:
		var n := 36
		for i in n:
			if i % 2 == 0:
				var a0: float = lerpf(span.x, span.y, float(i) / n)
				var a1: float = lerpf(span.x, span.y, float(i + 1) / n)
				arc(_c, _r * k, a0, a1, Color(0.45, 0.47, 0.5), 1.5)
	txt(_c + Vector2(6, -_r * 0.5 - 2) if not _rose else _c + Vector2(6, -_r * 0.5), "%d" % (_range_m / NM / 2.0), 14, WHITE)
	txt(_c + Vector2(6, -_r * 0.25), "%d" % (_range_m / NM / 4.0), 12, Color(0.7, 0.7, 0.72))


func _compass() -> void:
	var lo := -PI if _rose else -deg_to_rad(52)
	var hi := PI if _rose else deg_to_rad(52)
	arc(_c, _r, lo, hi, WHITE, 2.0)
	var h0 := int(floorf((_hdg - 55.0) / 5.0)) * 5 if not _rose else 0
	var h1 := int(_hdg + 55.0) if not _rose else 355
	for h in range(h0, h1 + 1, 5):
		var a := _ang(h)
		if not _rose and absf(a) > deg_to_rad(52):
			continue
		var big := posmod(h, 10) == 0
		line(DispMath.polar(_c, _r, a), DispMath.polar(_c, _r - (14.0 if big else 7.0), a), WHITE, 2.0)
		if big:
			var hh := posmod(h, 360) / 10
			var lab := "%d" % hh
			if hh % 9 == 0:
				lab = {0: "N", 9: "E", 18: "S", 27: "W"}.get(hh, lab) if _rose else lab
			txt(DispMath.polar(_c, _r - 28.0, a), lab, 15, WHITE if hh % 3 == 0 else Color(0.75, 0.75, 0.78), 0)
	# heading index
	var top := DispMath.polar(_c, _r + 2.0, 0.0)
	poly(PackedVector2Array([top, top + Vector2(-8, -14), top + Vector2(8, -14)]), AMBER)
	# selected heading, track
	var sel := Props.get_f("controls/fcu/hdg_deg", -1.0)
	if sel >= 0.0:
		var a := _ang(sel)
		if _rose or absf(a) < deg_to_rad(52):
			arrow(DispMath.polar(_c, _r + 1.0, a), a + PI, 14, 8, CYAN)
	var ta := _ang(track_shown(Props.get_f("instruments/adirs/track_deg"), _hdg, Units.mps_to_kt(Props.get_f("fdm/groundspeed_mps"))))
	var tp := DispMath.polar(_c, _r - 5.0, ta)
	poly(PackedVector2Array([tp + Vector2(0, -8), tp + Vector2(7, 0), tp + Vector2(0, 8), tp + Vector2(-7, 0)]), GREEN)
	line(_c, DispMath.polar(_c, _r - 10.0, ta), GREEN, 2.0)


func _map() -> void:
	if not Props.has("fdm/position_enu"):
		return
	var me := _ref
	var h := _rot
	var on_route := []
	for w in Array(Props.get_v("instruments/nd/route", [])):
		on_route.append(w.id)
	for n in Array(Props.get_v("instruments/nd/near", [])):
		if n.id in on_route:
			continue
		var s := DispMath.nd_project(Vector2(n.x, n.y) - me, h, _range_m, _c, _r)
		if not _vis(s):
			continue
		match str(n.kind):
			"apt":
				dot(s, 5.0, MAGENTA)
				dot(s, 3.0, BG)
				txt(s + Vector2(8, 0), str(n.id), 14, WHITE)
			"vor":
				poly(PackedVector2Array([s + Vector2(0, -7), s + Vector2(6, 0), s + Vector2(0, 7), s + Vector2(-6, 0)]), CYAN)
				txt(s + Vector2(8, 0), str(n.id), 14, CYAN)
			"ndb", "wpt":  # EFIS NDB / WPT options
				poly(PackedVector2Array([s + Vector2(0, -7), s + Vector2(6, 5), s + Vector2(-6, 5)]) if n.kind == "ndb" \
					else PackedVector2Array([s + Vector2(0, -6), s + Vector2(2, -2), s + Vector2(6, 0), s + Vector2(2, 2),
						s + Vector2(0, 6), s + Vector2(-2, 2), s + Vector2(-6, 0), s + Vector2(-2, -2)]), MAGENTA)
				txt(s + Vector2(8, 0), str(n.id), 14, MAGENTA)
	var prev := _ac
	var first := true
	var cstr_on := int(Props.get_f("controls/efis/nd_filter")) == 1  # EFIS CSTR
	for w in Array(Props.get_v("instruments/nd/route", [])):
		var s := DispMath.nd_project(Vector2(w.x, w.y) - me, h, _range_m, _c, _r)
		var a := _clip_to_disc(prev, s)
		if a.size() == 2:
			line(a[0], a[1], MAGENTA, 3.0 if first else 2.0)
		if _vis(s):
			fill(Rect2(s - Vector2(5, 5), Vector2(10, 10)), MAGENTA if not first else WHITE)
			txt(s + Vector2(9, -8), str(w.id), 15, MAGENTA if not first else WHITE)
			if w.has("cstr"):  # a constrained fix is circled: magenta when predicted met, amber when missed; CSTR shows the value
				var col := AMBER if str(w.get("state", "")) == "missed" else MAGENTA
				ring(s, 11.0, col)
				if cstr_on:
					txt(s + Vector2(9, 10), str(w.cstr), 13, col)
		prev = s
		first = false


## Segment a-b limited to the display area (the disc, in ARC mode also above the aircraft).
func _clip_to_disc(a: Vector2, b: Vector2) -> PackedVector2Array:
	var box := Rect2(_c - Vector2(_r, _r), Vector2(_r * 2, _r * 2 if _rose else _r + 4.0))
	var cl := DispMath.clip_line(a, b, box)
	return cl


func _ownship() -> void:
	var c := _c
	line(c + Vector2(0, -16), c + Vector2(0, 18), AMBER, 3.0)
	line(c + Vector2(-16, 2), c + Vector2(16, 2), AMBER, 3.0)
	line(c + Vector2(-6, 16), c + Vector2(6, 16), AMBER, 3.0)


func _header() -> void:
	var gs := Units.mps_to_kt(Props.get_f("fdm/groundspeed_mps"))
	txt(Vector2(8, 14), "GS", 14, WHITE)
	txt(Vector2(34, 14), "%d" % gs, 20, GREEN)
	var air := Props.get_b("instruments/pfd/valid", true)
	txt(Vector2(92, 14), "TAS", 14, WHITE)
	txt(Vector2(124, 14), "%d" % Props.get_f("instruments/pfd/tas_kt") if air else "---", 20, GREEN if air else AMBER)
	var wk := Props.get_f("instruments/nd/wind_kt") if air else 0.0  # the wind is worked out from the TAS
	if wk >= 1.0:
		var wd := Props.get_f("instruments/nd/wind_dir_deg")
		txt(Vector2(592, 14), "%03d/%d" % [roundi(wd), roundi(wk)], 20, GREEN, 1)
		arrow(Vector2(540, 40), _ang(wd) + PI, 14, 6, GREEN)
	else:
		txt(Vector2(592, 14), "---/--", 20, WHITE, 1)
	fill(Rect2(262, 2, 76, 28), Color.BLACK)
	frame(Rect2(262, 2, 76, 28), GREY, 1.5)
	txt(Vector2(300, 16), "%03d" % posmod(roundi(_hdg), 360), 22, GREEN, 0)
	txt(Vector2(8, 50), NdModes.NAMES[_mode], 15, CYAN)
	if _wx_on:
		txt(Vector2(8, 72), "WX", 14, GREEN)
	hot(Rect2(4, 38, 120, 24), "mode")
	txt(Vector2(592, 50), "%d NM" % (_range_m / NM), 15, CYAN, 1)
	hot(Rect2(480, 38, 116, 24), "range")
	if Props.get_b("avionics/gps/valid") and str(Props.get_v("avionics/gps/ident", "")) != "":
		var y := 540.0
		txt(Vector2(8, y), str(Props.get_v("avionics/gps/ident", "")), 18, MAGENTA)
		txt(Vector2(140, y), "%d NM" % roundi(Props.get_f("avionics/gps/dist_nm")), 18, MAGENTA)
		txt(Vector2(260, y), str(Props.get_v("avionics/gps/ete", "--")), 18, MAGENTA)
