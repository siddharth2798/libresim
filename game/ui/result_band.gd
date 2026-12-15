class_name ResultBand
extends Control
## The result screens' look (UI plan C, results option C "Lower third", chosen 2026-12-08): the flight stays visible and the
## outcome sits in a dark band along the bottom of the screen, a line of the outcome's colour on its bottom edge. Three
## columns: `left` (a small upper-case line, the headline in condensed type, a line under it), `middle` (the numbers:
## tiles or bars, steps, a tip) and `actions` (one filled button on top, the others quiet, a text link last). On a narrow
## screen (is_wide false) the columns stack and the middle scrolls. Used by the lesson and challenge results
## (training/training_hud.gd, challenge_hud.gd) and the crash card (ui/crash_screen.gd). Built once per result; nothing
## runs per frame. Buttons come from ResultCard.buttons' look.

const WIDE_W := 900.0  # UI units: three columns from here, stacked below
const MIDDLE_W := 400.0
const ACTIONS_W := 210.0
const SIDE := 56.0
const BOTTOM := 44.0
const SHADE_MIN := 0.42  # of the screen height
const TITLE := 64
const GAP := 32

var accent := ScenicTheme.ACCENT
var body: BoxContainer  # the three columns (horizontal when wide)
var left: VBoxContainer
var middle: VBoxContainer
var actions: VBoxContainer
var title_label: Label
var buttons: Array[Button] = []
var scroll: ScrollContainer  # the middle, scrolled on a narrow screen
var _shade: TextureRect
var _line: ColorRect
var _pad: MarginContainer


func _init(col := ScenicTheme.ACCENT) -> void:
	accent = col
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE  # the flight behind stays visible; only the band takes clicks
	_shade = TextureRect.new()
	_shade.texture = shade_texture()
	_shade.stretch_mode = TextureRect.STRETCH_SCALE
	_shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_shade.mouse_filter = MOUSE_FILTER_STOP
	add_child(_shade)
	_line = ColorRect.new()
	_line.color = accent
	_line.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_line)
	_pad = MarginContainer.new()
	add_child(_pad)
	_pad.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)  # it grows upward to fit: wrapped text knows its height
	_pad.grow_vertical = GROW_DIRECTION_BEGIN  # only once laid out, so the band is never measured by hand
	_pad.resized.connect(_place)
	body = BoxContainer.new()
	body.add_theme_constant_override("separation", GAP)
	body.alignment = BoxContainer.ALIGNMENT_END
	_pad.add_child(body)
	left = _column(0.0)
	left.size_flags_horizontal = SIZE_EXPAND_FILL
	body.add_child(left)
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = SIZE_SHRINK_END
	body.add_child(scroll)
	middle = _column(MIDDLE_W)
	middle.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.add_child(middle)
	actions = _column(ACTIONS_W)
	actions.size_flags_vertical = SIZE_SHRINK_END
	body.add_child(actions)
	resized.connect(_place)


func _column(w: float) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	v.custom_minimum_size = Vector2(w, 0)
	v.size_flags_vertical = SIZE_SHRINK_END
	return v


