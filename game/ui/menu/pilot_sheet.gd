class_name PilotSheet
extends Control
## The New pilot sheet, and the same sheet to edit a pilot (docs/USAGE.md "Pilots"): a dim backdrop and one centred card with a
## live badge (the initial in the chosen colour), the name field (focused), eight colour swatches, "Have you flown before?"
## (flown_question.gd), the note about what is kept for the pilot, and Cancel / Create pilot. Edit mode starts from the pilot's name and colour, says Save, and adds Delete pilot
## (never offered for the last pilot). Creating needs a name that is not empty, at most 16 characters and not taken (any case);
## the reason shows under the field. `first`: nobody exists yet, so there is no Cancel and Esc does nothing.
## Keys: Enter in the field creates / saves, Esc cancels, Tab and the arrow keys stay inside the card, nothing behind reacts.
##   var s := PilotSheet.new_pilot()  /  PilotSheet.edit_pilot(id)  /  PilotSheet.first_pilot();  add_child(s)
##   s.done(id) a pilot was created or saved, s.cancelled, s.delete_requested(id) (the owner asks "Delete?" and calls Pilots.delete)

signal done(id: String)
signal cancelled
signal delete_requested(id: String)
signal logbook_requested(id: String)  # edit mode: the Logbook button (the owner closes the sheet and opens the logbook)

const WIDTH := 560.0
const HINT := "Up to 16 characters. A nickname is fine."
const NOTE := "Your logbook, challenge scores, lesson progress, controls and saved flights are kept for this pilot on this computer. Nothing is sent anywhere."

var pilot_id := ""  # "" = a new pilot
var can_cancel := true
var selected := "blue"
var title_label: Label
var badge: PilotFace
var name_edit: LineEdit
var hint_label: Label
var swatches: Array[PilotSwatch] = []
var flown: FlownQuestion
var create_btn: Button
var cancel_btn: Button
var delete_btn: Button
var logbook_btn: Button  # edit mode: this pilot's logbook
var _panel: PanelContainer


static func new_pilot() -> PilotSheet:
	return PilotSheet.new()


static func first_pilot() -> PilotSheet:
	var s := PilotSheet.new()
	s.can_cancel = false
	return s


static func edit_pilot(id: String) -> PilotSheet:
	var s := PilotSheet.new()
	s.pilot_id = id
	return s


func _ready() -> void:
	name = "PilotSheet"
	var v := ConfirmCard.frame(self, WIDTH)
	v.add_theme_constant_override("separation", 22)
	var panel := v.get_parent() as PanelContainer
	var st := ConfirmCard.card_style()
	st.set_content_margin_all(32.0)
	panel.add_theme_stylebox_override("panel", st)
	_panel = panel  # placed by _fit in the sheet itself (a container would reset the scale a small window needs)
	var center := panel.get_parent()
	center.remove_child(panel)
	center.free()
	add_child(panel)
	resized.connect(_fit)
	panel.minimum_size_changed.connect(_fit)
	var editing := pilot_id != ""
	var p := Pilots.store.get_pilot(pilot_id)
	selected = str(p.get("color", Pilots.store.next_color()))
	var head := HBoxContainer.new()
	v.add_child(head)
	title_label = Label.new()
	title_label.text = "Edit pilot" if editing else "New pilot"
	title_label.size_flags_horizontal = SIZE_EXPAND_FILL
	title_label.add_theme_font_override("font", ScenicTheme.font("medium"))
	title_label.add_theme_font_size_override("font_size", 28)
	head.add_child(title_label)
	badge = PilotFace.new()
	badge.corner = 42.0
	badge.letter_size = 84.0
	badge.side = 56.0
	head.add_child(badge)
	var field := VBoxContainer.new()
	field.add_theme_constant_override("separation", 8)
	v.add_child(field)
	field.add_child(_caption("Name"))
	name_edit = _name_field(str(p.get("name", "")))
	field.add_child(name_edit)
	hint_label = Label.new()
	hint_label.add_theme_font_size_override("font_size", ScenicTheme.SIZE_HINT)
	field.add_child(hint_label)
	var colours := VBoxContainer.new()
	colours.add_theme_constant_override("separation", 12)
	v.add_child(colours)
	colours.add_child(_caption("Colour"))
	colours.add_child(_swatch_row())
	flown = FlownQuestion.new(_caption(FlownQuestion.TITLE), PilotFlown.suggested(Pilots.store, pilot_id))
	v.add_child(flown)
	v.add_child(_note())
	v.add_child(_buttons(editing))
	_ring()
	_show_hint("")
	_sync()
	Motion.appear(self, false)
	name_edit.grab_focus.call_deferred()
	_fit.call_deferred()


## Full size when the window has room (UI units), else scaled down about its centre to fit with a margin.
func _fit() -> void:
	var card := _panel.get_combined_minimum_size()
	var k := clampf(minf((size.x - 24.0) / card.x, (size.y - 24.0) / card.y), 0.4, 1.0) if size.x > 1.0 else 1.0
	_panel.size = card
	_panel.position = (size - card) * 0.5
	_panel.pivot_offset = card * 0.5
	_panel.scale = Vector2(k, k)


func _caption(text: String) -> Label:
	var l := Label.new()
	l.text = text.to_upper()
	l.add_theme_font_size_override("font_size", ScenicTheme.SIZE_LABEL)
	l.add_theme_color_override("font_color", ScenicTheme.FAINT)
	return l


