class_name IdeaCard
extends PanelContainer
## "New idea": a lesson step's "idea" {title, text}, shown before the step while the flight is held (lesson_guide.gd), with the
## dial it is about, live. Got it (or Enter) goes on. The button takes no focus: the arrow keys belong to the aircraft.

signal got_it

const WIDTH := 560.0

var title: Label
var text: Label
var btn: Button
var dial: DialView


func _init(idea: Dictionary, view: DialView) -> void:
	dial = view
	mouse_filter = MOUSE_FILTER_STOP
	var s := ConfirmCard.card_style()
	s.content_margin_top = 22.0
	add_theme_stylebox_override("panel", s)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 22)
	add_child(row)
	dial.size_flags_vertical = SIZE_SHRINK_CENTER
	row.add_child(dial)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 8)
	row.add_child(v)
	title = ResultCard.headline(str(idea.title), 28)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(title)
	text = Label.new()
	text.text = str(idea.text)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ScenicTheme.use_font(text, "regular", 18)
	v.add_child(text)
	btn = Button.new()
	btn.text = "Got it  (Enter)"
	btn.focus_mode = FOCUS_NONE
	btn.size_flags_horizontal = SIZE_SHRINK_BEGIN
	btn.custom_minimum_size = Vector2(150, 46)
	btn.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	btn.add_theme_font_size_override("font_size", 17)
	ScenicTheme.style_pill(btn, true)
	btn.pressed.connect(func(): got_it.emit())
	v.add_child(btn)


func show_dials(look: String) -> void:
	dial.show_items([look], 170.0)


## Centred in the window, never wider than it.
func place(vs: Vector2) -> void:
	dial.set_height(clampf(vs.y * 0.3, 110.0, 190.0))
	custom_minimum_size.x = minf(WIDTH + dial.custom_minimum_size.x * 0.5, vs.x - 32.0)
	size = get_combined_minimum_size()
	position = ((vs - size) * 0.5).floor()


func key(code: Key) -> bool:
	if code in [KEY_ENTER, KEY_KP_ENTER]:
		got_it.emit()
		return true
	return false
