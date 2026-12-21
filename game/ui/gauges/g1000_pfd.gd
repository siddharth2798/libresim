class_name G1000Pfd
extends Display
## Primary flight display in the style of a Garmin G1000 NXi (original drawing, generic look, no maker marks): the
## attitude across the whole screen (pitch ladder, roll scale with slip / skid, yellow aircraft symbol, magenta single-cue
## flight director while ap/fd), speed and altitude tapes, VSI, glide slope (g1000_tapes.gd), HSI (g1000_hsi.gd),
## NAV / COM bar, AFCS line, OAT / transponder / time bar and wind box (g1000_bars.gd), TAS / GS and the annunciation
## window (g1000_alerts.gd). 800 x 600 design px. Used from panel.json with "kind": "display".
## Reads Props only. Attitude and heading come from an AHRS (fdm/{pitch_rad, roll_rad, heading_rad, track_rad,
## accel_body}, perfect, magnetic through G1000Data.mag_deg and core/mag_field.gd), air data from the pitot-static instruments
## (instruments/{asi_kt, altimeter_ft, vsi_fpm}, so blocked pitots and static ports show), TAS / GS from fdm/{tas_mps,
## groundspeed_mps}. Dark without systems/electrical/powered (PFD 1 is on the battery bus).
## Knobs (click left / right half = -/+, wheel, Shift = x10; right click = sync / standard): HDG box -> controls/g1000/
## hdg_bug_deg (right click: sync to heading), CRS box -> controls/nav{n}/obs_deg of the NAV source (right click: centre
## the needle, TO), ALT SEL box -> controls/g1000/alt_sel_ft (100 ft), BARO box -> instruments/altimeter/kollsman_inhg
## (right click: 29.92 STD; middle click: inHg / hPa, controls/g1000/baro_hpa), CDI label -> controls/g1000/cdi_src
## (GPS, NAV1, NAV2).

const Z := Rect2(0, 40, 800, 534)  # attitude window (under the top bar, above the bottom bar)
const PX_DEG := 8.0
const YELLOW := Color(1.0, 0.86, 0.1)

var _c := Vector2(400, G1000Tapes.CY)
var _alerts: Array = []
var _prev_ias := -1.0
var _prev_ms := 0
var _trend := 0.0


func _init() -> void:
	design = Vector2(800, 600)


func _paint() -> void:
	if not Props.get_b("systems/electrical/powered", true):
		return  # the background is already black
	var pitch := rad_to_deg(Props.get_f("fdm/pitch_rad"))
	var roll := Props.get_f("fdm/roll_rad")
	var hdg := G1000Data.mag_deg(Props.get_f("fdm/heading_rad"))
	var ias := Props.get_f("instruments/asi_kt")
	var ahrs := not Props.get_b("failures/ahrs")  # failed AHRS: red X over attitude and heading, fly the standby gauges
	if ahrs:
		_sphere(pitch, roll)
		_ladder(pitch, roll)
		_roll_scale(roll)
		_flight_director(pitch, roll)
		_symbol()
	else:
		_red_x(Rect2(_c.x - 150, _c.y - 125, 300, 240), "AHRS FAIL")
	G1000Bars.top(self)
	G1000Bars.afcs(self)
	_update_trend(ias)
	G1000Tapes.speed(self, ias, _trend, true)
	G1000Tapes.altitude(self, Props.get_f("instruments/altimeter_ft"), Props.get_f("instruments/vsi_fpm"), true)
	G1000Tapes.vertical_speed(self, Props.get_f("instruments/vsi_fpm"), true)
	G1000Afcs.refs(self, ias)  # GFC 700 references: IAS in FLC, VS in VS
	var src := int(Props.get_v("controls/g1000/cdi_src", 0))
	if src > 0 and Props.get_b("avionics/nav%d/gs_valid" % src):
		G1000Tapes.glide_slope(self, Props.get_f("avionics/nav%d/gs" % src))
	_air_boxes()
	var gs := Units.mps_to_kt(Props.get_f("fdm/groundspeed_mps"))
	if ahrs:
		G1000Hsi.draw(self, hdg, G1000Data.mag_deg(Props.get_f("fdm/track_rad")) if gs > 5.0 else hdg, gs)
	else:
		_red_x(Rect2(G1000Hsi.C.x - 100, G1000Hsi.C.y - 100, 200, 200), "HDG")
	G1000Bars.wind_box(self, Vector2(16, 392), hdg)
	_annunciations()
	G1000Bars.bottom(self)


## A failed source: dark box, red X, the name in red.
func _red_x(r: Rect2, what: String) -> void:
	fill(r, BG)
	line(r.position, r.end, RED, 3.0)
	line(Vector2(r.end.x, r.position.y), Vector2(r.position.x, r.end.y), RED, 3.0)
	txt(r.get_center() + Vector2(0, -8), what, 20, RED, 0)


