class_name ControlBanner
extends PanelContainer
## The hint at the top right of the controls lesson (training/control_lesson_ui.gd): "Drag to look around" with a small orbit
## drawing. It stays until the pilot has done it once, and comes back when the lesson restarts.

const DRAG := "Drag to look around"
const USED_PX := 60.0  # dragged this far in all: the pilot has found it (a click with a shaky hand has not)

var _icon: Control
var _dragged := 0.0


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel", ScenicTheme.glass(false, ScenicTheme.RADIUS_CARD, 11.0))
	var row := HBoxContainer.new()
	row.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 8)
	add_child(row)
	_icon = Control.new()
	_icon.custom_minimum_size = Vector2(26, 18)
	_icon.size_flags_vertical = SIZE_SHRINK_CENTER
	_icon.mouse_filter = MOUSE_FILTER_IGNORE
	_icon.draw.connect(_draw_icon)
	row.add_child(_icon)
	var l := ControlCard._text(row, ScenicTheme.SIZE_HINT + 1, ScenicTheme.ACCENT)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.mouse_filter = MOUSE_FILTER_IGNORE
	l.text = DRAG


## A (re)start of the lesson: the hint is back.
func restart() -> void:
	_dragged = 0.0


## The pilot dragged the view by `px`. True when that was enough and the hint has just gone.
func dragged(px: float) -> bool:
	if not wanted():
		return false
	_dragged += px
	return not wanted()


## Not found yet?
func wanted() -> bool:
	return _dragged < USED_PX


## A flat ring round a dot, open at the front, with an arrow head at each end.
func _draw_icon() -> void:
	var c := _icon.size * 0.5
	var r := Vector2(11.0, 6.0)
	var pts := PackedVector2Array()
	for i in 25:
		var a := lerpf(PI * 0.72, PI * 2.28, i / 24.0)
		pts.append(c + Vector2(cos(a) * r.x, sin(a) * r.y))
	_icon.draw_polyline(pts, ScenicTheme.ACCENT, 1.8, true)
	for e in [[pts[0], 1.0], [pts[24], -1.0]]:
		var p: Vector2 = e[0]
		_icon.draw_colored_polygon(PackedVector2Array([p + Vector2(4.0 * e[1], 2.0), p + Vector2(-2.0 * e[1], -2.5), p + Vector2(-1.5 * e[1], 4.0)]), ScenicTheme.ACCENT)
	_icon.draw_circle(c, 2.6, ScenicTheme.ACCENT)
