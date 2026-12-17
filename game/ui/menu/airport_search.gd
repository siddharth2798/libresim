class_name AirportSearch
extends LineEdit
## Airport picker that reads as a drop-down field (AirportFieldLook): a bordered box showing the chosen airport as an
## ICAO badge, its name and city, and a chevron that turns over while the list is open. A click anywhere on it opens the
## whole list (a PopupPanel holding an ItemList, the chosen row ticked, a hint line under it); typing an ICAO code, a name
## or a city filters it on every keystroke; Up / Down move, Enter picks, Esc closes and puts the chosen airport back, a
## click on a row picks too. The popup is `unfocusable` so the keys keep going to this box while the list is open.
## Items: [{id, ident, name, city, text, note, short}] (AirportData.search_items). `picked(id)` is the only output; the
## owner decides what a pick does and calls set_current() to show the result. An airport whose scenery is not installed has
## the download symbol at its right (RegionMark), in the list and in the box; pressing it in the box asks for the scenery.

signal picked(id: String)

const MAX_ROWS := 9
const TICK := "  ✓"

var items: Array = []  # all entries
var shown: Array = []  # the entries of the list now (filter(items, text))
var current := ""  # the id shown in the box when it is not being edited
var hint: Label  # under the list: how many airports (and, with map_hint, that the map picks too)
var map_hint := false  # a click on the map beside this box picks an airport as well (the Where tab)
var _popup: PopupPanel
var _list: ItemList
var _active := 0
var _picking := false


func _init() -> void:
	placeholder_text = "Type a code, name or city"
	clear_button_enabled = false
	select_all_on_focus = true
	custom_minimum_size.y = AirportFieldLook.HEIGHT
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_list = ItemList.new()
	_list.focus_mode = Control.FOCUS_NONE
	_list.same_column_width = true
	_list.item_clicked.connect(func(i, _p, b):
		if b == MOUSE_BUTTON_LEFT:
			_pick(i))
	_popup = PopupPanel.new()
	_popup.unfocusable = true
	var col := VBoxContainer.new()
	col.add_child(_list)
	hint = Label.new()
	hint.add_theme_color_override("font_color", MenuTheme.DIM)
	hint.add_theme_font_size_override("font_size", 12)
	col.add_child(hint)
	_popup.add_child(col)
	_popup.popup_hide.connect(_on_hidden)
	_list.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	text_changed.connect(_on_text)
	gui_input.connect(_on_gui_input)  # (the signal comes before the LineEdit's own key handling, so accept_event() wins)
	focus_exited.connect(_close)
	focus_entered.connect(_restyle)
	focus_exited.connect(_restyle)
	add_child(_popup)
	_list.draw.connect(func(): RegionMark.draw_rows(_list, shown.map(func(e): return e.id)))
	_restyle()


func _ready() -> void:
	Scenery.changed.connect(_on_scenery)
	Scenery.progressed.connect(_on_scenery)


func _on_scenery() -> void:
	queue_redraw()
	if _popup.visible:
		_list.queue_redraw()


## Being typed in: the box shows the query (plain text) instead of the badge and name.
func is_typing() -> bool:
	return has_focus() and text != _label_of(current)


func _restyle() -> void:
	var edit := is_typing() or _entry().is_empty()  # nothing chosen yet: plain text and the placeholder, no badge
	AirportFieldLook.apply(self, _popup.visible, edit)
	for k in ["caret_color", "selection_color", "font_selected_color"]:  # hidden while the badge shows (the text under it is see-through)
		if edit:
			remove_theme_color_override(k)
		else:
			add_theme_color_override(k, Color(0, 0, 0, 0))
	queue_redraw()


func _draw() -> void:
	var e := _entry()
	AirportFieldLook.draw(self, e, _short_name(str(e.get("name", current))), _popup.visible, is_typing())


## The chosen airport's item ({} if none or not in the list).
func _entry() -> Dictionary:
	for it in items:
		if it.id == current:
			return it
	return {}


func set_items(list: Array) -> void:
	items = list
	if _popup.visible:
		_refill()
	queue_redraw()


## Shows airport `id` in the box (not an edit: the list is not opened and nothing is picked).
func set_current(id: String) -> void:
	current = id
	if not has_focus() or not _popup.visible:
		_restore_text()
	_restyle()


func is_open() -> bool:
	return _popup.visible


## Entries that match `q` (ICAO, name or city, case-insensitive, every word of the query must match somewhere):
## ICAO starts with the query first, then ICAO contains, then the rest; original order inside a group.
static func filter(list: Array, q: String) -> Array:
	var words := q.strip_edges().to_lower().split(" ", false)
	if words.is_empty():
		return list.duplicate()
	var keyed := []
	for i in list.size():
		var e: Dictionary = list[i]
		var ident := str(e.ident).to_lower()
		var hay := "%s %s %s" % [ident, str(e.name).to_lower(), str(e.get("city", "")).to_lower()]
		var ok := true
		for w in words:
			ok = ok and w in hay
		if not ok:
			continue
		var rank := 2
		if ident.begins_with(words[0]):
			rank = 0
		elif words[0] in ident:
			rank = 1
		keyed.append([rank, i])
	keyed.sort_custom(func(a, b): return a[1] < b[1] if a[0] == b[0] else a[0] < b[0])
	return keyed.map(func(k): return list[k[1]])


