extends RefCounted
## The widgets of the pause screen (ui/pause_menu.gd), UI plan C 4.7: the header ("Paused" and the context line), the
## large text menu (Resume as a 44-unit word, then the other items in 20-unit text in three groups), the sheet a page
## opens in, and the key-hint footer with the data attribution line. Each builder returns {root, ...the parts the pause
## screen updates}. No behaviour here; the pause screen wires the callbacks.

const Credits := preload("res://ui/credits_screen.gd")  # the data attribution line stays on screen
const RESUME_SIZE := 44  # ScenicTheme.SIZE_MENU_PAUSE
const ITEM_SIZE := 20
const MENU_W := 360.0
const HINTS := [["Esc", "Resume"], ["↑ ↓", "Move"], ["Enter", "Select"]]


## "Paused" in condensed type and the context line under it.
static func header() -> Dictionary:
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 0)
	var t := Label.new()
	t.text = "Paused"
	t.add_theme_font_override("font", ScenicTheme.condensed())
	t.add_theme_font_size_override("font_size", ScenicTheme.SIZE_BIG)
	t.add_theme_color_override("font_color", ScenicTheme.TEXT)
	vb.add_child(t)
	var ctx := Label.new()
	ctx.add_theme_font_size_override("font_size", ScenicTheme.SIZE_BODY)
	ctx.add_theme_color_override("font_color", ScenicTheme.DIM)
	ctx.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	ctx.clip_text = true
	vb.add_child(ctx)
	return {"root": vb, "context": ctx}


## The menu. on_press(id) / on_focus(id) are bound per button. Groups get a small upper-case heading.
static func menu(items: Array, on_press: Callable, on_focus: Callable) -> Dictionary:
	var vb := VBoxContainer.new()
	vb.custom_minimum_size = Vector2(MENU_W, 0)
	vb.add_theme_constant_override("separation", 2)
	var buttons := {}
	for it in items:
		if it.has("group"):
			var gap := Control.new()
			gap.custom_minimum_size = Vector2(0, 8)  # the whole menu fits 1280 x 720 at 100 % without scrolling
			vb.add_child(gap)
			vb.add_child(LessonMapPage.heading(str(it.group)))
			continue
		var b := item_button(it, it.id == "resume")
		b.pressed.connect(on_press.bind(it.id))
		b.focus_entered.connect(on_focus.bind(it.id))
		vb.add_child(b)
		buttons[it.id] = b
	return {"root": vb, "buttons": buttons}


## One menu item: plain text (Resume large), its hotkey to the right in faint type, an accent bar and white text when
## focused or hovered (no box: the screen behind stays visible).
static func item_button(it: Dictionary, big: bool) -> Button:
	var b := Button.new()
	b.text = str(it.label)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.flat = true
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	b.custom_minimum_size = Vector2(0, 60 if big else 30)
	if big:
		b.add_theme_font_override("font", ScenicTheme.condensed())
	b.add_theme_font_size_override("font_size", RESUME_SIZE if big else ITEM_SIZE)
	b.add_theme_color_override("font_color", ScenicTheme.TEXT if big else ScenicTheme.DIM)
	for s in ["font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(s, ScenicTheme.TEXT)
	b.add_theme_stylebox_override("normal", _bar_box(false))
	b.add_theme_stylebox_override("pressed", _bar_box(true))
	b.add_theme_stylebox_override("hover", _bar_box(true))
	b.add_theme_stylebox_override("hover_pressed", _bar_box(true))
	b.add_theme_stylebox_override("focus", _bar_box(true))
	if it.has("key"):
		var k := Label.new()
		k.text = str(it.key)
		k.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		k.offset_right = -6
		k.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		k.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		k.mouse_filter = Control.MOUSE_FILTER_IGNORE
		k.add_theme_font_size_override("font_size", ScenicTheme.SIZE_HINT)
		k.add_theme_color_override("font_color", ScenicTheme.FAINT)
		b.add_child(k)
	return b


## The item's background: nothing, or (lit) the accent bar on its left edge.
static func _bar_box(lit: bool) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(1, 1, 1, 0.06 if lit else 0.0)
	s.border_color = ScenicTheme.ACCENT
	s.border_width_left = 4 if lit else 0
	s.set_corner_radius_all(4)
	s.content_margin_left = 16.0
	s.content_margin_right = 8.0
	return s


## The sheet a page opens in: "◀ Back", the page title and its line, and the host the page sits in.
static func sheet() -> Dictionary:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", ScenicTheme.glass(false, ScenicTheme.RADIUS_PANEL, 20.0))
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	pc.add_child(vb)
	var back := HomeScrim.top_link("◀  Back")
	back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	vb.add_child(back)
	var title := Label.new()
	title.add_theme_font_override("font", ScenicTheme.condensed())
	title.add_theme_font_size_override("font_size", ScenicTheme.SIZE_BIG - 4)
	vb.add_child(title)
	var sub := LessonMapPage.note("")
	sub.add_theme_font_size_override("font_size", ScenicTheme.SIZE_BODY - 1)
	vb.add_child(sub)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 6)
	vb.add_child(gap)
	var host := MarginContainer.new()
	host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(host)
	return {"root": pc, "title": title, "sub": sub, "host": host, "back": back}


## Key hints and the data attribution line.
static func footer() -> Dictionary:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 22)
	col.add_child(hb)
	var esc: Label
	for h in HINTS:
		var chip := HBoxContainer.new()
		chip.add_theme_constant_override("separation", 8)
		var key := Label.new()
		key.text = h[0]
		key.add_theme_font_size_override("font_size", ScenicTheme.SIZE_HINT)
		key.add_theme_color_override("font_color", ScenicTheme.TEXT)
		var kb := StyleBoxFlat.new()
		kb.bg_color = Color(1, 1, 1, 0.12)
		kb.set_corner_radius_all(5)
		kb.content_margin_left = 7.0
		kb.content_margin_right = 7.0
		key.add_theme_stylebox_override("normal", kb)
		chip.add_child(key)
		var what := Label.new()
		what.text = h[1]
		what.add_theme_font_size_override("font_size", ScenicTheme.SIZE_HINT + 1)
		what.add_theme_color_override("font_color", ScenicTheme.DIM)
		chip.add_child(what)
		hb.add_child(chip)
		if h[0] == "Esc":
			esc = what
	var attr := Label.new()
	attr.text = Credits.attribution_line()
	attr.add_theme_font_size_override("font_size", 10)
	attr.add_theme_color_override("font_color", Color(1, 1, 1, 0.6))
	attr.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	attr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(attr)
	return {"root": col, "esc_hint": esc}
