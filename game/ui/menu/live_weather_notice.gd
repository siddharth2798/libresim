class_name LiveWeatherNotice
extends Control
## First-time question for the Live weather switch. A dim backdrop and a centred panel, the same glass,
## type and buttons as FlyConfirm. It is a control on the start screen, so it follows the UI scale.
## "Use live weather" accepts; "Not now" and Esc decline. The caller writes the seen-file and frees this.

signal accepted
signal declined

const BODY := "Gets this airport's weather from aviationweather.gov and open-meteo.com. They see your IP address. No account."
## What is sent: behind Details (its tooltip, and a line it shows).
const DETAILS := "It sends only a station id or coordinates rounded to about a kilometre."

var use_btn: Button
var not_now_btn: Button
var details_btn: Button
var details: Label  # DETAILS, hidden until Details is pressed
var _done := false


func _ready() -> void:
	name = "LiveWeatherNotice"
	var v := ConfirmCard.frame(self, 440.0)  # UI plan C dialogs option B: badge, centred title and text, stacked buttons
	v.add_child(DialogIcon.new("cloud", ScenicTheme.ACCENT))
	ConfirmCard.heading(v, "Use live weather?")
	var body := ConfirmCard.body(v, BODY)
	body.custom_minimum_size.x = 380.0
	details_btn = Button.new()
	details_btn.text = "Details"
	details_btn.flat = true
	details_btn.tooltip_text = DETAILS
	details_btn.size_flags_horizontal = SIZE_SHRINK_CENTER
	details_btn.add_theme_color_override("font_color", ScenicTheme.ACCENT)
	v.add_child(details_btn)
	details = ConfirmCard.body(v, DETAILS)
	details.add_theme_font_size_override("font_size", ScenicTheme.SIZE_HINT)
	details.visible = false
	details_btn.pressed.connect(func(): details.visible = not details.visible)
	var note := ConfirmCard.body(v, "You can switch this off later on this page. Not now asks again next time.")
	note.add_theme_font_size_override("font_size", ScenicTheme.SIZE_HINT)
	note.add_theme_color_override("font_color", ScenicTheme.FAINT)
	use_btn = ConfirmCard.stack_button(v, "Use live weather", true, ScenicTheme.ACCENT)
	use_btn.pressed.connect(_answer.bind(true))
	not_now_btn = ConfirmCard.stack_button(v, "Not now", false, ScenicTheme.ACCENT, "Esc")
	not_now_btn.pressed.connect(_answer.bind(false))
	ConfirmCard.trap_focus([details_btn, use_btn, not_now_btn])
	not_now_btn.grab_focus.call_deferred()
	Motion.appear(self, false)


func _answer(use: bool) -> void:
	if _done:
		return
	_done = true
	if use:
		accepted.emit()
	else:
		declined.emit()


func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		_answer(false)


func _unhandled_key_input(_e: InputEvent) -> void:
	if is_visible_in_tree():
		get_viewport().set_input_as_handled()
