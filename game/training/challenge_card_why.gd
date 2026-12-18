class_name ChallengeCardWhy
extends PanelContainer
## "Why this score?" on the challenge result card (training/challenge_card.gd): a closed dropdown that opens to the deductions (each
## mistake, the points it cost and what to do about it) and every scored part (the value flown and the target), so a low or a high
## score explains itself. Built from ChallengeCardData's `deductions`, `items`, `go_arounds` and `same_weather`. Closed when it appears.

signal toggled(open: bool)

var header: Button
var body: VBoxContainer
var open := false
var _chevron: TextureRect


func setup(d: Dictionary) -> ChallengeCardWhy:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1, 1, 1, 0.03)
	sb.border_color = Color(1, 1, 1, 0.14)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(10)
	add_theme_stylebox_override("panel", sb)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	add_child(col)
	header = Button.new()
	header.text = "Why this score?"
	header.flat = true
	header.alignment = HORIZONTAL_ALIGNMENT_LEFT
	header.custom_minimum_size = Vector2(0, 44)
	header.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	ScenicTheme.use_font(header, "semibold", ScenicTheme.SIZE_BODY - 1)
	var pad_box := StyleBoxEmpty.new()  # room to the left, so the words do not touch the frame
	pad_box.content_margin_left = 14.0
	for s in ["normal", "hover", "pressed"]:
		header.add_theme_stylebox_override(s, pad_box)
	var focus := StyleBoxFlat.new()  # the keyboard focus stays visible
	focus.bg_color = Color(0, 0, 0, 0)
	focus.border_color = ScenicTheme.ACCENT
	focus.set_border_width_all(2)
	focus.set_corner_radius_all(10)
	focus.content_margin_left = 14.0
	header.add_theme_stylebox_override("focus", focus)
	header.pressed.connect(toggle)
	col.add_child(header)
	_chevron = TextureRect.new()
	_chevron.texture = ThemeDB.get_default_theme().get_icon("arrow", "OptionButton")
	_chevron.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chevron.modulate = ScenicTheme.DIM
	_chevron.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	_chevron.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	_chevron.offset_left = -34.0
	_chevron.offset_right = -14.0
	_chevron.offset_top = -10.0
	_chevron.offset_bottom = 10.0
	header.add_child(_chevron)
	var pad := MarginContainer.new()
	for side in ["left", "right", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, 14)
	body = VBoxContainer.new()
	body.add_theme_constant_override("separation", 6)
	pad.add_child(body)
	pad.visible = false
	col.add_child(pad)
	_fill(d)
	return self


## Open or close the dropdown.
func toggle() -> void:
	set_open(not open)


func set_open(on: bool) -> void:
	open = on
	body.get_parent().visible = on
	_chevron.flip_v = on
	toggled.emit(on)


func _fill(d: Dictionary) -> void:
	_line("DEDUCTIONS", 12, ScenicTheme.FAINT)
	var cuts: Array = d.get("deductions", [])
	if cuts.is_empty():
		_line("None: nothing was broken on the way.", 13, ScenicTheme.DIM)
	for c in cuts:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 12)
		body.add_child(h)
		var why := _line(str(c.reason), 14, ScenicTheme.BAD, h)
		why.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(LeaderboardRows.label("−%d" % int(c.points), 14, ScenicTheme.BAD, "semibold"))
		if str(c.get("tip", "")) != "":
			_line(str(c.tip), 13, ScenicTheme.DIM)
	_line("PART MARKS", 12, ScenicTheme.FAINT)
	for it in d.get("items", []):
		var row := VBoxContainer.new()
		row.add_theme_constant_override("separation", 0)
		body.add_child(row)
		var h := HBoxContainer.new()
		row.add_child(h)
		var title := _line(str(it.label), 14, ScenicTheme.TEXT, h)
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(LeaderboardRows.label("%d %%" % int(it.pct), 14, ChallengeCardParts.bar_colour(float(it.frac))))
		_line(detail(it), 12, ScenicTheme.FAINT, row)
	if int(d.get("go_arounds", 0)) > 0:
		_line("Go-arounds flown: %d (no deduction; the score counts the last approach)." % int(d.go_arounds), 12, ScenicTheme.FAINT)
	if bool(d.get("same_weather", false)):
		_line("Same wind and gusts every attempt.", 12, ScenicTheme.FAINT)


## "740 m  ·  aim up to 750 m", or "not reached" for a part that never happened.
static func detail(it: Dictionary) -> String:
	if not bool(it.get("reached", true)):
		return "not reached"
	var bits: Array[String] = [str(it.value_text)]
	if str(it.get("target", "")) != "":
		bits.append(str(it.target))
	return "  ·  ".join(bits)


func _line(text: String, size: int, col: Color, parent: Control = null) -> Label:
	var l := LeaderboardRows.label(text, size, col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 100.0
	(parent if parent != null else body).add_child(l)
	return l
