class_name ControlDevicePicture
extends PanelContainer
## "On your joystick" in the controls lesson (training/control_lesson_ui.gd, top right): a small 2D drawing of the device the lesson
## shows (control_device.gd), the part the current control uses lit in the accent colour. Keyboard: the control's keys as big key
## caps, filled while held. Joystick: stick with hat, trigger and buttons, a throttle and pedals. Captain Pack: the sidestick (its
## twist is the rudder) and the throttle quadrant (thrust levers, flaps lever). The stick, levers and pedals follow the aircraft's
## controls (HeldAircraft.value). Drawn with CanvasItem calls, no image assets; redrawn only when something shown changed.

const SIZE := Vector2(232, 112)
const OFF := Color("6b7885")
const BASE := Color("3a4652")

var kind := ControlDevice.KEYBOARD
var part := ""  # the lit part
var keys: Array = []  # [[key text, dir]] on the keyboard
var down: Array = []  # directions held now
var _v := {}
var _head: Label
var _caption: Label
var _pic: Control


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel", ScenicTheme.glass(false, ScenicTheme.RADIUS_CARD, 12.0))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	v.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(v)
	_head = Label.new()
	ScenicTheme.use_font(_head, "semibold", ScenicTheme.SIZE_LABEL)
	_head.add_theme_color_override("font_color", ScenicTheme.DIM)
	v.add_child(_head)
	_pic = Control.new()
	_pic.custom_minimum_size = SIZE
	_pic.mouse_filter = MOUSE_FILTER_IGNORE
	_pic.draw.connect(_draw_device)
	v.add_child(_pic)
	_caption = Label.new()
	ScenicTheme.use_font(_caption, "medium", ScenicTheme.SIZE_HINT + 1)
	_caption.add_theme_color_override("font_color", ScenicTheme.TEXT)
	v.add_child(_caption)


func show_control(device: ControlDevice, c: Dictionary, table: Dictionary) -> void:
	kind = device.kind
	part = device.part_of(c)
	keys = []
	for p in ControlCard.by_dir(c.get("parts", [])):
		keys.append([KeyText.of(p.action, table), int(p.dir)])
	_head.text = "ON YOUR %s" % device.title().to_upper()
	_caption.text = "Press and hold the keys" if kind == ControlDevice.KEYBOARD else "Use %s" % _part_words()
	_pic.queue_redraw()


func _part_words() -> String:
	return {"stick": "the stick", "pedals": "the pedals", "throttle": "the throttle", "buttons": "the buttons",
		"twist": "a twist of the sidestick", "levers": "the thrust lever", "flaps_lever": "the flaps lever", "hat": "the hat switch",
		"trigger": "the trigger"}.get(part, "the pad")


## The controls' values (HeldAircraft.value, trim -1..1) and the directions held now; redraws on a change only.
func show_values(values: Dictionary, held: Array) -> void:
	var changed: bool = held != down or _v.is_empty()
	for k in values:
		changed = changed or absf(float(values[k]) - float(_v.get(k, 0.0))) > 0.01
	if changed:
		_v = values.duplicate()
		down = held.duplicate()
		_pic.queue_redraw()


func _c(p: String) -> Color:
	return ScenicTheme.ACCENT if p == part else OFF


func _f(k: String) -> float:
	return float(_v.get(k, 0.0))


func _draw_device() -> void:
	match kind:
		ControlDevice.KEYBOARD: _keyboard()
		ControlDevice.JOYSTICK: _joystick()
		ControlDevice.CAPTAIN: _captain()


func _keyboard() -> void:
	var f := ScenicTheme.font("semibold")
	var w := 64.0
	var x := (SIZE.x - keys.size() * w - (keys.size() - 1) * 14.0) * 0.5
	for k in keys:
		var on: bool = int(k[1]) in down
		var r := Rect2(x, 22.0, w, 64.0)
		_pic.draw_rect(Rect2(r.position + Vector2(0, 4), r.size), Color("8a96a3"))
		_pic.draw_rect(r, ScenicTheme.ACCENT if on else ScenicTheme.TEXT)
		var s := 26 if str(k[0]).length() <= 2 else 14
		var tw := f.get_string_size(str(k[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, s).x
		_pic.draw_string(f, Vector2(r.get_center().x - tw * 0.5, r.get_center().y + s * 0.36), str(k[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, s, ScenicTheme.ACCENT_INK)
		x += w + 14.0


## A stick on a base at `at`: tilted by roll, leaning by pitch; hat on top, trigger in front.
func _stick(at: Vector2, twist: bool) -> void:
	var tip := at + Vector2(14.0 * _f("roll"), -64.0 + 6.0 * _f("pitch"))
	var stick := _c("stick")
	if twist and part == "twist":
		stick = Color(ScenicTheme.ACCENT, 0.65)
		var turn := 0.5 * _f("yaw")
		_pic.draw_arc(tip + Vector2(0, 10), 30.0, PI * 0.9 + turn, PI * 1.35 + turn, 12, ScenicTheme.ACCENT, 4.0, true)
		_pic.draw_arc(tip + Vector2(0, 10), 30.0, -PI * 0.35 + turn, PI * 0.1 + turn, 12, ScenicTheme.ACCENT, 4.0, true)
	_pic.draw_line(at, tip, stick, 14.0, true)
	_pic.draw_set_transform(tip, 0.0, Vector2(0.8, 1.0))
	_pic.draw_circle(Vector2.ZERO, 22.0, stick)
	_pic.draw_set_transform(Vector2.ZERO)
	_pic.draw_circle(tip + Vector2(0, -15), 6.0, _c("hat"))
	_pic.draw_rect(Rect2(tip + Vector2(-27, 2), Vector2(8, 16)), _c("trigger"))


## A lever in a slot from `top` down `len`, `share` 0..1 of the way forward (up).
func _lever(top: Vector2, length: float, share: float, col: Color, w := 14.0) -> void:
	_pic.draw_line(top, top + Vector2(0, length), BASE, 4.0)
	var y := top.y + length * (1.0 - clampf(share, 0.0, 1.0))
	_pic.draw_rect(Rect2(top.x - w * 0.5, y - 8.0, w, 16.0), col)


func _joystick() -> void:
	_pic.draw_rect(Rect2(14, 88, 150, 22), BASE)
	_stick(Vector2(70, 92), false)
	for x in [34.0, 54.0]:
		_pic.draw_circle(Vector2(x, 99), 6.0, _c("buttons"))
	_lever(Vector2(140, 40), 52.0, (_f("power") - 0.05) / 0.95, _c("throttle"))
	var brake := 5.0 * _f("brake")
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var y := 48.0 + 6.0 * _f("yaw") * side + brake
		_pic.draw_rect(Rect2(178.0 + i * 26.0, y, 22.0, 54.0), _c("pedals"))


func _captain() -> void:
	_pic.draw_rect(Rect2(14, 88, 100, 22), BASE)
	_stick(Vector2(64, 92), true)
	_pic.draw_rect(Rect2(132, 66, 92, 44), BASE)
	_lever(Vector2(150, 16), 54.0, (_f("power") - 0.05) / 0.95, _c("levers"))
	_lever(Vector2(174, 16), 54.0, (_f("power") - 0.05) / 0.95, OFF)
	_lever(Vector2(206, 24), 46.0, 1.0 - _f("flaps"), _c("flaps_lever"), 10.0)
