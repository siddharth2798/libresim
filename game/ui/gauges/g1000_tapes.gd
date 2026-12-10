class_name G1000Tapes
extends RefCounted
## The vertical scales of the G1000 NXi-style PFD (static helpers drawing on a Display, 800 x 600 design): airspeed
## tape with the coloured bands and V-speed bugs (G1000Data.speeds, from aircraft.json limits) and the magenta 6 s
## trend, altitude tape with the selected-altitude bug and the barometric setting, vertical speed scale, glide-slope
## indicator. Values come in as arguments (the PFD reads the Props once), except the selections they draw:
## controls/g1000/alt_sel_ft and instruments/altimeter/kollsman_inhg (controls/g1000/baro_hpa true shows hPa).

const CY := 205.0  # the tapes' centre line, level with the aircraft symbol
const SPD_R := Rect2(118, 80, 78, 250)
const ALT_R := Rect2(572, 80, 82, 250)
const VS_R := Rect2(658, 95, 40, 220)
const SEL_R := Rect2(572, 56, 82, 22)
const BARO_R := Rect2(572, 332, 82, 22)
const TAS_R := Rect2(118, 332, 78, 22)
const PX_KT := 4.0
const PX_FT := 0.25
const VS_FULL := 2000.0
const TAPE := Color(0.22, 0.23, 0.27, 0.72)
const WHITE_BAND := Color(0.95, 0.95, 0.95)
const GREEN_BAND := Color(0.1, 0.8, 0.2)
const YELLOW_BAND := Color(1.0, 0.85, 0.1)
const RED_BAND := Color(0.9, 0.1, 0.1)


static func _y_kt(v: float, ias: float) -> float:
	return DispMath.tape_y(v, ias, PX_KT, CY)


## A band of the speed tape from speed a to b (any order), `w` px wide at the right edge, clipped to the tape.
static func _band(d: Display, a: float, b: float, ias: float, w: float, col: Color, striped := false) -> void:
	var top := clampf(minf(_y_kt(a, ias), _y_kt(b, ias)), SPD_R.position.y, SPD_R.end.y)
	var bot := clampf(maxf(_y_kt(a, ias), _y_kt(b, ias)), SPD_R.position.y, SPD_R.end.y)
	if bot - top < 0.5:
		return
	if not striped:
		d.fill(Rect2(SPD_R.end.x - w, top, w, bot - top), col)
		return
	var y := top
	var k := 0
	while y < bot:
		var h := minf(6.0, bot - y)
		d.fill(Rect2(SPD_R.end.x - w, y, w, h), col if k % 2 == 0 else Color.WHITE)
		y += h
		k += 1


