class_name ControlNotice
extends PanelContainer
## "Joystick found. The lesson now shows its moves." with Use keyboard instead, along the top of the controls lesson
## (training/control_lesson_ui.gd) for SHOW_S after the lesson picked a pad by itself. Counted in true elapsed time (tick()).

signal use_keys

const SHOW_S := 6.0

var text: Label
var keys_btn: Button
var left := 0.0  # s it stays up


func _init() -> void:
	var s := ScenicTheme.glass(false, ScenicTheme.RADIUS_CARD, 10.0)
	s.border_color = ScenicTheme.ACCENT
	s.set_border_width_all(1)
	add_theme_stylebox_override("panel", s)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	add_child(row)
	text = ControlCard._text(row, ScenicTheme.SIZE_HINT + 1, ScenicTheme.TEXT)
	text.autowrap_mode = TextServer.AUTOWRAP_OFF
	text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	keys_btn = ControlCard.pill("Use keyboard instead")
	keys_btn.custom_minimum_size.y = 34.0
	keys_btn.pressed.connect(func(): use_keys.emit())
	row.add_child(keys_btn)
	visible = false


func say(device_name: String) -> void:
	text.text = "%s found. The lesson now shows its moves." % device_name
	left = SHOW_S
	visible = true
	reset_size()


func close() -> void:
	left = 0.0
	visible = false


func tick(dt: float) -> void:
	if left > 0.0:
		left -= dt
		if left <= 0.0:
			close()
