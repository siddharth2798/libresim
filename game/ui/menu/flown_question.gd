class_name FlownQuestion
extends VBoxContainer
## "Have you flown before?" on the New pilot / Edit pilot sheet (pilot_sheet.gd): three answers side by side, one always chosen,
## and a line that says what the chosen one does. The answers and their effects are PilotFlown.CHOICES.

const TITLE := "Have you flown before?"
const LATER := "\nChange this any time in Manage pilots."  # its own line: the sheet keeps its height

var value := ""
var buttons: Array[Button] = []
var note: Label


func _init(caption: Label, start: String) -> void:
	add_theme_constant_override("separation", 10)
	add_child(caption)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	add_child(row)
	var group := ButtonGroup.new()
	for c in PilotFlown.CHOICES:
		var b := Button.new()
		b.text = c[1]
		PageStyles.card_item(b, 8.0, 10.0)
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.add_theme_font_size_override("font_size", 16)
		b.button_group = group
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.size_flags_stretch_ratio = 1.0
		b.custom_minimum_size = Vector2(0, 44)
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.pressed.connect(choose.bind(c[0]))
		row.add_child(b)
		buttons.append(b)
	note = Label.new()
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.add_theme_font_size_override("font_size", ScenicTheme.SIZE_HINT)
	note.add_theme_color_override("font_color", ScenicTheme.DIM)
	add_child(note)
	choose(start)


func choose(flown: String) -> void:
	value = flown
	for i in buttons.size():
		buttons[i].set_pressed_no_signal(PilotFlown.CHOICES[i][0] == flown)
	note.text = PilotFlown.note(flown) + LATER
