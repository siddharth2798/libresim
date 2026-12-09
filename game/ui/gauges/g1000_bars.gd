class_name G1000Bars
extends RefCounted
## The bars of the G1000 NXi-style displays (static helpers drawing on a Display, 800 px wide design): the top
## NAV / COM frequency bar with the GPS waypoint in the middle, the AFCS status line under it, and the PFD's bottom
## status bar (OAT, transponder, local time). Read Props only: controls/{nav,com}{1,2}/{freq_mhz, standby_mhz},
## avionics/nav{1,2}/{valid, ident, dme_nm}, avionics/gps/{valid, ident, dist_nm, brg_mag}, controls/g1000/cdi_src,
## ap/{ap1, fd}, ap/fma/{lateral, vertical} (shown when an autopilot publishes them), atmosphere/temperature_k,
## controls/xpdr/{code, mode}, weather/time_h.

const TOP_H := 40.0
const BAR := Color(0.12, 0.13, 0.16)
const EDGE := Color(0.32, 0.34, 0.38)
const XPDR_MODES := ["OFF", "STBY", "ON", "ALT"]


## Top bar: NAV1 / NAV2 left, the active GPS leg centre, COM1 / COM2 right. `centre_text` false leaves the middle empty
## (the MFD puts its page title there).
static func top(d: Display, centre_text := true) -> void:
	d.fill(Rect2(0, 0, 800, TOP_H), BAR)
	d.line(Vector2(0, TOP_H), Vector2(800, TOP_H), EDGE, 1.5)
	var src := int(Props.get_v("controls/g1000/cdi_src", 0))
	for n: int in [1, 2]:
		var y := 11.0 + (n - 1) * 18.0
		d.txt(Vector2(6, y), "NAV%d" % n, 13, Display.WHITE)
		d.txt(Vector2(52, y), "%.2f" % Props.get_f("controls/nav%d/standby_mhz" % n, 108.0), 15, Display.CYAN)
		d.txt(Vector2(112, y), "↔" if d.font.has_char(0x2194) else "<>", 13, Display.WHITE)
		d.txt(Vector2(130, y), "%.2f" % Props.get_f("controls/nav%d/freq_mhz" % n, 108.0), 15, Display.GREEN if src == n else Display.WHITE)
		if Props.get_b("avionics/nav%d/valid" % n):
			d.txt(Vector2(186, y), str(Props.get_v("avionics/nav%d/ident" % n, "")), 13, Display.GREEN if src == n else Display.WHITE)
	for n: int in [1, 2]:
		var y := 11.0 + (n - 1) * 18.0
		d.txt(Vector2(794, y), "COM%d" % n, 13, Display.WHITE, 1)
		d.txt(Vector2(748, y), "%.3f" % Props.get_f("controls/com%d/standby_mhz" % n, 121.9), 15, Display.WHITE, 1)
		d.txt(Vector2(672, y), "%.3f" % Props.get_f("controls/com%d/freq_mhz" % n, 118.1), 15, Display.GREEN if n == 1 else Display.WHITE, 1)
	if centre_text:
		_gps_leg(d)


static func _gps_leg(d: Display) -> void:
	if not Props.get_b("avionics/gps/valid"):
		d.txt(Vector2(400, 20), "GPS  NO WAYPOINT", 14, Display.GREY, 0)
		return
	d.txt(Vector2(300, 20), str(Props.get_v("avionics/gps/ident", "")), 16, Display.MAGENTA, 0)
	d.txt(Vector2(345, 20), "DIS", 12, Display.WHITE)
	d.txt(Vector2(372, 20), "%.1fNM" % Props.get_f("avionics/gps/dist_nm"), 15, Display.MAGENTA)
	d.txt(Vector2(450, 20), "BRG", 12, Display.WHITE)
	d.txt(Vector2(480, 20), "%03d°" % posmod(roundi(Props.get_f("avionics/gps/brg_mag")), 360), 15, Display.MAGENTA)


