class_name PilotsPage
extends VBoxContainer
## "Who's flying?": the first screen of a launch once there is at least one pilot (docs/USAGE.md "Pilots"). A row of tiles, one
## per pilot (at most PilotStore.MAX_PILOTS) and a dashed "Add pilot" tile; the pill "Fly as <name> ▶" and a hint line below.
## Left / Right choose, Enter (or a click on a tile, or the pill) flies as that pilot; M (or the Manage pilots link) switches to
## manage mode, where a tile opens the edit sheet (rename, recolour, delete) instead. Esc leaves manage mode. The tile of the
## pilot who flew last has the focus on entry. The row follows the room it has (scale_for), down to a 640 x 360-unit window
## (200 % UI scale). Data: Pilots (core/pilots.gd); this page never writes it, start_screen.gd reacts to the signals.

signal picked(id: String)  # fly as this pilot
signal add_requested  # the Add pilot tile
signal edit_requested(id: String)  # manage mode: a tile
signal back_requested  # Esc outside manage mode

const MARGIN_X := 56.0  # the start screen's side margins
const MIN_K := 0.35
const MAX_K := 1.4
const ROW_UNITS := 5.0 * 168.0 + 4.0 * 32.0  # five tiles and their gaps at scale 1: the widest row (four pilots and Add, or five)
const CONTENT_UNITS := 540.0 # heading to the Manage link, top to bottom, at scale 1
const CHROME_UNITS := 28.0 + 64.0 + ScenicTheme.ATTRIBUTION_BAND + 28.0  # margins, the top bar and the credit line around the page
const HINT := "←  →  choose   ·   Enter to fly   ·   M manage pilots"
const HINT_MANAGE := "←  →  choose   ·   Enter to edit   ·   Esc when done"

var managing := false
var tiles: Array[PilotTile] = []
var add_btn: PilotTile
var fly_btn: Button
var manage_btn: Button
var title: Label
var sub: Label
var _row: HBoxContainer
var _hint: Label
var _gaps: Array[Control] = []
var _sel := ""  # the pilot "Fly as" names: the last tile that had the focus


func _ready() -> void:
	size_flags_horizontal = SIZE_EXPAND_FILL
	size_flags_vertical = SIZE_EXPAND_FILL
	alignment = BoxContainer.ALIGNMENT_CENTER
	add_theme_constant_override("separation", 0)
	title = _centred(ScenicTheme.font("medium"), ScenicTheme.TEXT)
	sub = _centred(ScenicTheme.font("regular"), ScenicTheme.DIM)
	_gaps.append(_gap())
	var center := CenterContainer.new()
	add_child(center)
	_row = HBoxContainer.new()
	center.add_child(_row)
	_gaps.append(_gap())
	var pill_box := CenterContainer.new()
	add_child(pill_box)
	fly_btn = Button.new()
	fly_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	ScenicTheme.style_pill(fly_btn, true)
	fly_btn.pressed.connect(_on_fly)
	pill_box.add_child(fly_btn)
	_gaps.append(_gap())
	_hint = _centred(ScenicTheme.font("regular"), ScenicTheme.FAINT)
	var link_box := CenterContainer.new()
	add_child(link_box)
	manage_btn = HomeScrim.top_link("Manage pilots")
	manage_btn.pressed.connect(func(): set_managing(not managing, true))
	link_box.add_child(manage_btn)
	get_viewport().size_changed.connect(_apply_scale)
	Pilots.changed.connect(refresh)
	refresh()


func _centred(font: Font, col: Color) -> Label:
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", font)
	l.add_theme_color_override("font_color", col)
	add_child(l)
	return l


func _gap() -> Control:
	var c := Control.new()
	add_child(c)
	return c


## Build the row again from the pilot list (also after the list changed).
func refresh() -> void:
	for t in tiles:  # queue_free: this runs from a tile's own `pressed` (pick -> Pilots.changed)
		_row.remove_child(t)
		t.queue_free()
	tiles.clear()
	if add_btn != null:
		_row.remove_child(add_btn)
		add_btn.queue_free()
	for p in Pilots.store.pilots:
		var t := PilotTile.for_pilot(p, managing)
		t.pressed.connect(_on_tile.bind(t))
		t.focus_entered.connect(_select.bind(t.pilot_id))
		_row.add_child(t)
		tiles.append(t)
	add_btn = PilotTile.add_tile()
	add_btn.pressed.connect(func(): add_requested.emit())
	add_btn.visible = Pilots.store.can_add() and not managing
	_row.add_child(add_btn)
	if Pilots.store.find(_sel) < 0:
		_sel = Pilots.current_id()
	_texts()
	_links()
	_apply_scale()


func _texts() -> void:
	title.text = "Manage pilots" if managing else "Who's flying?"
	sub.text = "Pick a pilot to rename, recolour or delete." if managing else "Your logbook, scores and controls follow your pilot."
	var p := Pilots.store.get_pilot(_sel)
	var any := not p.is_empty()
	fly_btn.text = "Done" if managing else ("Fly as %s  ▶" % p.name if any else "")
	fly_btn.visible = any  # nobody yet: only the Add tile (and the New pilot sheet over it)
	manage_btn.visible = any and not managing  # Done leaves manage mode
	_hint.visible = any
	_hint.text = HINT_MANAGE if managing else HINT


