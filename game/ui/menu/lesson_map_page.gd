class_name LessonMapPage
extends Control
## Training and Challenges, UI plan C (4.3; docs/UI-PLAN-C.md): the same layout as the Free-flight setup. The region map
## fills the screen (SetupMap) with a numbered pin over each airport a lesson or challenge starts from; the side panel
## holds the page (training_page.gd or challenges_page.gd: the list, then the chosen item); the start bar bottom left has
## the chosen item in one line and the one filled button (Start lesson / Start challenge). Choosing an item frames its
## start on the map (LessonMap.view_of: close in for a runway start, the whole approach for an air start); a click on a
## pinned airport chooses the first item there. "◀ Main menu" sits top left.
## Keys: Up / Down move through the list (a focused card is the chosen one), Enter on a card or Ctrl+Enter starts,
## Esc goes back (start_screen.gd). Below NARROW_SCREEN the panel takes the width and the map is hidden.

signal back_pressed
signal primary_pressed

const PANEL_W := 500.0
const MARGIN := 24.0
const NARROW_SCREEN := 1100.0
const LOW_SCREEN := 420.0  # narrow and lower than this (large text in a small window): the list takes the heading's room
const BAR_H := 96.0
const BOTTOM := 12.0  # air between the screen's last edge and the attribution line under it

var map: SetupMap
var panel: PanelContainer
var page: Control  # training_page.gd / challenges_page.gd
var pages: Array[Control] = []  # [page]: the same field as SheetFrame, for the start screen and tests
var title: Label
var prompt: Label
var bar: PanelContainer
var summary: Label
var primary_btn: Button
var back_btn: Button
var _framed := ""  # the item and layout the map was last framed for