func _name_field(text: String) -> LineEdit:
	var e := LineEdit.new()
	e.text = text
	e.max_length = PilotStore.MAX_NAME
	e.caret_column = text.length()
	e.select_all_on_focus = false
	e.add_theme_font_override("font", ScenicTheme.font("regular"))
	e.add_theme_font_size_override("font_size", 20)
	for state in ["normal", "focus"]:
		var s := StyleBoxFlat.new()
		s.bg_color = Color(1, 1, 1, 0.06)
		s.set_corner_radius_all(ScenicTheme.RADIUS_ROW)
		s.content_margin_left = 16.0
		s.content_margin_right = 16.0
		s.content_margin_top = 12.0
		s.content_margin_bottom = 12.0
		s.border_color = ScenicTheme.ACCENT if state == "focus" else Color(1, 1, 1, 0.22)
		s.set_border_width_all(2)
		e.add_theme_stylebox_override(state, s)
	e.text_changed.connect(_on_text)
	e.text_submitted.connect(func(_t): confirm())
	return e


func _swatch_row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	for entry in PilotStore.COLORS:
		var s := PilotSwatch.make(entry)
		s.pressed.connect(_choose.bind(s.key))
		row.add_child(s)
		swatches.append(s)
	return row


func _note() -> PanelContainer:
	var box := PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = Color(1, 1, 1, 0.06)
	s.set_corner_radius_all(ScenicTheme.RADIUS_ROW)
	s.content_margin_left = 16.0
	s.content_margin_right = 16.0
	s.content_margin_top = 12.0
	s.content_margin_bottom = 12.0
	box.add_theme_stylebox_override("panel", s)
	var l := Label.new()
	l.text = NOTE
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", 14)
	l.add_theme_color_override("font_color", ScenicTheme.DIM)
	box.add_child(l)
	return box


func _buttons(editing: bool) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	delete_btn = _pill("Delete pilot", false, ScenicTheme.BAD)
	delete_btn.visible = editing and Pilots.count() > 1  # the last pilot stays
	delete_btn.pressed.connect(func(): delete_requested.emit(pilot_id))
	row.add_child(delete_btn)
	logbook_btn = _pill("Logbook", false)
	logbook_btn.visible = editing
	logbook_btn.pressed.connect(func(): logbook_requested.emit(pilot_id))
	row.add_child(logbook_btn)
	var gap := Control.new()
	gap.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(gap)
	cancel_btn = _pill("Cancel", false)
	cancel_btn.visible = can_cancel
	cancel_btn.pressed.connect(func(): cancelled.emit())
	row.add_child(cancel_btn)
	create_btn = _pill("Save" if editing else "Create pilot", true)
	create_btn.pressed.connect(confirm)
	row.add_child(create_btn)
	return row


func _pill(text: String, primary: bool, tone := ScenicTheme.ACCENT) -> Button:
	var b := Button.new()
	b.text = text
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.custom_minimum_size = Vector2(0, 46)
	ScenicTheme.style_pill(b, primary, tone)
	b.add_theme_font_size_override("font_size", 17)
	if not primary and tone != ScenicTheme.ACCENT:
		for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			b.add_theme_color_override(k, tone)
	return b


## Tab and the arrows walk the name, the swatches, the answers and the buttons only.
func _ring() -> void:
	var ring: Array[Control] = [name_edit]
	for s in swatches:
		ring.append(s)
	for b in flown.buttons + [delete_btn, logbook_btn, cancel_btn, create_btn]:
		if b.visible:
			ring.append(b)
	for i in ring.size():
		var c := ring[i]
		var nxt := ring[(i + 1) % ring.size()]
		var prv := ring[(i - 1 + ring.size()) % ring.size()]
		c.focus_next = c.get_path_to(nxt)
		c.focus_previous = c.get_path_to(prv)
		c.focus_neighbor_right = c.get_path_to(nxt)
		c.focus_neighbor_left = c.get_path_to(prv)
		c.focus_neighbor_bottom = c.get_path_to(nxt)
		c.focus_neighbor_top = c.get_path_to(prv)


func _choose(key: String) -> void:
	selected = key
	_sync()


func _on_text(_t: String) -> void:
	_show_hint("")
	_sync()


## The badge and the swatches follow the name and the colour.
func _sync() -> void:
	var n := PilotStore.clean(name_edit.text)
	badge.set_look(n.left(1).to_upper() if n != "" else "?", PilotStore.color_of(selected))
	for s in swatches:
		s.chosen = s.key == selected


func _show_hint(problem: String) -> void:
	hint_label.text = problem if problem != "" else HINT
	hint_label.add_theme_color_override("font_color", ScenicTheme.BAD if problem != "" else ScenicTheme.FAINT)


## Create (or save) the pilot; a name that cannot be used is explained under the field and nothing changes.
func confirm() -> void:
	var problem := Pilots.store.name_problem(name_edit.text, pilot_id)
	if problem == "" and pilot_id == "" and not Pilots.store.can_add():
		problem = "There can be %d pilots at most." % PilotStore.MAX_PILOTS
	if problem != "":
		_show_hint(problem)
		name_edit.grab_focus()
		return
	if pilot_id == "":
		var r := Pilots.create(name_edit.text, selected, flown.value)
		if not r.ok:
			_show_hint(str(r.error))
			return
		done.emit(str(r.id))
		return
	var err := Pilots.rename(pilot_id, name_edit.text)
	if err != "":
		_show_hint(err)
		return
	Pilots.recolor(pilot_id, selected)
	Pilots.set_flown(pilot_id, flown.value)
	done.emit(pilot_id)


func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_ESCAPE and is_visible_in_tree() and can_cancel:
		get_viewport().set_input_as_handled()
		cancelled.emit()


func _unhandled_key_input(_e: InputEvent) -> void:
	if is_visible_in_tree():
		get_viewport().set_input_as_handled()