func _select(id: String) -> void:
	_sel = id
	_texts()


func _on_tile(t: PilotTile) -> void:
	if managing:
		edit_requested.emit(t.pilot_id)
	else:
		picked.emit(t.pilot_id)


func _on_fly() -> void:
	if managing:
		set_managing(false, true)
	elif _sel != "":
		picked.emit(_sel)


## Manage mode on or off; `keep_focus` puts the focus back on the tile that was chosen.
func set_managing(on: bool, refocus := false) -> void:
	if on == managing or Pilots.store.pilots.is_empty():
		return
	managing = on
	for t in tiles:
		t.set_managing(on)
	add_btn.visible = Pilots.store.can_add() and not on
	_texts()
	_links()
	_apply_scale()
	if refocus:
		focus_pilot(_sel)


## The focus goes to a pilot's tile (the Add tile when there is none).
func focus_pilot(id: String) -> void:
	for t in tiles:
		if t.pilot_id == id:
			t.grab_focus()
			return
	(tiles[0] if not tiles.is_empty() else add_btn).grab_focus()


## Called each time the page is shown: the tile of the pilot who flew last has the focus.
func enter() -> void:
	managing = false
	_sel = Pilots.current_id()
	refresh()
	focus_pilot(_sel)


## Esc: leaves manage mode, else asks to go back (start_screen: only once a pilot was picked this launch).
func go_back() -> void:
	if managing:
		set_managing(false, true)
	else:
		back_requested.emit()


## Left / Right along the row, Down to the pill and the link, Up back to the chosen tile; Tab walks the same order.
func _links() -> void:
	var row: Array[Control] = []
	for t in tiles:
		row.append(t)
	if add_btn.visible:
		row.append(add_btn)
	for i in row.size():
		var c := row[i]
		c.focus_neighbor_left = c.get_path_to(row[maxi(i - 1, 0)])
		c.focus_neighbor_right = c.get_path_to(row[mini(i + 1, row.size() - 1)])
		c.focus_neighbor_top = c.get_path_to(c)
		c.focus_neighbor_bottom = c.get_path_to(fly_btn if fly_btn.visible else c)
	fly_btn.focus_neighbor_top = fly_btn.get_path_to(row[0])
	fly_btn.focus_neighbor_bottom = fly_btn.get_path_to(manage_btn if manage_btn.visible else fly_btn)
	fly_btn.focus_neighbor_left = fly_btn.get_path_to(fly_btn)
	fly_btn.focus_neighbor_right = fly_btn.get_path_to(fly_btn)
	manage_btn.focus_neighbor_top = manage_btn.get_path_to(fly_btn)
	manage_btn.focus_neighbor_bottom = manage_btn.get_path_to(manage_btn)


## The row follows the room it has, in UI units: 1.0 at 1280 x 720, smaller when a large UI scale or a small window leaves less.
func _apply_scale() -> void:
	var k := scale_for(get_viewport_rect().size)
	_row.add_theme_constant_override("separation", int(32.0 * k))
	for t in tiles:
		t.set_scale_k(k)
	add_btn.set_scale_k(k)
	title.add_theme_font_size_override("font_size", maxi(int(44.0 * k), 16))
	sub.add_theme_font_size_override("font_size", maxi(int(16.0 * k), 10))
	_hint.add_theme_font_size_override("font_size", maxi(int(13.0 * k), 9))
	fly_btn.add_theme_font_size_override("font_size", maxi(int(17.0 * k), 11))
	fly_btn.custom_minimum_size = Vector2(0, 48.0 * k)
	manage_btn.add_theme_font_size_override("font_size", maxi(int(15.0 * k), 10))
	manage_btn.custom_minimum_size = Vector2(0, 36.0 * k)
	_gaps[0].custom_minimum_size.y = 40.0 * k
	_gaps[1].custom_minimum_size.y = 36.0 * k
	_gaps[2].custom_minimum_size.y = 14.0 * k


## The scale for a viewport of this many UI units: the height sets it (720 = 1.0, and the page's own height less the chrome around
## it), the width caps it so the widest row fits.
static func scale_for(units: Vector2) -> float:
	return clampf(minf(minf(units.y / 720.0, (units.y - CHROME_UNITS) / CONTENT_UNITS), (units.x - 2.0 * MARGIN_X) / ROW_UNITS), MIN_K, MAX_K)


func _unhandled_key_input(e: InputEvent) -> void:
	if not is_visible_in_tree() or not e.pressed or e.echo or e.ctrl_pressed or e.alt_pressed or e.meta_pressed:
		return
	if e.keycode == KEY_M and not (get_viewport().gui_get_focus_owner() is LineEdit):
		set_managing(not managing, true)
		get_viewport().set_input_as_handled()