static func speed(d: Display, ias: float, trend_kt: float, ok: bool) -> void:
	d.fill(SPD_R, TAPE)
	var shown := maxf(ias, 20.0)  # the tape stops moving below 20 kt, as the real one
	for v in DispMath.tape_marks(shown, PX_KT, SPD_R.size.y * 0.5, 5.0):
		var y := _y_kt(v, shown)
		if v < 20.0 or y < SPD_R.position.y + 2 or y > SPD_R.end.y - 2:
			continue
		var big := int(v) % 10 == 0
		d.line(Vector2(SPD_R.end.x - (16 if big else 9), y), Vector2(SPD_R.end.x, y), Display.WHITE, 2.0)
		if big:
			d.txt(Vector2(SPD_R.end.x - 20, y), "%d" % v, 17, Display.WHITE, 1)
	var s := G1000Data.speeds()
	if s.vs0 > 0.0 and s.vfe > 0.0:
		_band(d, s.vs0, s.vfe, shown, 5, WHITE_BAND)
	var top_green: float = s.vno if s.vno > 0.0 else s.vmo
	if s.vs1 > 0.0 and top_green > 0.0:
		_band(d, s.vs1, top_green, shown, 5, GREEN_BAND)
	if s.vno > 0.0 and s.vne > s.vno:
		_band(d, s.vno, s.vne, shown, 5, YELLOW_BAND)
	var vmax: float = s.vmo if s.vmo > 0.0 else s.vne
	if vmax > 0.0:
		_band(d, vmax, vmax + 200.0, shown, 9, RED_BAND, true)
	if s.vs0 > 0.0:
		_band(d, 20.0, s.vs0, shown, 9, RED_BAND)
	for b in s.bugs:  # V-speed bugs, cyan tags right of the tape
		var by := _y_kt(b[0], shown)
		if by > SPD_R.position.y + 6 and by < SPD_R.end.y - 6:
			d.fill(Rect2(SPD_R.end.x + 1, by - 8, 14, 16), Color.BLACK)
			d.txt(Vector2(SPD_R.end.x + 8, by), b[1], 13, Display.CYAN, 0)
	if absf(trend_kt) > 1.0 and ias > 20.0:
		var ty := clampf(_y_kt(shown + trend_kt, shown), SPD_R.position.y, SPD_R.end.y)
		d.line(Vector2(SPD_R.end.x - 2, CY), Vector2(SPD_R.end.x - 2, ty), Display.MAGENTA, 4.0)
	var box := Rect2(SPD_R.position.x + 8, CY - 18, SPD_R.size.x - 8, 36)
	d.fill(box, Color.BLACK)
	d.frame(box, Display.WHITE, 1.5)
	d.poly(PackedVector2Array([Vector2(box.end.x, CY - 8), Vector2(box.end.x + 10, CY), Vector2(box.end.x, CY + 8)]), Color.BLACK)
	if not ok:
		d.txt(box.get_center(), "IAS", 18, Display.RED, 0)
	elif ias < 20.0:
		d.txt(Vector2(box.end.x - 6, CY), "---", 22, Display.WHITE, 1)
	else:
		var over := vmax > 0.0 and ias > vmax
		d.txt(Vector2(box.end.x - 6, CY), "%d" % roundi(ias), 24, Display.RED if over else Display.WHITE, 1)


static func altitude(d: Display, alt: float, vs_fpm: float, ok: bool) -> void:
	d.fill(ALT_R, TAPE)
	for v in DispMath.tape_marks(alt, PX_FT, ALT_R.size.y * 0.5, 20.0):
		var y := DispMath.tape_y(v, alt, PX_FT, CY)
		if y < ALT_R.position.y + 2 or y > ALT_R.end.y - 2:
			continue
		var big := roundi(v) % 100 == 0
		if big or roundi(v) % 20 == 0:
			d.line(Vector2(ALT_R.position.x, y), Vector2(ALT_R.position.x + (12 if big else 6), y), Display.WHITE, 2.0 if big else 1.0)
		if big:
			d.txt(Vector2(ALT_R.end.x - 4, y), "%d" % roundi(v), 15, Display.WHITE, 1)
	var trend := vs_fpm / 10.0  # 6 s
	if absf(trend) > 10.0:
		var ty := clampf(DispMath.tape_y(alt + trend, alt, PX_FT, CY), ALT_R.position.y, ALT_R.end.y)
		d.line(Vector2(ALT_R.position.x + 2, CY), Vector2(ALT_R.position.x + 2, ty), Display.MAGENTA, 4.0)
	var sel := Props.get_f("controls/g1000/alt_sel_ft", -1.0)
	d.fill(SEL_R, Color.BLACK)
	d.frame(SEL_R, Display.GREY, 1.0)
	if sel >= 0.0:
		var by := clampf(DispMath.tape_y(sel, alt, PX_FT, CY), ALT_R.position.y + 6, ALT_R.end.y - 6)
		d.fill(Rect2(ALT_R.position.x - 2, by - 7, 8, 14), Display.CYAN)
		d.txt(Vector2(SEL_R.end.x - 6, SEL_R.get_center().y), "%d" % roundi(sel), 17, Display.CYAN, 1)
	d.hot(SEL_R, "alt_sel")
	var box := Rect2(ALT_R.position.x - 4, CY - 18, ALT_R.size.x, 36)
	d.fill(box, Color.BLACK)
	d.frame(box, Display.WHITE, 1.5)
	d.poly(PackedVector2Array([Vector2(box.position.x, CY - 8), Vector2(box.position.x - 10, CY), Vector2(box.position.x, CY + 8)]), Color.BLACK)
	if ok:
		var v := DispMath.round_alt(alt)
		d.txt(Vector2(box.end.x - 30, CY), "%d" % (v / 100) if absi(v) >= 100 else ("-" if v < 0 else ""), 22, Display.WHITE, 1)
		d.txt(Vector2(box.end.x - 29, CY + 1), "%02d" % absi(v % 100), 16, Display.WHITE)
	else:
		d.txt(box.get_center(), "ALT", 18, Display.RED, 0)
	d.fill(BARO_R, Color.BLACK)
	d.frame(BARO_R, Display.GREY, 1.0)
	var inhg := Props.get_f("instruments/altimeter/kollsman_inhg", 29.92)
	var baro := ("%d HPA" % roundi(inhg * Units.INHG / 100.0)) if Props.get_b("controls/g1000/baro_hpa") else ("%.2fIN" % inhg)
	d.txt(BARO_R.get_center(), baro, 16, Display.CYAN, 0)
	d.hot(BARO_R, "baro")


