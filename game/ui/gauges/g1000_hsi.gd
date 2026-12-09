class_name G1000Hsi
extends RefCounted
## Horizontal situation indicator of the G1000 NXi-style PFD (static helpers drawing on a Display): the heading-up
## compass rose with the lubber line and heading readout, cyan heading bug, magenta ground-track diamond, the course
## pointer and deviation bar of the selected CDI source (GPS magenta, NAV1 / NAV2 green), TO / FROM, the source and
## its distance, and the HDG / CRS boxes either side. Sources: controls/g1000/cdi_src 0 = GPS (avionics/gps/{valid,
## brg_mag, xtk_nm}, 2 nm full scale "ENR"; the course shown is the bearing to the waypoint: no desired track is
## published), 1 / 2 = NAV1 / NAV2 (avionics/nav{n}/{valid, cdi, to_from, kind, dme_nm}, controls/nav{n}/obs_deg).
## Selections: controls/g1000/hdg_bug_deg. Click zones: "hdg", "crs", "cdi".

const C := Vector2(400, 470)
const R := 98.0
const DOT := 24.0  # px per dot, two dots = full scale
const GPS_FULL_NM := 2.0
const NAMES := {0: "N", 9: "E", 18: "S", 27: "W"}


## [valid, deviation -1..1 (+ = fly right), course deg, to_from (1 TO, -1 FROM, 0 none), label, colour, distance nm or -1].
static func source(src: int) -> Array:
	if src == 0:
		var ok := Props.get_b("avionics/gps/valid")
		var dev := clampf(-Props.get_f("avionics/gps/xtk_nm") / GPS_FULL_NM, -1.0, 1.0)
		return [ok, dev, Props.get_f("avionics/gps/brg_mag"), 1 if ok else 0, "GPS", Display.MAGENTA,
			Props.get_f("avionics/gps/dist_nm") if ok else -1.0]
	var p := "avionics/nav%d/" % src
	var ok2 := Props.get_b(p + "valid")
	var kind := "LOC" if str(Props.get_v(p + "kind", "")) == "ILS" else "VOR"
	return [ok2, Props.get_f(p + "cdi"), Props.get_f("controls/nav%d/obs_deg" % src), int(Props.get_v(p + "to_from", 0)),
		"%s%d" % [kind, src], Display.GREEN, Props.get_f(p + "dme_nm", -1.0)]


static func _p(hdg: float, deg: float, r: float) -> Vector2:
	return DispMath.polar(C, r, deg_to_rad(deg - hdg))


static func draw(d: Display, hdg: float, track: float, gs_kt: float) -> void:
	d.dot(C, R + 4.0, Color(0.0, 0.0, 0.0, 0.62))
	for i in 72:
		var deg := i * 5.0
		var big := i % 2 == 0
		d.line(_p(hdg, deg, R), _p(hdg, deg, R - (12.0 if big else 7.0)), Display.WHITE, 2.0 if big else 1.2)
		if i % 6 == 0:
			var n := i / 2
			d.txt(_p(hdg, deg, R - 24.0), NAMES.get(n, "%d" % n), 15 if NAMES.has(n) else 13, Display.WHITE, 0)
	for k in [-1, 1]:  # 45 deg ticks outside the rose
		d.line(DispMath.polar(C, R + 5.0, k * PI / 4.0), DispMath.polar(C, R + 13.0, k * PI / 4.0), Display.WHITE, 2.0)
	var hb := Props.get_f("controls/g1000/hdg_bug_deg", hdg)
	var a := deg_to_rad(hb - hdg)
	var t := DispMath.polar(C, R + 1.0, a)
	var side := Vector2(cos(a), sin(a))
	var out := Vector2(sin(a), -cos(a))
	d.poly(PackedVector2Array([t - side * 9.0, t + side * 9.0, t + side * 9.0 + out * 7.0, t + out * 2.0, t - side * 9.0 + out * 7.0]), Display.CYAN)
	if gs_kt > 5.0:
		var tp := _p(hdg, track, R - 4.0)
		d.poly(PackedVector2Array([tp + Vector2(0, -6), tp + Vector2(5, 0), tp + Vector2(0, 6), tp + Vector2(-5, 0)]), Display.MAGENTA)
	_course(d, hdg)
	d.arrow(C + Vector2(0, -R + 2.0), PI, 12.0, 7.0, Display.WHITE)  # lubber
	_aircraft(d)
	var hbox := Rect2(C.x - 30, C.y - R - 28, 60, 22)
	d.fill(hbox, Color.BLACK)
	d.frame(hbox, Display.WHITE, 1.5)
	d.txt(hbox.get_center(), "%03d°" % posmod(roundi(hdg), 360), 17, Display.WHITE, 0)
	_boxes(d, hb)


