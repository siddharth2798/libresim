extends PanelContainer
## The Free-flight setup's side panel (UI plan C, 4.2): four tabs, Where, Aircraft, Conditions and Extras, each with a
## status dot (ready, check, or nothing chosen for Extras), above the selected tab's content in a vertical scroll area.
## A tab holds one or more setup pages (ui/menu/*_page.gd) stacked; the panel holds no setup itself.

signal tab_changed(id: String)
signal map_toggled  # the "Map" button, shown on narrow screens where the panel covers the map

## [id, title]
const TABS := [["where", "Where"], ["aircraft", "Aircraft"], ["conditions", "Conditions"], ["extras", "Extras"]]

var cur := "where"
var tab_btns := {}  # id -> Button
var bodies := {}  # id -> VBoxContainer holding the pages
var map_btn: Button
var _scrolls := {}  # id -> ScrollContainer
var _levels := {}  # id -> "ok" | "warn" | "bad" | "none"


func _init() -> void:
	add_theme_stylebox_override("panel", ScenicTheme.map_panel())
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	add_child(col)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 6)
	col.add_child(head)
	var strip := HBoxContainer.new()
	strip.size_flags_horizontal = SIZE_EXPAND_FILL
	strip.add_theme_constant_override("separation", 4)
	head.add_child(strip)
	var group := ButtonGroup.new()
	for t in TABS:
		var b := Button.new()
		b.text = t[1]
		b.toggle_mode = true
		b.button_group = group
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		_style_tab(b)
		b.pressed.connect(show_tab.bind(t[0]))
		strip.add_child(b)
		tab_btns[t[0]] = b
		var sc := ScrollContainer.new()
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		sc.size_flags_vertical = SIZE_EXPAND_FILL
		sc.follow_focus = true
		col.add_child(sc)
		var body := VBoxContainer.new()
		body.size_flags_horizontal = SIZE_EXPAND_FILL
		body.add_theme_constant_override("separation", 18)
		sc.add_child(body)
		bodies[t[0]] = body
		_scrolls[t[0]] = sc
	map_btn = Button.new()
	map_btn.text = "Map"
	map_btn.visible = false
	map_btn.tooltip_text = "Show the map (the panel covers it on a small screen)"
	ScenicTheme.style_pill(map_btn, false)
	map_btn.pressed.connect(func(): map_toggled.emit())
	head.add_child(map_btn)
	show_tab("where")


func _style_tab(b: Button) -> void:
	var on := StyleBoxFlat.new()
	on.bg_color = Color(1, 1, 1, 0.14)
	on.set_corner_radius_all(ScenicTheme.RADIUS_ROW)
	on.content_margin_top = 8
	on.content_margin_bottom = 8
	var off := on.duplicate() as StyleBoxFlat
	off.bg_color = Color(1, 1, 1, 0.0)
	var hover := on.duplicate() as StyleBoxFlat
	hover.bg_color = Color(1, 1, 1, 0.08)
	b.add_theme_stylebox_override("normal", off)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", on)
	b.add_theme_stylebox_override("hover_pressed", on)
	b.add_theme_stylebox_override("focus", ScenicTheme.focus_ring())
	b.add_theme_font_override("font", ScenicTheme.font("medium"))
	b.add_theme_color_override("font_color", ScenicTheme.DIM)
	for k in ["font_pressed_color", "font_hover_pressed_color", "font_hover_color", "font_focus_color"]:
		b.add_theme_color_override(k, ScenicTheme.TEXT)


## Put a page into a tab (in order).
func add_page(tab: String, page: Control) -> void:
	page.size_flags_horizontal = SIZE_EXPAND_FILL
	bodies[tab].add_child(page)


func show_tab(id: String) -> void:
	if not bodies.has(id):
		return
	cur = id
	for t in bodies:
		_scrolls[t].visible = t == id
		(tab_btns[t] as Button).set_pressed_no_signal(t == id)
	tab_changed.emit(id)


func next_tab(step: int) -> void:
	var ids: Array = TABS.map(func(t): return t[0])
	show_tab(ids[posmod(ids.find(cur) + step, ids.size())])


## A tab's status: a small mark after its title (● ready, ▲ check, nothing when nothing optional is chosen).
func set_level(id: String, lvl: String) -> void:
	_levels[id] = lvl
	var title: String = TABS.filter(func(t): return t[0] == id)[0][1]
	var b: Button = tab_btns[id]
	b.text = title + {"ok": "  ●", "warn": "  ▲", "bad": "  ▲"}.get(lvl, "")
	b.tooltip_text = {"ok": "Ready", "warn": "Something to look at", "bad": "A problem: Fly will ask first"}.get(lvl, "Nothing chosen (optional)")


func level(id: String) -> String:
	return _levels.get(id, "none")


func set_scale_k(k: float) -> void:
	for id in tab_btns:
		(tab_btns[id] as Button).add_theme_font_size_override("font_size", int(15 * k))