## The band's shade: clear at the top, near-solid glass at the bottom (one small gradient texture, no shader).
static func shade_texture() -> GradientTexture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.34, 1.0])
	g.colors = PackedColorArray([Color(ScenicTheme.GLASS, 0.0), Color(ScenicTheme.GLASS, 0.82), Color(ScenicTheme.GLASS, 0.95)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.width = 4
	t.height = 128
	t.fill_from = Vector2(0, 0)
	t.fill_to = Vector2(0, 1)
	return t


static func is_wide(window_w: float) -> bool:
	return window_w >= WIDE_W


## Lay the band out for a window `w` UI units wide (the owner calls it with its window; resizing calls it too).
func layout_for(window: Vector2) -> void:
	var wide := is_wide(window.x)
	body.vertical = not wide
	middle.custom_minimum_size.x = MIDDLE_W if wide else 0.0
	actions.custom_minimum_size.x = ACTIONS_W if wide else 0.0
	scroll.custom_minimum_size.y = 0.0 if wide else clampf(window.y * 0.32, 90.0, 260.0)
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED if wide else ScrollContainer.SCROLL_MODE_AUTO
	var side := SIDE if wide else 20.0
	for s in ["left", "right"]:
		_pad.add_theme_constant_override("margin_" + s, int(side))
	_pad.add_theme_constant_override("margin_bottom", int(BOTTOM if wide else 16.0))
	_place()


func _place() -> void:
	var sz := size
	if sz.x < 1.0:
		return
	var shade_h := maxf(sz.y * SHADE_MIN, _pad.size.y + 120.0)
	_shade.position = Vector2(0, sz.y - shade_h)
	_shade.size = Vector2(sz.x, shade_h)
	_line.position = Vector2(0, sz.y - 3.0)
	_line.size = Vector2(sz.x, 3.0)


## The small upper-case line over the headline, in the outcome's colour.
func eyebrow(text: String, col := Color.TRANSPARENT) -> Label:
	var l := Label.new()
	l.text = text.to_upper()
	ScenicTheme.use_font(l, "semibold", ScenicTheme.SIZE_LABEL)
	l.add_theme_color_override("font_color", accent if col.a == 0.0 else col)
	left.add_child(l)
	return l


func headline(text: String, size := TITLE, col := ScenicTheme.TEXT) -> Label:
	title_label = ResultCard.headline(text, size, col)
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	left.add_child(title_label)
	return title_label


## A wrapped line of text added to `parent`.
static func line(parent: Control, text: String, size := ScenicTheme.SIZE_BODY, col := ScenicTheme.TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(120, 0)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	parent.add_child(l)
	return l


## A value tile: caption, the value in condensed type, a note in the level's colour; a line of that colour on top.
static func tile(caption: String, value: String, note: String, col: Color) -> PanelContainer:
	var p := PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = Color(1, 1, 1, 0.06)
	s.set_corner_radius_all(ScenicTheme.RADIUS_CARD)
	s.border_color = col
	s.border_width_top = 2
	s.content_margin_left = 14.0
	s.content_margin_right = 14.0
	s.content_margin_top = 12.0
	s.content_margin_bottom = 12.0
	p.add_theme_stylebox_override("panel", s)
	p.size_flags_horizontal = SIZE_EXPAND_FILL
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	p.add_child(v)
	line(v, caption, ScenicTheme.SIZE_HINT, ScenicTheme.DIM)
	var big := ResultCard.headline(value, 30)
	big.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	v.add_child(big)
	line(v, note, ScenicTheme.SIZE_LABEL, col)
	return p


## A scored part as a line and a bar: "label · value" with "points / of" on the right, the bar filled to `frac`.
static func bar_row(label: String, right: String, frac: float, col: Color) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	var h := HBoxContainer.new()
	v.add_child(h)
	var l := line(h, label, ScenicTheme.SIZE_BODY - 1)
	l.size_flags_horizontal = SIZE_EXPAND_FILL
	var r := ResultCard.headline(right, 18)
	h.add_child(r)
	var track := ProgressBar.new()
	track.show_percentage = false
	track.min_value = 0.0
	track.max_value = 1.0
	track.value = clampf(frac, 0.0, 1.0)
	track.custom_minimum_size = Vector2(0, 6)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(1, 1, 1, 0.12)
	bg.set_corner_radius_all(3)
	var fg := StyleBoxFlat.new()
	fg.bg_color = col
	fg.set_corner_radius_all(3)
	track.add_theme_stylebox_override("background", bg)
	track.add_theme_stylebox_override("fill", fg)
	v.add_child(track)
	return v


## The actions: items [text, callable] or [text, callable, "link"]; the one at `primary` is filled and on top, the
## others quiet below it (two to a row), a "link" item last as plain text.
func set_actions(items: Array, primary: int) -> Array[Button]:
	buttons.clear()
	var quiet := GridContainer.new()
	quiet.columns = 2
	quiet.add_theme_constant_override("h_separation", 8)
	quiet.add_theme_constant_override("v_separation", 8)
	var links: Array[Button] = []
	for i in items.size():
		var b := Button.new()
		b.text = str(items[i][0])
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.pressed.connect(items[i][1])
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		if i == primary:
			b.custom_minimum_size = Vector2(0, 48)
			b.add_theme_font_size_override("font_size", ScenicTheme.SIZE_BODY)
			ScenicTheme.style_pill(b, true, ScenicTheme.ACCENT)
			actions.add_child(b)
		elif items[i].size() > 2 and str(items[i][2]) == "link":
			b.flat = true
			b.custom_minimum_size = Vector2(0, 32)
			b.add_theme_color_override("font_color", ScenicTheme.DIM)
			b.add_theme_font_size_override("font_size", ScenicTheme.SIZE_HINT + 1)
			links.append(b)
		else:
			b.custom_minimum_size = Vector2(0, 44)
			b.add_theme_font_size_override("font_size", ScenicTheme.SIZE_HINT + 1)
			ScenicTheme.style_pill(b, false, ScenicTheme.ACCENT)
			quiet.add_child(b)
		buttons.append(b)
	if quiet.get_child_count() == 1:
		quiet.columns = 1
	if quiet.get_child_count() > 0:
		actions.add_child(quiet)
	else:
		quiet.free()  # one filled button and a link: no quiet row
	for b in links:
		actions.add_child(b)
	return buttons
