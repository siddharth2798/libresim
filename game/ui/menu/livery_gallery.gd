extends GridContainer
## The ready-made liveries as picture buttons (LiveryReady): one click paints the whole aircraft. The first is the factory
## paint. The one in use has the accent border.

signal chosen(key: String)  # "" = factory

const TILE := Vector2(150, 69)

var _tiles := {}  # key -> Button


func _init() -> void:
	columns = 3
	add_theme_constant_override("h_separation", 8)
	add_theme_constant_override("v_separation", 8)
	size_flags_horizontal = SIZE_EXPAND_FILL
	resized.connect(_fit)


## Tiles for this aircraft, `current` marked ("" = factory, "-" = the pilot's own paint, nothing marked).
func bind(aircraft_id: String, current: String) -> void:
	if get_meta("aircraft", "") != aircraft_id:
		set_meta("aircraft", aircraft_id)
		_tiles.clear()
		for c in get_children():
			remove_child(c)
			c.queue_free()
		var list := LiveryReady.for_aircraft(aircraft_id)
		visible = not list.is_empty()
		if visible:
			_add("", "Factory", "The paint it came with", "")
		for d in list:
			_add(d.key, d.name, d.note, LiveryReady.thumb_path(aircraft_id, d.key))
	for k in _tiles:
		_tiles[k].set_pressed_no_signal(k == current)


func _add(key: String, title: String, note: String, thumb: String) -> void:
	var b := Button.new()
	b.toggle_mode = true
	b.tooltip_text = note
	b.custom_minimum_size = Vector2(0, TILE.y + 30.0)
	b.size_flags_horizontal = SIZE_EXPAND_FILL
	b.add_theme_stylebox_override("normal", MenuTheme.box(Color(1, 1, 1, 0.04), 8, Color(1, 1, 1, 0.08), 4))
	b.add_theme_stylebox_override("hover", MenuTheme.box(Color(1, 1, 1, 0.10), 8, Color(1, 1, 1, 0.22), 4))
	for state in ["pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(state, MenuTheme.box(Color(1, 1, 1, 0.08), 8, MenuTheme.ACCENT, 4))
	b.pressed.connect(_pick.bind(key))
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 5)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 2)
	b.add_child(box)
	var pic := TextureRect.new()
	pic.size_flags_vertical = SIZE_EXPAND_FILL
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	pic.clip_contents = true
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if thumb == "":
		thumb = LiveryReady.thumb_path(str(get_meta("aircraft")), "factory")
	if ResourceLoader.exists(thumb):
		pic.texture = load(thumb)
	box.add_child(pic)
	var name := Label.new()
	name.text = title
	name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	MenuTheme.use_font(name, "semibold", 13)
	box.add_child(name)
	add_child(b)
	_tiles[key] = b


func _pick(key: String) -> void:
	for k in _tiles:
		_tiles[k].set_pressed_no_signal(k == key)
	chosen.emit(key)


func _fit() -> void:
	columns = clampi(int((size.x + 8.0) / (TILE.x + 8.0)), 2, 4)
