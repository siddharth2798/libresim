class_name PilotChip
extends Button
## The small chip of the home screen's top bar: a dot in the pilot's colour and their name. Pressing it goes back to "Who's flying?"
## (ui/menu/pilots_page.gd). Quiet like the Handbook / Credits / Quit links beside it; follows Pilots (rename, recolour, switch).

const DOT := 10.0
const NONE_TEXT := "Pilots"

var _dot := Color.WHITE


func _init() -> void:
	custom_minimum_size = Vector2(0, 40)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var margin := 14.0 + DOT + 8.0
	for s in ["normal", "pressed", "disabled", "hover"]:
		var b := StyleBoxFlat.new()
		b.bg_color = Color(1, 1, 1, 0.12) if s == "hover" else Color(0, 0, 0, 0)
		b.set_corner_radius_all(ScenicTheme.RADIUS_ROW)
		b.content_margin_left = margin
		b.content_margin_right = 14.0
		add_theme_stylebox_override(s, b)
	add_theme_stylebox_override("focus", ScenicTheme.focus_ring())
	add_theme_font_override("font", ScenicTheme.font("medium"))
	add_theme_color_override("font_color", ScenicTheme.DIM)
	for k in ["font_hover_color", "font_focus_color", "font_pressed_color"]:
		add_theme_color_override(k, ScenicTheme.TEXT)
	tooltip_text = "Switch pilot"


func _ready() -> void:
	Pilots.changed.connect(refresh)
	Pilots.switched.connect(refresh)
	refresh()


## Read the current pilot again.
func refresh() -> void:
	var p := Pilots.current()
	text = str(p.get("name", NONE_TEXT))
	_dot = PilotStore.color_of(str(p.get("color", "")))
	queue_redraw()


func _draw() -> void:
	draw_circle(Vector2(14.0 + DOT * 0.5, size.y * 0.5), DOT * 0.5, _dot)