func _update_trend(ias: float) -> void:
	var now := Time.get_ticks_msec()
	var dt := (now - _prev_ms) / 1000.0
	if _prev_ias >= 0.0 and dt > 0.005 and dt < 1.0:
		_trend = lerpf(_trend, (ias - _prev_ias) / dt * 6.0, clampf(dt / 0.6, 0.0, 1.0))
	_prev_ias = ias
	_prev_ms = now


func _sphere(pitch: float, roll: float) -> void:
	fill(Z, SKY)
	var hy := _c.y + pitch * PX_DEG
	var g := PackedVector2Array()
	for p: Vector2 in [Vector2(-1200, 0), Vector2(1200, 0), Vector2(1200, 1200), Vector2(-1200, 1200)]:
		g.append(DispMath.sphere_point(Vector2(_c.x + p.x, hy + p.y), _c, roll))
	poly(DispMath.clip_poly(g, Z), GROUND)
	_seg(Vector2(_c.x - 1200, hy), Vector2(_c.x + 1200, hy), roll, WHITE, 2.0)


func _seg(a: Vector2, b: Vector2, roll: float, col: Color, w: float) -> void:
	var cl := DispMath.clip_line(DispMath.sphere_point(a, _c, roll), DispMath.sphere_point(b, _c, roll), Z)
	if cl.size() == 2:
		line(cl[0], cl[1], col, w)


func _ladder(pitch: float, roll: float) -> void:
	var win := Rect2(_c.x - 150, _c.y - 125, 300, 240)  # the ladder stays inside the tapes
	for i in range(-36, 37):
		var deg := i * 2.5
		if i == 0 or absf(deg - pitch) > 15.0:
			continue
		var y := _c.y + (pitch - deg) * PX_DEG
		var half := 50.0 if i % 4 == 0 else (25.0 if i % 2 == 0 else 12.0)
		var a := DispMath.sphere_point(Vector2(_c.x - half, y), _c, roll)
		var b := DispMath.sphere_point(Vector2(_c.x + half, y), _c, roll)
		if win.has_point(a) and win.has_point(b):
			line(a, b, WHITE, 2.0)
		if i % 4 == 0:
			for s: float in [-1.0, 1.0]:
				var p := DispMath.sphere_point(Vector2(_c.x + s * (half + 16.0), y), _c, roll)
				if win.has_point(p):
					txt(p, "%d" % absi(int(deg)), 14, WHITE, 0)


func _roll_scale(roll: float) -> void:
	var r := 122.0
	for b in [-60, -45, -30, -20, -10, 10, 20, 30, 45, 60]:
		var a := deg_to_rad(b)
		var len := 14.0 if absi(b) in [30, 60] else 8.0
		line(DispMath.polar(_c, r, a), DispMath.polar(_c, r + len, a), WHITE, 2.0)
	arc(_c, r, deg_to_rad(-60), deg_to_rad(60), WHITE, 2.0)
	arrow(DispMath.polar(_c, r + 2.0, 0.0), PI, 12.0, 7.0, WHITE)  # zero mark, pointing down at the scale
	var a := clampf(-roll, -deg_to_rad(60), deg_to_rad(60))
	arrow(DispMath.polar(_c, r - 2.0, a), a, 14.0, 8.0, WHITE)
	var slip := Adirs.slip_of(Props.get_v("fdm/accel_body", Vector3.ZERO)) * 16.0
	var base := DispMath.polar(_c, r - 18.0, a)
	var along := Vector2(cos(a), sin(a))
	var dn := Vector2(0, 6).rotated(a)
	poly(PackedVector2Array([base + along * (slip - 9), base + along * (slip + 9), base + along * (slip + 11) + dn,
		base + along * (slip - 11) + dn]), WHITE)


func _symbol() -> void:
	for s: float in [-1.0, 1.0]:
		var pts := PackedVector2Array([_c, _c + Vector2(s * 78, 30), _c + Vector2(s * 46, 30), _c + Vector2(0, 12)])
		poly(pts, YELLOW)
		line(_c, _c + Vector2(s * 78, 30), Color(0.35, 0.3, 0.0), 1.5)
	fill(Rect2(_c.x - 130, _c.y - 3, 24, 6), YELLOW)  # the wing bars
	fill(Rect2(_c.x + 106, _c.y - 3, 24, 6), YELLOW)


