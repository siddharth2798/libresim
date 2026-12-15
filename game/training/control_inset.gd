class_name ControlInset
extends PanelContainer
## "In the cockpit": a small drawing of the yoke, pedals, throttle, flap lever and trim wheel in the controls lesson, moving with
## the aircraft's controls (HeldAircraft.value), the one being taught in the accent colour. Redrawn only when a value changed.

const SIZE := Vector2(206, 108)
const PARTS := {"pitch": "yoke", "roll": "yoke", "yaw": "pedals", "brake": "pedals", "power": "power", "flaps": "flaps", "trim": "trim"}

var axis := "pitch"
var _v := {}
var _pic: Control


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel", ScenicTheme.glass(false, ScenicTheme.RADIUS_CARD, 10.0))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	v.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(v)
	var l := Label.new()
	l.text = "In the cockpit"
	l.add_theme_font_size_override("font_size", ScenicTheme.SIZE_HINT)
	l.add_theme_color_override("font_color", ScenicTheme.DIM)
	v.add_child(l)
	_pic = Control.new()
	_pic.custom_minimum_size = SIZE
	_pic.mouse_filter = MOUSE_FILTER_IGNORE
	_pic.draw.connect(_draw_controls)
	v.add_child(_pic)


func show_values(values: Dictionary, taught: String) -> void:
	var changed := taught != axis or _v.is_empty()
	for k in values:
		changed = changed or absf(float(values[k]) - float(_v.get(k, 0.0))) > 0.004
	if changed:
		axis = taught
		_v = values.duplicate()
		_pic.queue_redraw()


func _col(part: String) -> Color:
	return ScenicTheme.ACCENT if PARTS.get(axis, "") == part else ScenicTheme.FAINT


func _draw_controls() -> void:
	if _v.is_empty():
		return
	var pitch := float(_v.pitch)
	var c := _col("yoke")
	_pic.draw_set_transform(Vector2(52, 36 + 6.0 * pitch), deg_to_rad(55.0 * float(_v.roll)), Vector2.ONE * (0.9 + 0.18 * pitch))
	_pic.draw_polyline(PackedVector2Array([Vector2(-32, -14), Vector2(-32, 6), Vector2(-24, 13), Vector2(24, 13), Vector2(32, 6), Vector2(32, -14)]), c, 7.0, true)
	_pic.draw_circle(Vector2(0, 11), 8.0, c)
	_pic.draw_set_transform(Vector2.ZERO)
	var brake := 5.0 * float(_v.brake)
	for side: float in [-1.0, 1.0]:  # the pressed pedal goes down
		var y := 76.0 + 6.0 * float(_v.yaw) * side + brake
		_pic.draw_rect(Rect2(52.0 + side * 22.0 - 12.0, y, 24.0, 24.0), _col("pedals"), false, 2.0)
	_lever(118.0, 1.0 - float(_v.power), "power", "Power", true)
	_lever(155.0, float(_v.flaps), "flaps", "Flaps", false)
	var t := _col("trim")
	_pic.draw_arc(Vector2(190, 30), 11.0, 0.0, TAU, 28, t, 2.0, true)
	_pic.draw_line(Vector2(190, 30), Vector2(190, 30) + Vector2.UP.rotated(deg_to_rad(-400.0 * float(_v.trim))) * 10.0, t, 2.0, true)
	_word("Trim", 190.0, t)
	_word("Pedals", 52.0, _col("pedals"))


## A lever in its slot, `down` 0..1 of the way down, with a round knob (throttle) or a flat one (flaps).
func _lever(x: float, down: float, part: String, word: String, knob: bool) -> void:
	var c := _col(part)
	_pic.draw_line(Vector2(x, 8), Vector2(x, 56), c, 2.0)
	var y := lerpf(8.0, 56.0, clampf(down, 0.0, 1.0))
	if knob:
		_pic.draw_circle(Vector2(x, y), 7.0, c)
	else:
		_pic.draw_rect(Rect2(x - 10.0, y - 4.0, 20.0, 8.0), c)
	_word(word, x, c)


func _word(text: String, x: float, c: Color, y := 76.0) -> void:
	var f := ScenicTheme.font("medium")
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	if text != "Pedals":  # the pedals' word would sit on them
		_pic.draw_string(f, Vector2(x - w * 0.5, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, ScenicTheme.TEXT if c == ScenicTheme.ACCENT else ScenicTheme.DIM)
	else:
		_pic.draw_string(f, Vector2(94.0, 100.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, ScenicTheme.TEXT if c == ScenicTheme.ACCENT else ScenicTheme.DIM)
