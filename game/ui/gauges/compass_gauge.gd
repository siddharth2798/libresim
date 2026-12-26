extends Control
## The wet magnetic compass on the glareshield. The pilot sees the near side of a card that stays with magnetic north, so
## the headings run backwards: a higher heading stands to the LEFT of the lubber line.

const SPAN_DEG := 80.0  # degrees of card seen through the window
const NAMES := {0: "N", 90: "E", 180: "S", 270: "W"}

var font: Font


func _ready() -> void:
	font = ThemeDB.fallback_font


## Place of heading mark `deg` across the window, -1 (left edge) to 1, when the compass reads `hdg`.
static func place(deg: float, hdg: float) -> float:
	return -wrapf(deg - hdg, -180.0, 180.0) / (SPAN_DEG * 0.5)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Gauge.BEZEL)
	var box := Rect2(size * Vector2(0.06, 0.14), size * Vector2(0.88, 0.72))
	draw_rect(box, Color(0.015, 0.015, 0.018))
	var hdg := Props.get_f("instruments/compass_deg")
	var fs := int(box.size.y * 0.4)
	for i in 72:
		var deg := i * 5
		var x := place(deg, hdg)
		if absf(x) > 0.95:
			continue
		var at := box.get_center().x + x * box.size.x * 0.5
		var big := deg % 30 == 0
		draw_line(Vector2(at, box.end.y - 2), Vector2(at, box.end.y - box.size.y * (0.34 if deg % 10 == 0 else 0.2)), Gauge.INK, 1.5)
		if big and absf(x) < 0.86:
			var s: String = NAMES.get(deg, str(deg / 10))
			var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			draw_string(font, Vector2(at - w * 0.5, box.position.y + fs), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Gauge.INK)
	draw_line(Vector2(box.get_center().x, box.position.y), Vector2(box.get_center().x, box.end.y), Color(1, 0.5, 0.1), 2.0)