## AFCS status line (y 40..62): the autopilot's lateral mode, AP / FD state, vertical mode. Blank boxes without an
## autopilot publishing ap/fma/* (no GFC 700 model yet).
static func afcs(d: Display) -> void:
	var r := Rect2(250, TOP_H + 1, 300, 22)
	d.fill(r, Color(0.05, 0.05, 0.06))
	d.frame(r, EDGE, 1.0)
	d.line(Vector2(350, r.position.y), Vector2(350, r.end.y), EDGE, 1.0)
	d.line(Vector2(450, r.position.y), Vector2(450, r.end.y), EDGE, 1.0)
	var cy := r.get_center().y
	d.txt(Vector2(300, cy), str(Props.get_v("ap/fma/lateral", "")).get_slice("\n", 0), 13, Display.GREEN, 0)
	var ap := "AP" if Props.get_b("ap/ap1") else ("FD" if Props.get_b("ap/fd") else "")
	d.txt(Vector2(400, cy), ap, 14, Display.GREEN, 0)
	d.txt(Vector2(500, cy), str(Props.get_v("ap/fma/vertical", "")).get_slice("\n", 0), 13, Display.GREEN, 0)


## PFD bottom bar (y 574..600): outside air temperature, transponder code and mode, local time.
static func bottom(d: Display) -> void:
	var y0 := 574.0
	d.fill(Rect2(0, y0, 800, 26), BAR)
	d.line(Vector2(0, y0), Vector2(800, y0), EDGE, 1.5)
	var cy := y0 + 13.0
	d.txt(Vector2(8, cy), "OAT", 12, Display.WHITE)
	d.txt(Vector2(40, cy), "%d°C" % roundi(Units.k_to_c(Props.get_f("atmosphere/temperature_k", 288.15))), 15, Display.WHITE)
	var mode := clampi(int(Props.get_v("controls/xpdr/mode", 3)), 0, 3)
	d.txt(Vector2(560, cy), "XPDR", 12, Display.WHITE)
	d.txt(Vector2(600, cy), "%04d" % int(Props.get_v("controls/xpdr/code", 7000)), 15, Display.GREEN if mode >= 2 else Display.WHITE)
	d.txt(Vector2(648, cy), XPDR_MODES[mode], 14, Display.GREEN if mode >= 2 else Display.WHITE)
	var h := fposmod(Props.get_f("weather/time_h", 10.0), 24.0)
	d.txt(Vector2(700, cy), "LCL", 12, Display.WHITE)
	d.txt(Vector2(792, cy), "%02d:%02d:%02d" % [int(h), int(h * 60.0) % 60, int(h * 3600.0) % 60], 15, Display.WHITE, 1)


## Wind box (option 2: arrow relative to the nose, direction and speed) at `p` (top-left, 120 x 46).
static func wind_box(d: Display, p: Vector2, hdg_mag: float) -> void:
	var r := Rect2(p, Vector2(120, 46))
	d.fill(r, Color(0.0, 0.0, 0.0, 0.75))
	d.frame(r, EDGE, 1.0)
	var w := G1000Data.wind(Props.get_v("environment/wind_ned", Vector3.ZERO))
	if w.y < 1.0:
		d.txt(r.get_center(), "NO WIND", 13, Display.WHITE, 0)
		return
	var c := p + Vector2(24, 23)
	var a := deg_to_rad(w.x - hdg_mag + 180.0)  # the arrow points where the wind goes, relative to the nose
	var dv := Vector2(sin(a), -cos(a))
	d.line(c - dv * 14.0, c + dv * 10.0, Display.WHITE, 2.5)
	d.arrow(c + dv * 16.0, a, 8.0, 5.0, Display.WHITE)
	d.txt(Vector2(p.x + 112, p.y + 14), "%03d°" % posmod(roundi(w.x), 360), 14, Display.WHITE, 1)
	d.txt(Vector2(p.x + 112, p.y + 33), "%dKT" % roundi(w.y), 14, Display.WHITE, 1)