func _flight_director(pitch: float, roll: float) -> void:
	if not Props.get_b("ap/fd"):
		return
	var up := (rad_to_deg(Props.get_f("ap/fd_pitch_rad")) - pitch) * PX_DEG
	var bank := Props.get_f("ap/fd_roll_rad") - roll
	var o := _c + Vector2(0, -clampf(up, -100.0, 100.0))
	for s: float in [-1.0, 1.0]:
		var pts := PackedVector2Array()
		for p: Vector2 in [Vector2.ZERO, Vector2(s * 86, 30), Vector2(s * 86, 22), Vector2(0, -6)]:
			pts.append(o + p.rotated(bank))
		poly(pts, MAGENTA)


func _air_boxes() -> void:
	var r := G1000Tapes.TAS_R
	fill(r, Color.BLACK)
	frame(r, GREY, 1.0)
	txt(Vector2(r.position.x + 4, r.get_center().y), "TAS", 12, WHITE)
	txt(Vector2(r.end.x - 4, r.get_center().y), "%dKT" % roundi(Units.mps_to_kt(Props.get_f("fdm/tas_mps"))), 15, WHITE, 1)
	var g := Rect2(r.position + Vector2(0, 26), r.size)
	fill(g, Color.BLACK)
	frame(g, GREY, 1.0)
	txt(Vector2(g.position.x + 4, g.get_center().y), "GS", 12, WHITE)
	txt(Vector2(g.end.x - 4, g.get_center().y), "%dKT" % roundi(Units.mps_to_kt(Props.get_f("fdm/groundspeed_mps"))), 15, WHITE, 1)


func _annunciations() -> void:
	G1000Alerts.collect(_alerts)
	if _alerts.is_empty():
		return
	var r := Rect2(694, 392, 104, 8 + 20 * mini(_alerts.size(), 8))
	fill(r, Color.BLACK)
	frame(r, GREY, 1.0)
	for i in mini(_alerts.size(), 8):
		var lvl: int = _alerts[i][1]
		txt_fit(Vector2(r.position.x + 4, r.position.y + 14 + i * 20), _alerts[i][0], 13, 96.0, RED if lvl == 2 else (AMBER if lvl == 1 else WHITE), -1, 9)


# --- knobs -------------------------------------------------------------------------------------------------

func _press(id: String, button: int, p: Vector2) -> void:
	var right := button == MOUSE_BUTTON_RIGHT
	if id == "cdi":
		Props.set_v("controls/g1000/cdi_src", (int(Props.get_v("controls/g1000/cdi_src", 0)) + 1) % 3)
	elif right and id == "hdg":
		Props.set_v("controls/g1000/hdg_bug_deg", float(roundi(G1000Data.mag_deg(Props.get_f("fdm/heading_rad")))))
	elif right and id == "crs":
		var src := int(Props.get_v("controls/g1000/cdi_src", 0))
		if src > 0 and Props.get_b("avionics/nav%d/valid" % src):
			Props.set_v("controls/nav%d/obs_deg" % src, fposmod(roundf(Props.get_f("avionics/nav%d/radial_deg" % src)) + 180.0, 360.0))
	elif right and id == "baro":
		Props.set_v("instruments/altimeter/kollsman_inhg", 29.92)
	elif button == MOUSE_BUTTON_MIDDLE and id == "baro":
		Props.set_v("controls/g1000/baro_hpa", not Props.get_b("controls/g1000/baro_hpa"))
	elif button == MOUSE_BUTTON_LEFT:
		var zone := Rect2()
		for h in _hot:
			if h[1] == id:
				zone = h[0]
		_wheel(id, -1.0 if p.x < zone.get_center().x else 1.0)


func _wheel(id: String, dir: float) -> void:
	var k := 10.0 if Input.is_key_pressed(KEY_SHIFT) else 1.0
	match id:
		"hdg":
			var hb := Props.get_f("controls/g1000/hdg_bug_deg", G1000Data.mag_deg(Props.get_f("fdm/heading_rad")))
			Props.set_v("controls/g1000/hdg_bug_deg", fposmod(roundf(hb) + dir * k, 360.0))
		"crs":
			var src := int(Props.get_v("controls/g1000/cdi_src", 0))
			if src > 0:
				var key := "controls/nav%d/obs_deg" % src
				Props.set_v(key, fposmod(roundf(Props.get_f(key)) + dir * k, 360.0))
		"alt_sel":
			var a := Props.get_f("controls/g1000/alt_sel_ft", roundf(Props.get_f("instruments/altimeter_ft") / 100.0) * 100.0)
			Props.set_v("controls/g1000/alt_sel_ft", clampf(roundf(a / 100.0) * 100.0 + dir * k * 100.0, 0.0, 30000.0))
		"baro":
			var step := 0.01 if not Props.get_b("controls/g1000/baro_hpa") else 100.0 / Units.INHG
			var v := Props.get_f("instruments/altimeter/kollsman_inhg", 29.92) + dir * k * step
			Props.set_v("instruments/altimeter/kollsman_inhg", clampf(v, 27.5, 31.5))
