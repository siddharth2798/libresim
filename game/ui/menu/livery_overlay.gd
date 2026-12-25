extends Control
## What lies over the paint page's turntable: the hint, the zoom buttons and the Side / Front / Tail views (livery_page.gd).

var _preview: Control


func _init(preview: Control) -> void:
	_preview = preview
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	var zoom := HBoxContainer.new()
	zoom.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	zoom.offset_left = -88.0
	zoom.offset_top = 8.0
	zoom.offset_right = -8.0
	zoom.offset_bottom = 40.0
	zoom.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	zoom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	zoom.add_theme_constant_override("separation", 4)
	zoom.add_child(_zoom_button("−", 1.0 / 1.18))
	zoom.add_child(_zoom_button("+", 1.18))
	add_child(zoom)
	var views := HBoxContainer.new()
	views.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	views.offset_top = -44.0
	views.offset_bottom = -8.0
	views.alignment = BoxContainer.ALIGNMENT_CENTER
	views.mouse_filter = Control.MOUSE_FILTER_IGNORE
	views.add_theme_constant_override("separation", 4)
	for pair in [["Side", "side"], ["Front", "front"], ["Tail", "tail"]]:
		var b := Button.new()
		b.text = pair[0]
		b.focus_mode = Control.FOCUS_NONE
		_solid(b)
		b.pressed.connect(_preview.face.bind(pair[1]))
		views.add_child(b)
	add_child(views)
	var hint := Label.new()
	hint.text = "Drag to turn · scroll to zoom"
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint.set_anchors_preset(Control.PRESET_TOP_LEFT)
	hint.offset_left = 10.0
	hint.offset_top = 8.0
	hint.add_theme_color_override("font_color", MenuTheme.TEXT)
	hint.add_theme_stylebox_override("normal", _dark())
	hint.add_theme_font_size_override("font_size", 13)
	add_child(hint)


func _zoom_button(text: String, factor: float) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(36, 28)
	_solid(b)
	b.pressed.connect(_preview.zoom_by.bind(factor))
	return b


## A dark fill: the menu's glass buttons and dim text cannot be read against the pale sky of the turntable.
func _solid(b: Button) -> void:
	b.add_theme_stylebox_override("normal", _dark())
	b.add_theme_stylebox_override("hover", MenuTheme.box(Color(0.16, 0.21, 0.29, 0.95), 8, Color(1, 1, 1, 0.3), 8))


func _dark() -> StyleBoxFlat:
	return MenuTheme.box(MenuTheme.PANEL, 8, MenuTheme.LINE, 8)
