extends Control
## The digital clock above the engine gauges: local time below, and above it the outside temperature or the bus volts.
## A click on it steps the upper line °C, °F, volts. It has its own feed from the battery, so it runs with the master off.

const INK := Color(0.78, 0.86, 0.74)

static var upper := 0  # 0 = °C, 1 = °F, 2 = volts

var font: Font


func _ready() -> void:
	font = ThemeDB.fallback_font


static func time_text(h: float) -> String:
	var m := int(fposmod(h, 24.0) * 60.0 + 1.0e-6)
	return "%02d:%02d" % [m / 60, m % 60]


## Outside air temperature, °C: the standard atmosphere at the aircraft's height plus the day's difference from it.
static func oat_c() -> float:
	return 15.0 - 0.0065 * Props.get_f("fdm/alt_m") + Props.get_f("environment/delta_t")


static func upper_text(which: int) -> String:
	match which:
		1:
			return "%.0f °F" % (oat_c() * 1.8 + 32.0)
		2:
			return "%.1f V" % Props.get_f("systems/electrical/bus_volts")
	return "%.0f °C" % oat_c()


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		upper = (upper + 1) % 3


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Gauge.BEZEL)
	var glass := Rect2(size * Vector2(0.07, 0.1), size * Vector2(0.86, 0.8))
	draw_rect(glass, Color(0.03, 0.035, 0.03))
	_line(upper_text(upper), glass.position.y + glass.size.y * 0.36, int(glass.size.y * 0.34))
	_line(time_text(Props.get_f("weather/time_h", 10.0)) + " LT", glass.position.y + glass.size.y * 0.88, int(glass.size.y * 0.44))


func _line(s: String, base: float, fs: int) -> void:
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(font, Vector2((size.x - w) * 0.5, base), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, INK)
