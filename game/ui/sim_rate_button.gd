class_name SimRateButton
extends PanelContainer
## The fast-forward control beside the flight data (ui/hud.gd places it): a small glass pill that shows the rate, "▶▶ 1×".
## Under the pointer, and all the time while the flight runs fast, it opens to 1× 2× 3× 5× with the running one filled in amber,
## so a rate above 1 is never on without a sign on the screen, also with the flight data off. Shown in the air only; not in
## lessons, challenges or a replay. The buttons take no focus (Space and the arrows stay the pilot's). What the rate does:
## core/sim_rate.gd. The keys (time_faster, time_slower, time_normal) set the same property.

const AMBER := Color(1.0, 0.72, 0.2)
const GAP := 8.0
const FONT := 17
const SLACK := 10.0  # the data may get this much narrower before the button follows (digits change width all the time)

var buttons: Array[Button] = []
var _icon: Icon
var _open := false
var _shown := -1  # step the colours are drawn for
var _half := 0.0  # half the width of the data the button stands beside (beside())
var _for_data: Control  # the data control and place `_half` belongs to
var _for_place := {}


## Two triangles, drawn (no font has to carry the sign).
class Icon extends Control:
	var color := ScenicTheme.TEXT:
		set(v):
			if v != color:
				color = v
				queue_redraw()
	func _init() -> void:
		custom_minimum_size = Vector2(17, 12)
		size_flags_vertical = SIZE_SHRINK_CENTER
		mouse_filter = MOUSE_FILTER_IGNORE
	func _draw() -> void:
		for x in [0.0, 8.0]:
			draw_colored_polygon(PackedVector2Array([Vector2(x, 0), Vector2(x + 8.0, 6), Vector2(x, 12)]), color)


func _init() -> void:
	mouse_filter = MOUSE_FILTER_STOP
	visible = false
	var s := StyleBoxFlat.new()
	s.bg_color = ScenicTheme.GLASS_SOFT
	s.set_corner_radius_all(999)
	s.content_margin_left = 12.0
	s.content_margin_right = 6.0
	s.content_margin_top = 3.0
	s.content_margin_bottom = 3.0
	add_theme_stylebox_override("panel", s)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 2)
	row.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(row)
	_icon = Icon.new()
	row.add_child(_icon)
	for i in SimRate.STEPS.size():
		var b := Button.new()
		b.text = "%d×" % SimRate.STEPS[i]
		b.focus_mode = FOCUS_NONE
		b.custom_minimum_size = Vector2(34, 0)
		b.add_theme_font_override("font", ScenicTheme.condensed())
		b.add_theme_font_size_override("font_size", FONT)
		b.pressed.connect(choose.bind(i))
		row.add_child(b)
		buttons.append(b)
	_paint(0)


func choose(step: int) -> void:
	_open = true  # a touch or a click on the closed pill opens it
	Props.set_v(SimRate.STEP, step)


## Is the control offered now? In the air, outside lessons, challenges and replays; always while the flight runs fast.
static func offered() -> bool:
	return int(Props.get_v(SimRate.STEP, 0)) > 0 or SimRateGuard.blocked() == ""


## 30 Hz from hud.gd: show, open or close, colour and place it. `data` = the pill or the strip, null when the data is off.
func update(data: Control, place: Dictionary, vs: Vector2) -> void:
	var step := clampi(int(Props.get_v(SimRate.STEP, 0)), 0, SimRate.STEPS.size() - 1)
	visible = offered() and (data != null or step > 0)  # data off = a clean screen, but a fast flight always says so
	if not visible:
		_open = false
		return
	var over := Rect2(Vector2.ZERO, size).grow(6.0).has_point(get_local_mouse_position())
	_open = step > 0 or over
	for i in buttons.size():
		buttons[i].visible = _open or i == 0
	if step != _shown:
		_paint(step)
	var sc := float(place.scale)
	if data != _for_data or not is_same(place, _for_place):  # hud.gd makes a new place only when the layout changed
		_for_data = data
		_for_place = place
		_half = 0.0
	if data != null:
		_half = beside(_half, data.get_combined_minimum_size().x * sc * 0.5, over)
	size = get_combined_minimum_size()
	scale = Vector2.ONE * sc
	position = spot(place, _half, size * sc, vs, data.position.y + data.size.y * sc * 0.5 if data != null else -1.0)


## The half width to stand beside: at once when the data grows, when it shrinks only by more than SLACK and never while the
## pointer is on the buttons, so they do not move away under a click. Pure.
static func beside(was: float, now: float, over: bool) -> float:
	return now if now > was or (not over and now < was - SLACK) else was


## Top-left corner: right of the data, level with its middle (`mid`, -1 = no data: at the data's own place); on the left when
## the right side has no room; always whole on the screen. Pure.
static func spot(place: Dictionary, half: float, sz: Vector2, vs: Vector2, mid: float) -> Vector2:
	var cx := float(place.x) * vs.x
	if mid < 0.0:
		return Vector2(cx - sz.x * 0.5, float(place.y) * vs.y).clamp(Vector2.ZERO, (vs - sz).max(Vector2.ZERO))
	cx = clampf(cx, half, maxf(vs.x - half, half))  # the data itself is kept on the screen
	var x := cx + half + GAP
	if x + sz.x > vs.x:
		x = cx - half - GAP - sz.x
	return Vector2(x, mid - sz.y * 0.5).clamp(Vector2.ZERO, (vs - sz).max(Vector2.ZERO))


func _paint(step: int) -> void:
	_shown = step
	_icon.color = AMBER if step > 0 else ScenicTheme.TEXT
	for i in buttons.size():
		var on := i == step
		var fill := (AMBER if step > 0 else Color(1, 1, 1, 0.16)) if on else Color(1, 1, 1, 0.0)
		var ink := ScenicTheme.ACCENT_INK if on and step > 0 else ScenicTheme.TEXT
		for st in ["normal", "hover", "pressed"]:
			var s := StyleBoxFlat.new()
			s.bg_color = fill if on or st == "normal" else Color(1, 1, 1, 0.12)
			s.set_corner_radius_all(999)
			s.content_margin_left = 7.0
			s.content_margin_right = 7.0
			s.content_margin_top = 1.0
			s.content_margin_bottom = 1.0
			buttons[i].add_theme_stylebox_override(st, s)
		for c in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
			buttons[i].add_theme_color_override(c, ink)