static func vertical_speed(d: Display, vs_fpm: float, ok: bool) -> void:
	d.fill(VS_R, Color(0.12, 0.13, 0.15, 0.7))
	var half := VS_R.size.y * 0.5
	var cy := VS_R.get_center().y
	for k in [-2000, -1500, -1000, -500, 0, 500, 1000, 1500, 2000]:
		var y: float = cy - k / VS_FULL * half
		d.line(Vector2(VS_R.position.x, y), Vector2(VS_R.position.x + (10 if k % 1000 == 0 else 5), y), Display.WHITE, 1.5)
		if k != 0 and k % 1000 == 0:
			d.txt(Vector2(VS_R.position.x + 14, y), "%d" % (absi(k) / 1000), 13, Display.WHITE)
	if not ok:
		d.txt(VS_R.get_center(), "VS", 14, Display.RED, 0)
		return
	var py := cy - clampf(vs_fpm / VS_FULL, -1.0, 1.0) * half
	var ptr := PackedVector2Array([Vector2(VS_R.position.x + 2, py), Vector2(VS_R.position.x + 10, py - 9),
		Vector2(VS_R.end.x + 18, py - 9), Vector2(VS_R.end.x + 18, py + 9), Vector2(VS_R.position.x + 10, py + 9)])
	d.poly(ptr, Color.BLACK)
	if absf(vs_fpm) >= 100.0:
		d.txt(Vector2(VS_R.end.x + 16, py), "%d" % (roundi(vs_fpm / 50.0) * 50), 12, Display.WHITE, 1)
	else:
		d.line(Vector2(VS_R.position.x + 10, py), Vector2(VS_R.end.x + 14, py), Display.WHITE, 2.0)


## Glide-slope indicator left of the altitude tape: green diamond at `gs` (+ = fly up: diamond above centre), two dots
## each way. Drawn only while a glide slope is received on the CDI's NAV source.
static func glide_slope(d: Display, gs: float) -> void:
	var x := ALT_R.position.x - 22.0
	d.fill(Rect2(x - 8, CY - 70, 16, 140), Color(0.0, 0.0, 0.0, 0.55))
	for k in [-2, -1, 1, 2]:
		d.ring(Vector2(x, CY + k * 30.0), 4.0, Display.WHITE)
	d.line(Vector2(x - 8, CY), Vector2(x + 8, CY), Display.WHITE, 2.0)
	var gy := CY - clampf(gs, -1.0, 1.0) * 60.0
	d.poly(PackedVector2Array([Vector2(x, gy - 8), Vector2(x + 6, gy), Vector2(x, gy + 8), Vector2(x - 6, gy)]), Display.GREEN)
	d.txt(Vector2(x, CY - 80), "G", 13, Display.GREEN, 0)
