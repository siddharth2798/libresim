class_name LogbookPage
extends HBoxContainer
## The Logbook sheet on the start screen (docs/USAGE.md "Logbook"), opened from the pilot chip's neighbour on Home and from the pilot's
## edit sheet: the pilot's name and totals (flight time, flights, landings, crashed, abandoned, by aircraft), then a paper-logbook table,
## newest first, PER_PAGE flights a page with Newer / Older (PageUp / PageDown too). Reads the totals cache and ONE page of the
## logbook file (core/logbook.gd reads backward), never the whole file. A pilot with no flight sees a short note instead.
## Look: the other sheets' (SheetFrame glass panel, MenuTheme); the outcome word is coloured green / coral / amber but is always a word.
## `pilot_id` "" = the current pilot; `store` is a test's own Logbook.

const PER_PAGE := 8
const COMPACT_W := 800.0  # narrower than this (UI units): the compact table
const ROW_H := 30.0

var pilot_id := ""
var store: Logbook
var page := 0
var pages := 1
var totals := {}
var entries: Array = []
var older_btn: Button
var newer_btn: Button
var rows: Array[Control] = []
var empty_box: PanelContainer
var stat_values: Dictionary = {}  # key -> Label
var _col: VBoxContainer
var _who: Label
var _dot: Panel
var _stats: HFlowContainer
var _notes: Label
var _table: VBoxContainer
var _pager: HBoxContainer
var _range: Label
var _compact := false


func _ready() -> void:
	size_flags_horizontal = SIZE_EXPAND_FILL
	_col = VBoxContainer.new()
	_col.size_flags_horizontal = SIZE_EXPAND_FILL
	_col.add_theme_constant_override("separation", 10)
	add_child(_col)
	_build_header()
	_build_empty()
	_build_pager()  # above the table: the focus starts on it and the panel must not scroll the totals away
	_table = VBoxContainer.new()
	_table.add_theme_constant_override("separation", 2)
	_col.add_child(_table)
	resized.connect(_on_resized)
	visibility_changed.connect(_when_shown)
	refresh()
	_focus_first.call_deferred()


func _when_shown() -> void:
	if is_visible_in_tree():
		refresh()
		_focus_first.call_deferred()


func _on_resized() -> void:
	var c := size.x < COMPACT_W
	if c != _compact:
		_compact = c
		_build_table()


func _book() -> Logbook:
	if store != null:
		return store
	return Logbook.for_pilot(pilot_id) if pilot_id != "" else Logbook.new()


## Read the totals and the page again (the page keeps its number unless it is gone).
func refresh() -> void:
	var lb := _book()
	totals = lb.totals_checked()
	var n := int(totals.get("n", 0))
	pages = maxi(ceili(n / float(PER_PAGE)), 1)
	page = clampi(page, 0, pages - 1)
	entries = lb.read_page(page * PER_PAGE, PER_PAGE) if n > 0 else []
	_compact = size.x > 1.0 and size.x < COMPACT_W
	_fill_header()
	_build_table()
	_sync_pager()


# ---- the header: who, and the totals ----------------------------------------------------------------

func _build_header() -> void:
	_stats = HFlowContainer.new()  # the pilot, then the totals, on one line (they wrap in a narrow window)
	_stats.add_theme_constant_override("h_separation", 30)
	_stats.add_theme_constant_override("v_separation", 8)
	_col.add_child(_stats)
	var who := HBoxContainer.new()
	who.add_theme_constant_override("separation", 10)
	who.custom_minimum_size = Vector2(190, 0)
	_stats.add_child(who)
	_dot = Panel.new()
	_dot.custom_minimum_size = Vector2(16, 16)
	_dot.size_flags_vertical = SIZE_SHRINK_CENTER
	who.add_child(_dot)
	_who = Label.new()
	MenuTheme.use_font(_who, "semibold", MenuTheme.SIZE_TITLE)
	who.add_child(_who)
	for s in [["air", "Flight time"], ["n", "Flights"], ["ld", "Landings"], ["crashed", "Crashed"], ["abandoned", "Abandoned"]]:
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 0)
		var num := Label.new()
		MenuTheme.use_font(num, "semibold", 24)
		v.add_child(num)
		var cap := Label.new()
		cap.text = str(s[1]).to_upper()
		MenuTheme.use_font(cap, "regular", MenuTheme.SIZE_SEC)
		cap.add_theme_color_override("font_color", MenuTheme.DIM)
		v.add_child(cap)
		_stats.add_child(v)
		stat_values[s[0]] = num
	_notes = MenuTheme.note("")
	_col.add_child(_notes)


