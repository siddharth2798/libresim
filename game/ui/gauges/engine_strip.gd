extends Control
## The 172S engine gauges: four two-in-one dials, two by two (Information Manual Fig 7-2, steam panel): fuel quantity and
## EGT / fuel flow above, oil temperature / pressure and suction / ammeter below. Each half has its own scale and needle;
## the small figures under them are the simulator's, for reading the dial at a distance.
## Ranges and colours come from the aircraft's aircraft.json "limits.gauges"
## ({min, max, green: [lo, hi], red (optional): one value or a list of red lines, e.g. oil pressure [20, 115]}
## per gauge key); a gauge it does not list is not shown.

const DIALS := [
	# [title, left half, right half], a half = [label, prop, gauge key (limits.gauges), fmt]
	["FUEL GAL", ["L", "instruments/fuel_left_gal", "fuel_gal", "%.0f"], ["R", "instruments/fuel_right_gal", "fuel_gal", "%.0f"]],
	["EGT  FF", ["°F", "instruments/egt_f", "egt_f", "%.0f"], ["GPH", "instruments/fuel_flow_gph", "fuel_flow_gph", "%.1f"]],
	["OIL", ["°F", "instruments/oil_temp_f", "oil_temp_f", "%.0f"], ["PSI", "instruments/oil_press_psi", "oil_press_psi", "%.0f"]],
	["VAC  AMP", ["inHg", "instruments/suction_inhg", "suction_inhg", "%.1f"], ["A", "instruments/ammeter_a", "ammeter_a", "%+.0f"]],
]
const LOW := 145.0  # scale ends, degrees from the top of the dial down each side
const HIGH := 40.0
const GREEN := Color(0.1, 0.75, 0.2)
const RED := Color(0.9, 0.1, 0.1)

var font: Font
var _limits := {}


func _ready() -> void:
	font = ThemeDB.fallback_font
	custom_minimum_size = Vector2(190, 190)


## The red lines of one limits.gauges entry: "red" as a single value or a list; none without it.
static func red_marks(l: Dictionary) -> Array:
	var r: Variant = l.get("red", null)
	if r is Array:
		return (r as Array).map(func(v): return float(v))
	return [float(r)] if r != null else []


## Needle angle (rad, 0 = up, clockwise) of `v` on the left (side -1) or right (+1) scale of a dial: both rise upwards.
static func angle(v: float, l: Dictionary, side: float) -> float:
	var k := clampf((v - float(l.min)) / (float(l.max) - float(l.min)), 0.0, 1.0)
	return deg_to_rad(side * lerpf(LOW, HIGH, k))


func _draw() -> void:
	if _limits.is_empty():
		_limits = AircraftDef.current().section("limits").get("gauges", {})
	var d := minf(size.x, size.y) * 0.5
	for i in DIALS.size():
		var c := size * 0.5 + Vector2(-0.5 if i % 2 == 0 else 0.5, -0.5 if i < 2 else 0.5) * d
		_dial(c, d * 0.5, DIALS[i])


func _dial(c: Vector2, r: float, spec: Array) -> void:
	draw_circle(c, r * 0.98, Gauge.BEZEL)
	draw_circle(c, r * 0.9, Gauge.FACE)
	draw_arc(c, r * 0.9, 0, TAU, 40, Color(0.25, 0.25, 0.27), 1.5, true)
	_text(c + Vector2(0, -r * 0.62), spec[0], r * 0.19)
	for h in 2:
		var half: Array = spec[1 + h]
		if not _limits.has(half[2]):
			continue
		var side := -1.0 if h == 0 else 1.0
		var l: Dictionary = _limits[half[2]]
		var a0 := angle(float(l.green[0]), l, side)
		var a1 := angle(float(l.green[1]), l, side)
		draw_arc(c, r * 0.8, minf(a0, a1) - PI / 2, maxf(a0, a1) - PI / 2, 16, GREEN, r * 0.08, true)
		for k in 5:
			var t := Gauge.dir(deg_to_rad(side * lerpf(LOW, HIGH, k / 4.0)))
			draw_line(c + t * r * 0.86, c + t * r * 0.7, Gauge.INK, 1.2, true)
		for red in red_marks(l):
			var t := Gauge.dir(angle(red, l, side))
			draw_line(c + t * r * 0.88, c + t * r * 0.62, RED, 2.0, true)
		var v := Props.get_f(half[1])
		var at := c + Vector2(side * r * 0.1, 0)
		draw_line(at, c + Gauge.dir(angle(v, l, side)) * r * 0.74, Gauge.NEEDLE, 2.0, true)
		draw_circle(at, r * 0.07, Color(0.2, 0.2, 0.2))
		_text(c + Vector2(side * r * 0.29, r * 0.4), half[0], r * 0.18)
		_text(c + Vector2(side * r * 0.29, r * 0.64), half[3] % v, r * 0.21)


func _text(at: Vector2, s: String, px: float) -> void:
	var fs := maxi(int(roundf(px)), 6)
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(font, at + Vector2(-w * 0.5, fs * 0.35), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Gauge.INK)
