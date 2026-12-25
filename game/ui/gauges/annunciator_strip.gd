extends Control
## The C172S annunciator strip above the altimeter: amber and red legends, dark when out (systems/annunciators.gd does the logic).
## A click tests every lamp (controls/annunciator_test).

const AMBER := Color(1.0, 0.68, 0.15)
const RED := Color(1.0, 0.2, 0.15)
const CELLS := [  # [text, colour, lamp ids left to right (one lamp or an L / R pair), share of the width]
	["LOW FUEL", AMBER, ["fuel_left", "fuel_right"], 0.34], ["OIL PRESS", RED, ["oil_press"], 0.27],
	["VAC", AMBER, ["vac_left", "vac_right"], 0.2], ["VOLTS", RED, ["volts"], 0.19],
]

var font: Font


func _ready() -> void:
	font = ThemeDB.fallback_font
	mouse_filter = MOUSE_FILTER_STOP


func _lit(id: String) -> bool:
	return Props.get_b("systems/annunciators/%s_lit" % id)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.03, 0.035))
	var fs := maxi(int(size.y * 0.6), 6)
	var x := 0.0
	for i in CELLS.size():
		var c: Array = CELLS[i]
		var ids: Array = c[2]
		var w := size.x * float(c[3])
		var any := false
		for id in ids:
			any = any or _lit(id)
		var text: String = c[0]
		if ids.size() == 2 and any:  # the L and R legends light on their own
			text = ("L " if _lit(ids[0]) else "") + text + (" R" if _lit(ids[1]) else "")
		var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var k := minf(w * 0.92 / tw, 1.0)
		var f := maxi(int(fs * k), 5)
		tw = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, f).x
		var col: Color = c[1] if any else Color(0.16, 0.16, 0.17)
		draw_string(font, Vector2(x + (w - tw) * 0.5, size.y * 0.5 + f * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, f, col)
		x += w


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		Props.set_v("controls/annunciator_test", true)