func _fill_header() -> void:
	var p: Dictionary = Pilots.store.get_pilot(pilot_id if pilot_id != "" else Pilots.current_id())
	_who.text = str(p.get("name", "Pilot"))
	var dot := StyleBoxFlat.new()
	dot.bg_color = PilotStore.color_of(str(p.get("color", "")))
	dot.set_corner_radius_all(8)
	_dot.add_theme_stylebox_override("panel", dot)
	var any := int(totals.get("n", 0)) > 0
	for v in stat_values.values():  # the totals (the pilot stays)
		v.get_parent().visible = any
	_notes.visible = any
	empty_box.visible = not any
	if not any:
		return
	stat_values.air.text = LogbookTotals.hours_text(float(totals.get("air", 0)))
	stat_values.n.text = str(int(totals.n))
	stat_values.ld.text = str(int(totals.ld))
	stat_values.crashed.text = str(int(totals.crashed))
	stat_values.abandoned.text = str(int(totals.abandoned))
	var by: Array[String] = []
	for id in totals.ac:
		var a: Dictionary = totals.ac[id]
		by.append("%s  %s, %s" % [LogbookRows.aircraft_name(str(id)), LogbookTotals.hours_text(float(a.air)), LogbookTotals.plural(int(a.ld), "landing")])
	by.append("On the clock %s" % LogbookTotals.hours_text(float(totals.get("tot", 0))))
	if int(totals.get("soft", -1)) >= 0:
		by.append("Softest landing %d fpm" % int(totals.soft))
	_notes.text = "   ·   ".join(by)


func _build_empty() -> void:
	empty_box = PanelContainer.new()
	empty_box.add_theme_stylebox_override("panel", PageStyles.inset())
	_col.add_child(empty_box)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	empty_box.add_child(v)
	var t := Label.new()
	t.text = "No flights in the logbook yet"
	MenuTheme.use_font(t, "semibold", 22)
	v.add_child(t)
	v.add_child(MenuTheme.note("Every flight is written here when it ends: Landed, Crashed or Abandoned, with the time in the air and the landings. A session that lasts under a minute and goes nowhere is not kept."))
	v.add_child(MenuTheme.note("The logbook stays on this computer, for this pilot only. Nothing is sent anywhere."))


# ---- the table --------------------------------------------------------------------------------------

func _build_table() -> void:
	for r in rows:
		_table.remove_child(r)
		r.free()
	rows.clear()
	if entries.is_empty():
		return
	rows.append(_row(LogbookRows.HEADS_COMPACT if _compact else LogbookRows.HEADS, null, -1))
	for i in entries.size():
		rows.append(_row(LogbookRows.cells(entries[i], not _compact), entries[i], i))
	for r in rows:
		_table.add_child(r)


