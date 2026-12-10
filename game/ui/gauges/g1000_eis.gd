class_name G1000Eis
extends RefCounted
## Engine indication strip (EIS) of the G1000 NXi-style MFD for a PT6 turboprop (static helpers drawing on a Display,
## the left 160 px of the 800 x 600 MFD design): torque (ft-lb), ITT (°C) and propeller rpm as arc gauges, then Ng (%),
## oil pressure (psi) and temperature (°C), fuel flow (pph), fuel quantity left / right (lb) and the generator amps and
## bus volts as bars. Ranges (green, yellow, red lines) from aircraft.json limits.gauges through G1000Data.eis, with
## approximate PT6A-140 fallbacks. Values from the engine contract props (docs/C208-PLAN.md): engines/1/{torque_nm,
## itt_k, rpm, ng_pct, oil_press_pa, oil_temp_k, fuel_flow_kgs}, fuel/{left_kg, right_kg} (fuel/total_kg halved),
## systems/electrical/{battery_amps, bus_volts}. A value turns amber in a yellow band and red past a red line; a prop
## that was never published shows "--".

const W := 160.0
const TOP := 40.0
const BG := Color(0.03, 0.035, 0.05)
const GREEN := Color(0.1, 0.8, 0.2)
const YELLOW := Color(1.0, 0.85, 0.1)
const A0 := -2.1  # arc gauges sweep -120 .. +120 deg (0 = up)
const A1 := 2.1
const COLS := [Color(0.95, 0.95, 0.95), Color(1.0, 0.85, 0.1), Color(1.0, 0.15, 0.1)]


static func draw(d: Display) -> void:
	d.fill(Rect2(0, TOP, W, 600 - TOP), BG)
	d.line(Vector2(W, TOP), Vector2(W, 600), G1000Bars.EDGE, 1.5)
	d.txt(Vector2(W * 0.5, TOP + 11), "ENGINE", 13, Display.WHITE, 0)
	_arc(d, 0, Vector2(80, 112))
	_arc(d, 1, Vector2(80, 190))
	_arc(d, 2, Vector2(80, 268))
	_bar(d, 3, 300.0)
	_bar(d, 4, 338.0)
	_bar(d, 5, 376.0)
	_bar(d, 6, 414.0)
	_fuel(d, 452.0)
	_bar(d, 8, 508.0)
	_bar(d, 9, 546.0)


## [shown value, has value] of EIS row i.
static func _value(i: int) -> Vector2:
	var e: Array = G1000Data.EIS[i]
	if e[0] == "fuel":
		return Vector2.ZERO
	if not Props.has(e[2]):
		return Vector2(0.0, 0.0)
	return Vector2(G1000Data.shown(e[3], Props.get_f(e[2])), 1.0)


static func _frac(r: Dictionary, v: float) -> float:
	return clampf((v - r.min) / (r.max - r.min), 0.0, 1.0)


static func _ang(r: Dictionary, v: float) -> float:
	return lerpf(A0, A1, _frac(r, v))


static func _fmt(id: String, v: float) -> String:
	if id in ["ng", "volts"]:
		return "%.1f" % v
	return "%d" % roundi(v)


static func _arc(d: Display, i: int, c: Vector2) -> void:
	var e: Array = G1000Data.EIS[i]
	var r := G1000Data.eis(e[0])
	var rad := 36.0
	d.txt(Vector2(c.x, c.y - rad - 10), e[1], 12, Display.WHITE, 0)
	d.arc(c, rad, A0, A1, Display.GREY, 2.0)
	d.arc(c, rad - 3.0, _ang(r, r.green[0]), _ang(r, r.green[1]), GREEN, 6.0)
	for b in r.yellow:
		d.arc(c, rad - 3.0, _ang(r, b[0]), _ang(r, b[1]), YELLOW, 6.0)
	for red in r.red:
		var a := _ang(r, red)
		d.line(DispMath.polar(c, rad - 8.0, a), DispMath.polar(c, rad + 3.0, a), Display.RED, 3.0)
	var v := _value(i)
	if v.y < 0.5:
		d.txt(c + Vector2(0, 12), "--", 18, Display.WHITE, 0)
		return
	var st := G1000Data.state(r, v.x)
	var a := _ang(r, v.x)
	d.arrow(DispMath.polar(c, rad - 1.0, a), a, 16.0, 5.0, COLS[st])
	d.line(c, DispMath.polar(c, rad - 14.0, a), COLS[st], 1.5)
	var box := Rect2(c.x - 34, c.y + 3, 68, 20)
	d.fill(box, Display.RED if st == 2 else Color.BLACK)
	d.txt(Vector2(box.end.x - 4, box.get_center().y), _fmt(e[0], v.x), 17, Display.WHITE if st == 2 else COLS[st], 1)