func _on_text(t: String) -> void:
	if _picking:
		return
	_active = 0
	_open()
	_restyle()


## Opens (or refreshes) the list for the text now in the box.
func _open() -> void:
	_refill()
	if _popup.visible or not is_inside_tree():
		return
	var r := get_global_rect()
	_popup.popup_on_parent(Rect2i(Vector2i(r.position + Vector2(0, r.size.y + 4)), _fit()))
	_restyle()


func _refill() -> void:
	var q := text
	if not items.is_empty() and q == _label_of(current):
		q = ""  # the box shows the chosen airport: opening it lists them all
	shown = filter(items, q)
	_list.clear()
	hint.text = "%d airports in the region.%s" % [items.size(), " Or click one on the map." if map_hint else ""]
	for e in shown:
		var lacks := RegionMark.lacks(str(e.id))
		var t := str(e.text) + (TICK if e.id == current else "")
		if lacks != "":  # the symbol is drawn over the row's right end: the name stops before it
			t = AirportFieldLook.fit(_list.get_theme_font("font"), t, _list.get_theme_font_size("font_size"), _width() - RegionMark.W - 48.0)
		var i := _list.add_item(t)
		_list.set_item_tooltip(i, "%s%s%s" % [str(e.get("note", "")), "  ·  too short for this aircraft" if e.get("short", false) else "", "\n" + RegionMark.tip(lacks) if lacks != "" else ""])
		if e.get("short", false):
			_list.set_item_custom_fg_color(i, MenuTheme.FAINT)
	if shown.is_empty():
		_list.add_item("No airport matches “%s”." % text)
		_list.set_item_disabled(0, true)
	_active = clampi(_active, 0, maxi(shown.size() - 1, 0))
	if not shown.is_empty():
		_list.select(_active)
		_list.ensure_current_is_visible()
	if _popup.visible:
		_popup.size = _fit()


## Sizes the list for the rows now in it (at most MAX_ROWS, then it scrolls) and returns the popup's size.
func _fit() -> Vector2i:
	var rows := clampi(_list.item_count, 1, MAX_ROWS)
	var marks := items.any(func(e): return RegionMark.lacks(str(e.id)) != "")
	_list.remove_theme_constant_override("v_separation")
	if marks:  # a symbol with its size needs a higher row
		_list.add_theme_constant_override("v_separation", 18)
	var row_h := _list.get_theme_font("font").get_height(_list.get_theme_font_size("font_size")) + (0.0 if marks else 8.0) + _list.get_theme_constant("v_separation")
	var w := _width()
	_list.custom_minimum_size = Vector2(w - 10.0, rows * row_h + 8.0)
	var hint_h := hint.get_combined_minimum_size().y + 4.0
	return Vector2i(int(w), int(_list.custom_minimum_size.y + hint_h) + 10)


## The list is at least as wide as the box, 560 px where the window has the room.
func _width() -> float:
	if not is_inside_tree():
		return 560.0
	var r := get_global_rect()
	var room := get_viewport().get_visible_rect().size.x - r.position.x - 8.0
	return minf(maxf(r.size.x, 560.0), maxf(room, r.size.x))


func _on_gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		var gate := SceneryGate.near(self) if not is_typing() and RegionMark.lacks(current) != "" and AirportFieldLook.mark_rect(self).has_point(e.position) else null
		if gate != null:  # the download symbol
			_close()
			gate.get_for_airport(current)
			accept_event()
		elif not _popup.visible:
			_active = 0
			_open()  # a click anywhere on the field opens the whole list
		elif not is_typing():
			_close()  # a second click on the closed-up field (nothing typed) folds it again, like a drop-down
			_restore_text()
		return
	if not (e is InputEventKey) or not e.pressed:
		return
	match e.keycode:
		KEY_DOWN, KEY_UP:
			if not _popup.visible:
				_open()
			elif not shown.is_empty():
				_active = posmod(_active + (1 if e.keycode == KEY_DOWN else -1), shown.size())
				_list.select(_active)
				_list.ensure_current_is_visible()
			accept_event()
		KEY_ENTER, KEY_KP_ENTER:
			if _popup.visible and not shown.is_empty():
				_pick(_active)
			accept_event()
		KEY_ESCAPE:
			if _popup.visible:
				_close()
				_restore_text()
				accept_event()  # the first Esc only closes the list; the next one leaves the page


func _pick(i: int) -> void:
	if i < 0 or i >= shown.size():
		return
	var id := str(shown[i].id)
	_picking = true
	current = id
	_close()
	_restore_text()
	_picking = false
	picked.emit(id)
	release_focus()


func _close() -> void:
	if _popup.visible:
		_popup.hide()


func _on_hidden() -> void:
	if not has_focus():
		_restore_text()
	_restyle()


func _label_of(id: String) -> String:
	for e in items:
		if e.id == id:
			return "%s · %s" % [str(e.ident), _short_name(str(e.name))]
	return id


## "Chhatrapati Shivaji Maharaj International Airport" -> "Chhatrapati Shivaji Maharaj International".
static func _short_name(n: String) -> String:
	for suffix in [" Airport", " Aerodrome"]:
		if n.ends_with(suffix):
			return n.trim_suffix(suffix)
	return n


func _restore_text() -> void:
	var t := _label_of(current)
	if text != t:
		text = t
		caret_column = 0
	_restyle()