static func _aircraft(d: Display) -> void:
	d.line(C + Vector2(0, -22), C + Vector2(0, 20), Display.WHITE, 3.0)
	d.line(C + Vector2(-18, -4), C + Vector2(18, -4), Display.WHITE, 3.0)
	d.line(C + Vector2(-8, 16), C + Vector2(8, 16), Display.WHITE, 3.0)


static func _course(d: Display, hdg: float) -> void:
	var src := int(Props.get_v("controls/g1000/cdi_src", 0))
	var s := source(src)
	var col: Color = s[5]
	var a := deg_to_rad(float(s[2]) - hdg)
	var u := Vector2(sin(a), -cos(a))
	var n := Vector2(cos(a), sin(a))
	for k in [-2, -1, 1, 2]:
		d.ring(C + n * k * DOT, 4.0, Display.WHITE)
	d.line(C + u * (R - 14.0), C + u * 52.0, col, 4.0)
	d.arrow(C + u * (R - 10.0), a, 14.0, 8.0, col)
	d.line(C - u * (R - 14.0), C - u * 52.0, col, 4.0)
	if s[0]:
		var off := n * clampf(float(s[1]), -1.0, 1.0) * DOT * 2.0
		d.line(C + u * 48.0 + off, C - u * 48.0 + off, col, 4.0)
		if int(s[3]) != 0:
			var tf := C + u * 30.0 * float(s[3]) + n * 20.0
			d.arrow(tf + u * 8.0 * float(s[3]), a if int(s[3]) > 0 else a + PI, 10.0, 7.0, Display.WHITE)
	d.txt(C + Vector2(-58, -28), s[4], 14, col, 0)
	if src == 0:
		d.txt(C + Vector2(58, -28), "ENR", 13, col, 0)
	d.hot(Rect2(C + Vector2(-80, -40), Vector2(44, 24)), "cdi")
	if float(s[6]) >= 0.0 and s[0]:
		d.txt(Vector2(C.x - R - 20, C.y - R + 6), "%.1f NM" % float(s[6]), 14, col, 1)


static func _boxes(d: Display, hb: float) -> void:
	var hr := Rect2(C.x - 190, C.y - R - 28, 96, 22)
	d.fill(hr, Color.BLACK)
	d.frame(hr, Display.GREY, 1.0)
	d.txt(Vector2(hr.position.x + 6, hr.get_center().y), "HDG", 13, Display.WHITE)
	d.txt(Vector2(hr.end.x - 6, hr.get_center().y), "%03d°" % posmod(roundi(hb), 360), 16, Display.CYAN, 1)
	d.hot(hr, "hdg")
	var src := int(Props.get_v("controls/g1000/cdi_src", 0))
	var s := source(src)
	var cr := Rect2(C.x + 94, C.y - R - 28, 96, 22)
	d.fill(cr, Color.BLACK)
	d.frame(cr, Display.GREY, 1.0)
	d.txt(Vector2(cr.position.x + 6, cr.get_center().y), "CRS", 13, Display.WHITE)
	d.txt(Vector2(cr.end.x - 6, cr.get_center().y), "%03d°" % posmod(roundi(float(s[2])), 360), 16, s[5], 1)
	d.hot(cr, "crs")
