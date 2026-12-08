class_name PilotTile
extends Button
## One tile of the "Who's flying?" row (ui/menu/pilots_page.gd): the pilot's coloured square with their initial, the name and a
## line under it ("38.2 h · 94 landings", "Last flown 8 Dec", "New pilot"); or the dashed "Add pilot" tile. A button: Enter or a click picks it. The focus
## ring is drawn round the square only (PilotFace), the name lights up when the tile has the focus.
##   var t := PilotTile.for_pilot(p)  /  PilotTile.add_tile()   then  t.set_scale_k(k)

const DESIGN := 168.0  # the square's side at scale 1

var pilot_id := ""  # "" for the Add tile
var face: PilotFace
var name_label: Label
var sub_label: Label
var _k := 1.0


static func for_pilot(p: Dictionary, manage := false) -> PilotTile:
	var t := PilotTile.new()
	t.pilot_id = str(p.id)
	t._build()
	var nm := str(p.name)
	t.name_label.text = nm
	t.sub_label.text = subtitle(p)
	t.face.set_look(nm.left(1).to_upper(), PilotStore.color_of(str(p.color)), false, "pencil" if manage else "")
	t.tooltip_text = nm if t.sub_label.text.strip_edges() == "" else "%s\n%s" % [nm, t.sub_label.text]  # the whole line, when a big UI scale trims it
	return t


## The line under the name: the logbook's totals ("38.2 h · 94 landings", read from the small totals cache, never from the logbook
## itself); a pilot with no logbook line yet says when they last flew, or "New pilot".
static func subtitle(p: Dictionary) -> String:
	var s := LogbookTotals.tile_text(Logbook.for_pilot(str(p.id)).totals())
	return s if s != "" else PilotStore.flown_text(p)


static func add_tile() -> PilotTile:
	var t := PilotTile.new()
	t._build()
	t.name_label.text = "Add pilot"
	t.sub_label.text = " "
	t.face.set_look("", Color.WHITE, true)
	return t


func _build() -> void:
	flat = true
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for s in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		add_theme_stylebox_override(s, StyleBoxEmpty.new())  # the ring is the face's
	var col := VBoxContainer.new()
	col.mouse_filter = MOUSE_FILTER_IGNORE
	col.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	col.alignment = BoxContainer.ALIGNMENT_BEGIN
	col.add_theme_constant_override("separation", 0)
	add_child(col)
	face = PilotFace.new()
	face.size_flags_horizontal = SIZE_SHRINK_CENTER
	col.add_child(face)
	name_label = _label(ScenicTheme.font("medium"))
	col.add_child(name_label)
	sub_label = _label(ScenicTheme.font("regular"))
	col.add_child(sub_label)
	focus_entered.connect(_refresh_state)
	focus_exited.connect(_refresh_state)
	mouse_entered.connect(_refresh_state)
	mouse_exited.connect(_refresh_state)
	set_scale_k(1.0)
	_refresh_state()


func _label(font: Font) -> Label:
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.mouse_filter = MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", font)
	return l


## The whole tile at scale `k` (1 = a 168-unit square at the design size).
func set_scale_k(k: float) -> void:
	_k = k
	var side := DESIGN * k
	face.side = side
	name_label.add_theme_font_size_override("font_size", maxi(int(20.0 * k), 10))
	sub_label.add_theme_font_size_override("font_size", maxi(int(13.0 * k), 9))
	name_label.custom_minimum_size.y = 34.0 * k  # 10 gap, then the 20-unit line
	sub_label.custom_minimum_size.y = 18.0 * k
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	custom_minimum_size = Vector2(side, side + (34.0 + 18.0) * k)


func _refresh_state() -> void:
	var lit := has_focus()
	face.set_ring(2 if lit else (1 if is_hovered() else 0))
	name_label.add_theme_color_override("font_color", ScenicTheme.TEXT if lit else ScenicTheme.DIM)
	sub_label.add_theme_color_override("font_color", ScenicTheme.DIM if lit else ScenicTheme.FAINT)


## Manage mode puts a pencil on the square.
func set_managing(on: bool) -> void:
	if pilot_id != "":
		face.badge = "pencil" if on else ""
		face.queue_redraw()