func _init(page_script := "", title_text := "", prompt_text := "") -> void:
	size_flags_horizontal = SIZE_EXPAND_FILL
	size_flags_vertical = SIZE_EXPAND_FILL
	map = SetupMap.new()
	map.set_data(RouteEdit.db(), RoutePageData.airports())
	add_child(map)
	panel = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", ScenicTheme.map_panel())
	add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	panel.add_child(col)
	title = Label.new()
	title.text = title_text
	title.add_theme_font_override("font", ScenicTheme.condensed())
	title.add_theme_font_size_override("font_size", ScenicTheme.SIZE_BIG)
	col.add_child(title)
	prompt = note(prompt_text)
	col.add_child(prompt)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_vertical = SIZE_EXPAND_FILL
	sc.follow_focus = true
	col.add_child(sc)
	var pad := MarginContainer.new()
	pad.size_flags_horizontal = SIZE_EXPAND_FILL
	pad.add_theme_constant_override("margin_right", 12)  # room for the scroll bar
	sc.add_child(pad)
	if page_script != "":
		page = VBoxContainer.new()
		page.set_script(load(page_script))
		page.size_flags_horizontal = SIZE_EXPAND_FILL
		pad.add_child(page)
		pages.append(page)
	bar = PanelContainer.new()
	bar.add_theme_stylebox_override("panel", ScenicTheme.map_panel())
	add_child(bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	bar.add_child(row)
	summary = Label.new()
	summary.size_flags_horizontal = SIZE_EXPAND_FILL
	summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	summary.custom_minimum_size = Vector2(240, 0)  # a wrapping label measured at no width asks for a huge height
	summary.max_lines_visible = 2
	summary.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	summary.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	summary.add_theme_color_override("font_color", ScenicTheme.DIM)
	ScenicTheme.use_font(summary, "regular", 17)
	row.add_child(summary)
	primary_btn = Button.new()
	primary_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	primary_btn.size_flags_vertical = SIZE_SHRINK_CENTER
	primary_btn.custom_minimum_size = Vector2(200, 56)
	primary_btn.add_theme_font_size_override("font_size", 19)
	ScenicTheme.style_pill(primary_btn, true, ScenicTheme.ACCENT)
	primary_btn.pressed.connect(on_primary)
	row.add_child(primary_btn)
	back_btn = HomeScrim.top_link("◀  Main menu")  # last in the tree: Tab reaches it after the list and the start button
	back_btn.pressed.connect(go_back)
	add_child(back_btn)
	map.airport_picked.connect(_pick_airport)
	resized.connect(_layout)
	if page != null:
		primary_btn.text = page.primary_text()
		Scenery.changed.connect(refresh)
		page.changed.connect(refresh)
		page.ready.connect(_wire_cards, CONNECT_ONE_SHOT)


## Called each time the screen is opened from the home screen: the chosen item on the map.
func enter() -> void:
	_framed = ""
	refresh()


## The start bar and the map from the page's chosen item.
func refresh() -> void:
	if page == null:
		return
	summary.text = page.summary()
	var list: Array = page.items()
	map.pins = LessonMap.pins(list)
	if list.is_empty():
		map.queue_redraw()
		return
	var v := LessonMap.view_of(LessonMap.spec(list[page.selected()]))
	map.selected = v.selected
	primary_btn.text = page.primary_text() if RegionMark.lacks(str(v.selected)) == "" else "↓  Get the scenery"
	map.sel = v.sel
	map.start = v.start
	map.stands = []
	var key := "%d|%s|%s" % [page.selected(), size, panel.visible]
	if key != _framed:  # a new item or a new layout: frame it; the help level changing leaves the pilot's pan alone
		var layout_changed := _framed.get_slice("|", 1) != key.get_slice("|", 1) or _framed == ""
		_framed = key
		frame(v)
		if layout_changed:
			prefetch_all()
	map.queue_redraw()


## Load ahead the imagery of every item's framing (the chosen one first), so choosing another shows sharp tiles at once
## instead of the coarse ones while they load. Returns the tiles asked for (0 headless).
func prefetch_all() -> int:
	var list: Array = page.items()
	var order := range(list.size())
	order.erase(page.selected())
	order.push_front(page.selected())
	var n := 0
	for i in order:
		var v := LessonMap.view_of(LessonMap.spec(list[i]))
		if v.centre != null:
			n += map.prefetch(v.centre, _across(v))
	return n


## Frame `v` (LessonMap.view_of) on the map, which ends at the panel (so all of it is seen).
func frame(v: Dictionary) -> void:
	if v.centre == null:
		map.show_airport(v.selected, true)
		return
	map.frame_at(v.centre, _across(v))


## The width to frame `v` at: a runway start stays close enough for the runways and their idents.
static func _across(v: Dictionary) -> float:
	var across := float(v.across_nm)
	if (v.start as Dictionary).get("from", Vector2.INF) == Vector2.INF:
		across = minf(across, SetupMapAirport.CLOSE_NM * 0.95)
	return across


## Width of the map that is seen: it ends at the panel.
func visible_map_width() -> float:
	return map.size.x


func _pick_airport(icao: String) -> void:
	var i := LessonMap.first_at(page.items(), icao)
	if i >= 0:
		page._select(i)
		page.cards()[i].grab_focus()


## Focusing a card chooses it (Up / Down walk the list); Enter on a card starts it.
func _wire_cards() -> void:
	var cs: Array = page.cards()
	for i in cs.size():
		var c: Button = cs[i]
		c.focus_entered.connect(func():
			if page.selected() != i:
				page._select(i))
		c.gui_input.connect(func(e: InputEvent):
			if e is InputEventKey and e.pressed and not e.echo and e.keycode in [KEY_ENTER, KEY_KP_ENTER]:
				c.accept_event()
				on_primary())


func _narrow() -> bool:
	return size.x < NARROW_SCREEN


## Map behind; panel right; Main menu top left; start bar bottom left. Narrow: the panel takes the width above the bar.
func _layout() -> void:
	if size.x < 10.0:
		return
	var m := MARGIN
	var h := size.y - BOTTOM  # the map stops short of the attribution line, and everything sits on it
	map.position = Vector2.ZERO
	map.size = Vector2(size.x, h)
	back_btn.position = Vector2(m, m)
	map.scale_bar_pos = Vector2(m + 4.0, h - BAR_H - m - 16.0)
	title.visible = not _narrow() or size.y >= LOW_SCREEN
	prompt.visible = title.visible
	if _narrow():
		map.visible = false
		panel.position = Vector2(m, m + back_btn.get_combined_minimum_size().y + 8.0)
		panel.size = Vector2(size.x - 2.0 * m, h - panel.position.y - BAR_H - 2.0 * m)
		bar.position = Vector2(m, h - BAR_H - m)
		bar.size = Vector2(size.x - 2.0 * m, BAR_H)
	else:
		map.visible = true
		panel.position = Vector2(size.x - PANEL_W - m, m)
		panel.size = Vector2(PANEL_W, h - 2.0 * m)
		map.size = Vector2(panel.position.x - m * 0.5, h)  # it ends at the panel: what is framed is what is seen
		bar.position = Vector2(m, h - BAR_H - m)
		bar.size = Vector2(maxf(panel.position.x - 2.0 * m, 360.0), BAR_H)
	refresh.call_deferred()  # the visible part of the map changed: frame the start again


func go_back() -> void:
	back_pressed.emit()


func on_primary() -> void:
	primary_pressed.emit()


func _unhandled_key_input(e: InputEvent) -> void:
	if not is_visible_in_tree() or not e.pressed or e.echo:
		return
	if e.keycode in [KEY_ENTER, KEY_KP_ENTER] and e.ctrl_pressed:
		on_primary()
		get_viewport().set_input_as_handled()


# ---- the panel's text styles (the pages build with these) ---------------------------------------

## A small upper-case section label.
static func heading(text: String) -> Label:
	var l := Label.new()
	l.text = text.to_upper()
	ScenicTheme.use_font(l, "semibold", ScenicTheme.SIZE_LABEL)
	l.add_theme_color_override("font_color", ScenicTheme.FAINT)
	return l


static func note(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(160, 0)
	l.add_theme_font_size_override("font_size", ScenicTheme.SIZE_HINT)
	l.add_theme_color_override("font_color", ScenicTheme.DIM)
	return l


## A wrapped body label added to `parent`.
static func wrapped(parent: Control, text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(160, 0)
	l.add_theme_font_size_override("font_size", ScenicTheme.SIZE_BODY)
	parent.add_child(l)
	return l


static func rule() -> Control:
	var r := ColorRect.new()
	r.color = ScenicTheme.LINE
	r.custom_minimum_size = Vector2(0, 1)
	return r


static func chip(text: String) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1, 1, 1, 0.08)
	sb.border_color = Color(1, 1, 1, 0.12)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(999)
	sb.content_margin_left = 10.0
	sb.content_margin_right = 10.0
	sb.content_margin_top = 3.0
	sb.content_margin_bottom = 3.0
	p.add_theme_stylebox_override("panel", sb)
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", ScenicTheme.SIZE_HINT)
	p.add_child(l)
	return p