## One row (a header when `e` is null): the fixed-width cells, then Notes taking what is left.
func _row(cells: Array, e: Variant, i: int) -> PanelContainer:
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(0, ROW_H)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1, 1, 1, 0.05) if i % 2 == 0 and e != null else Color(0, 0, 0, 0)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 10.0 if not _compact else 6.0
	sb.content_margin_right = sb.content_margin_left
	if e == null:
		sb.border_color = MenuTheme.LINE
		sb.border_width_bottom = 1
	p.add_theme_stylebox_override("panel", sb)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8 if _compact else 12)
	p.add_child(h)
	var widths: Array = LogbookRows.WIDTHS_COMPACT if _compact else LogbookRows.WIDTHS_WIDE
	for c in cells.size():
		var l := Label.new()
		l.text = str(cells[c])
		l.clip_text = true
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		if c < widths.size():
			l.custom_minimum_size.x = widths[c]
		else:
			l.size_flags_horizontal = SIZE_EXPAND_FILL
			l.custom_minimum_size.x = 60.0
		_style_cell(l, c, e, str(cells[c]))
		h.add_child(l)
	if e != null:
		p.tooltip_text = LogbookRows.tooltip(e)
	return p


func _style_cell(l: Label, c: int, e: Variant, text: String) -> void:
	var size_px := 13 if _compact else MenuTheme.SIZE_BODY
	if e == null:  # the heading line
		MenuTheme.use_font(l, "semibold", MenuTheme.SIZE_SEC)
		l.add_theme_color_override("font_color", MenuTheme.DIM)
		return
	MenuTheme.use_font(l, "semibold" if c == 5 else "regular", size_px)
	if c == 5:
		l.add_theme_color_override("font_color", LogbookRows.outcome_color(text))
	elif c == 6:
		l.add_theme_color_override("font_color", MenuTheme.DIM)


# ---- paging -----------------------------------------------------------------------------------------

func _build_pager() -> void:
	_pager = HBoxContainer.new()
	_pager.add_theme_constant_override("separation", 10)
	_col.add_child(_pager)
	_range = Label.new()
	_range.size_flags_horizontal = SIZE_EXPAND_FILL
	_range.add_theme_color_override("font_color", MenuTheme.DIM)
	_pager.add_child(_range)
	newer_btn = _pager_button("◀  Newer")
	newer_btn.pressed.connect(go_to.bind(-1))
	older_btn = _pager_button("Older  ▶")
	older_btn.pressed.connect(go_to.bind(1))


func _pager_button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(120, 40)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_pager.add_child(b)
	return b


## One page newer (-1) or older (+1), if there is one; the focus stays on a button that still works.
func go_to(step: int) -> void:
	var np := clampi(page + step, 0, pages - 1)
	if np == page:
		return
	page = np
	refresh()
	if not (older_btn if step > 0 else newer_btn).disabled:
		return
	_focus_first()


func _sync_pager() -> void:
	_pager.visible = not entries.is_empty()
	_range.text = LogbookRows.range_text(page, PER_PAGE, int(totals.get("n", 0)))
	for b in [[newer_btn, page > 0], [older_btn, page < pages - 1]]:
		b[0].disabled = not b[1]
		b[0].focus_mode = Control.FOCUS_ALL if b[1] else Control.FOCUS_NONE
	older_btn.focus_neighbor_left = older_btn.get_path_to(newer_btn if page > 0 else older_btn)
	newer_btn.focus_neighbor_right = newer_btn.get_path_to(older_btn if page < pages - 1 else newer_btn)
	for b in [older_btn, newer_btn]:
		b.focus_neighbor_top = b.get_path_to(b)


## The focus starts on Older (the way through the book), else Newer, else the sheet's Back link.
func _focus_first() -> void:
	if not is_visible_in_tree():
		return
	for b in [older_btn, newer_btn]:
		if not b.disabled and _pager.visible:
			b.grab_focus()
			return
	var n := get_parent()
	while n != null and not n is SheetFrame:
		n = n.get_parent()
	if n != null:
		(n as SheetFrame).back_btn.grab_focus()


func _unhandled_key_input(e: InputEvent) -> void:
	if not is_visible_in_tree() or not e.pressed or e.echo or not e is InputEventKey:
		return
	if e.keycode == KEY_PAGEDOWN or e.keycode == KEY_PAGEUP:
		go_to(1 if e.keycode == KEY_PAGEDOWN else -1)
		get_viewport().set_input_as_handled()