## Horizontal bar of EIS row i, its label line at y.
static func _bar(d: Display, i: int, y: float) -> void:
	var e: Array = G1000Data.EIS[i]
	var r := G1000Data.eis(e[0])
	var v := _value(i)
	var st := G1000Data.state(r, v.x) if v.y > 0.5 else 0
	d.txt(Vector2(6, y + 8), e[1], 11, Display.WHITE)
	d.txt(Vector2(W - 6, y + 8), _fmt(e[0], v.x) if v.y > 0.5 else "--", 15, COLS[st], 1)
	var bar := Rect2(10, y + 20, W - 20, 6)
	_scale(d, r, bar)
	if v.y > 0.5:
		_pointer(d, bar, _frac(r, v.x), COLS[st], true)


static func _scale(d: Display, r: Dictionary, bar: Rect2) -> void:
	d.fill(bar, Color(0.18, 0.19, 0.22))
	d.fill(_seg(r, bar, r.green[0], r.green[1]), GREEN)
	for b in r.yellow:
		d.fill(_seg(r, bar, b[0], b[1]), YELLOW)
	for red in r.red:
		var x := bar.position.x + _frac(r, red) * bar.size.x
		d.line(Vector2(x, bar.position.y - 3), Vector2(x, bar.end.y + 3), Display.RED, 2.5)


static func _seg(r: Dictionary, bar: Rect2, lo: float, hi: float) -> Rect2:
	var x0 := bar.position.x + _frac(r, lo) * bar.size.x
	var x1 := bar.position.x + _frac(r, hi) * bar.size.x
	return Rect2(x0, bar.position.y, maxf(x1 - x0, 0.0), bar.size.y)


## A pointer triangle at fraction f of the bar, above (or below) it.
static func _pointer(d: Display, bar: Rect2, f: float, col: Color, above: bool) -> void:
	var x := bar.position.x + f * bar.size.x
	var y := bar.position.y - 1.0 if above else bar.end.y + 1.0
	var s := -1.0 if above else 1.0
	d.poly(PackedVector2Array([Vector2(x, y), Vector2(x - 5, y + s * 9.0), Vector2(x + 5, y + s * 9.0)]), col)


static func _fuel(d: Display, y: float) -> void:
	var r := G1000Data.eis("fuel")
	var total := Props.get_f("fuel/total_kg")
	var l := G1000Data.shown("lb", Props.get_f("fuel/left_kg", total * 0.5))
	var rr := G1000Data.shown("lb", Props.get_f("fuel/right_kg", total * 0.5))
	var have := Props.has("fuel/left_kg") or Props.has("fuel/total_kg")
	d.txt(Vector2(W * 0.5, y + 8), G1000Data.EIS[7][1], 11, Display.WHITE, 0)
	var bar := Rect2(10, y + 28, W - 20, 6)
	_scale(d, r, bar)
	if not have:
		d.txt(Vector2(W * 0.5, y + 46), "--", 14, Display.WHITE, 0)
		return
	var sl := G1000Data.state(r, l)
	var sr := G1000Data.state(r, rr)
	_pointer(d, bar, _frac(r, l), COLS[sl], true)
	_pointer(d, bar, _frac(r, rr), COLS[sr], false)
	d.txt(Vector2(8, y + 22), "L %d" % roundi(l), 13, COLS[sl])
	d.txt(Vector2(W - 8, y + 46), "%d R" % roundi(rr), 13, COLS[sr], 1)
