class_name DialogIcon
extends Control
## The badge icon of a question dialog (UI plan C dialogs option B, chosen 2026-12-08): a rounded square tinted with the
## dialog's tone and a line icon drawn in that tone (no image assets): "warn" (a triangle with !), "restart" (a circular
## arrow), "power", "screen", "cloud", "trash", "pad" (a gamepad),
## "globe", "download", "check", "code" (the internet question, the update cards), "land", "folder" (the scenery card). Drawn once; nothing runs per frame.

const SIZE := 56.0
const KINDS := ["warn", "restart", "power", "screen", "cloud", "trash", "pad", "globe", "download", "check", "code", "land", "folder"]

var kind := "warn"
var tone := ScenicTheme.WARN


func _init(kind_ := "warn", tone_ := ScenicTheme.WARN) -> void:
	kind = kind_ if kind_ in KINDS else "warn"
	tone = tone_
	custom_minimum_size = Vector2(SIZE, SIZE)
	size_flags_horizontal = SIZE_SHRINK_CENTER
	mouse_filter = MOUSE_FILTER_IGNORE


func _draw() -> void:
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(tone, 0.14)
	bg.set_corner_radius_all(18)
	draw_style_box(bg, Rect2(Vector2.ZERO, Vector2(SIZE, SIZE)))
	var c := Vector2(SIZE, SIZE) * 0.5
	var w := 2.4
	match kind:
		"warn":
			var pts := PackedVector2Array([c + Vector2(0, -12), c + Vector2(13, 11), c + Vector2(-13, 11), c + Vector2(0, -12)])
			draw_polyline(pts, tone, w, true)
			draw_line(c + Vector2(0, -3), c + Vector2(0, 3), tone, w, true)
			draw_circle(c + Vector2(0, 7), 1.5, tone)
		"restart":
			draw_arc(c, 11.0, deg_to_rad(-60), deg_to_rad(250), 28, tone, w, true)
			var tip := c + Vector2(cos(deg_to_rad(-60)), sin(deg_to_rad(-60))) * 11.0
			draw_polyline(PackedVector2Array([tip + Vector2(-6, -2), tip, tip + Vector2(-1, 6)]), tone, w, true)
		"power":
			draw_arc(c + Vector2(0, 1), 11.0, deg_to_rad(-55), deg_to_rad(235), 28, tone, w, true)
			draw_line(c + Vector2(0, -13), c + Vector2(0, -1), tone, w, true)
		"screen":
			var r := Rect2(c + Vector2(-13, -11), Vector2(26, 17))
			var sb := StyleBoxFlat.new()
			sb.draw_center = false
			sb.border_color = tone
			sb.set_border_width_all(2)
			sb.set_corner_radius_all(3)
			draw_style_box(sb, r)
			draw_line(c + Vector2(0, 6), c + Vector2(0, 11), tone, w, true)
			draw_line(c + Vector2(-6, 12), c + Vector2(6, 12), tone, w, true)
		"cloud":
			draw_arc(c + Vector2(-6, 3), 6.0, deg_to_rad(90), deg_to_rad(250), 14, tone, w, true)
			draw_arc(c + Vector2(1, -2), 8.0, deg_to_rad(190), deg_to_rad(345), 16, tone, w, true)
			draw_arc(c + Vector2(8, 3), 6.0, deg_to_rad(-80), deg_to_rad(90), 14, tone, w, true)
			draw_line(c + Vector2(-6, 9), c + Vector2(8, 9), tone, w, true)
		"trash":
			draw_line(c + Vector2(-12, -8), c + Vector2(12, -8), tone, w, true)
			draw_polyline(PackedVector2Array([c + Vector2(-9, -8), c + Vector2(-7, 12), c + Vector2(7, 12), c + Vector2(9, -8)]), tone, w, true)
			draw_polyline(PackedVector2Array([c + Vector2(-4, -8), c + Vector2(-4, -12), c + Vector2(4, -12), c + Vector2(4, -8)]), tone, w, true)
			draw_line(c + Vector2(-2, -3), c + Vector2(-2, 7), tone, 2.0, true)
			draw_line(c + Vector2(2, -3), c + Vector2(2, 7), tone, 2.0, true)
		"pad":
			var body := StyleBoxFlat.new()
			body.draw_center = false
			body.border_color = tone
			body.set_border_width_all(2)
			body.set_corner_radius_all(7)
			draw_style_box(body, Rect2(c + Vector2(-14, -7), Vector2(28, 15)))
			draw_line(c + Vector2(-9, 0), c + Vector2(-4, 0), tone, 2.0, true)
			draw_line(c + Vector2(-6.5, -2.5), c + Vector2(-6.5, 2.5), tone, 2.0, true)
			draw_circle(c + Vector2(6, -1), 1.6, tone)
			draw_circle(c + Vector2(9, 2), 1.6, tone)
		"globe":
			draw_arc(c, 12.0, 0.0, TAU, 36, tone, w, true)
			draw_line(c + Vector2(-12, 0), c + Vector2(12, 0), tone, 2.0, true)
			draw_set_transform(c, 0.0, Vector2(0.45, 1.0))
			draw_arc(Vector2.ZERO, 12.0, 0.0, TAU, 36, tone, w, true)
			draw_set_transform(Vector2.ZERO)
		"download":
			draw_line(c + Vector2(0, -12), c + Vector2(0, 5), tone, w, true)
			draw_polyline(PackedVector2Array([c + Vector2(-7, -1), c + Vector2(0, 6), c + Vector2(7, -1)]), tone, w, true)
			draw_line(c + Vector2(-11, 12), c + Vector2(11, 12), tone, w, true)
		"check":
			draw_polyline(PackedVector2Array([c + Vector2(-10, 1), c + Vector2(-3, 8), c + Vector2(10, -7)]), tone, w, true)
		"land":
			draw_polyline(PackedVector2Array([c + Vector2(-13, 10), c + Vector2(-4, -5), c + Vector2(1, 3), c + Vector2(5, -2), c + Vector2(13, 10), c + Vector2(-13, 10)]), tone, w, true)
			draw_arc(c + Vector2(8, -9), 2.6, 0.0, TAU, 16, tone, 2.0, true)
		"folder":
			draw_polyline(PackedVector2Array([c + Vector2(-12, 9), c + Vector2(-12, -9), c + Vector2(-4, -9), c + Vector2(-1, -5), c + Vector2(12, -5), c + Vector2(12, 9), c + Vector2(-12, 9)]), tone, w, true)
		"code":
			draw_polyline(PackedVector2Array([c + Vector2(-5, -7), c + Vector2(-12, 0), c + Vector2(-5, 7)]), tone, w, true)
			draw_polyline(PackedVector2Array([c + Vector2(5, -7), c + Vector2(12, 0), c + Vector2(5, 7)]), tone, w, true)
