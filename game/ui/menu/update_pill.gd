class_name UpdatePill
extends Button
## The small pill in the home screen's top bar when there is something to say about a new version: "Version 0.2.0 is out",
## "Downloading 62 %", "0.2.0 is ready". It never opens anything by itself; pressing it opens the card (update_card.gd).

var _home := false


func _init() -> void:
	custom_minimum_size = Vector2(0, 38)
	size_flags_vertical = SIZE_SHRINK_CENTER
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	add_theme_font_override("font", ScenicTheme.font("medium"))
	add_theme_font_size_override("font_size", 15)
	for s in ["normal", "hover", "pressed"]:
		var b := StyleBoxFlat.new()
		b.bg_color = Color(ScenicTheme.ACCENT, 0.28 if s == "hover" else 0.16)
		b.border_color = Color(ScenicTheme.ACCENT, 0.55)
		b.set_border_width_all(1)
		b.set_corner_radius_all(ScenicTheme.RADIUS_PILL)
		b.content_margin_left = 16
		b.content_margin_right = 16
		add_theme_stylebox_override(s, b)
	add_theme_stylebox_override("focus", ScenicTheme.focus_ring(ScenicTheme.RADIUS_PILL))
	for k in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
		add_theme_color_override(k, ScenicTheme.TEXT)
	visible = false


func _ready() -> void:
	Updates.changed.connect(refresh)
	Updates.progressed.connect(func(_d, _t): refresh())
	refresh()


func set_home(on: bool) -> void:
	_home = on
	refresh()


func refresh() -> void:
	visible = _home and Updates.notice()
	if visible:
		var t := words(Updates.state, Updates.version(), Updates.percent(), Updates.rolled_back)
		if t != text:
			text = t


## The pill's text (pure, tested).
static func words(state: String, version: String, percent: int, rolled_back: String) -> String:
	if rolled_back != "":
		return "●  %s did not start" % rolled_back
	match state:
		"downloading": return "●  Downloading %d %%" % percent
		"held": return "●  Download paused"
		"unpacking": return "●  Getting %s ready" % version
		"ready": return "●  %s is ready" % version
		"failed": return "●  Update stopped"
	return "●  Version %s is out" % version
