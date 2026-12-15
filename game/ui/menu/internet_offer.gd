class_name InternetOffer
extends Control
## "Let libresim use the internet?", asked once on the home screen (ui/menu/update_ui.gd). It says what is asked, whom, and
## what they see. "Stay offline" has the focus and is what Esc picks: going online takes a deliberate yes. Both answers are
## kept (core/internet.gd) and can be changed in Options > Internet. Same frame and keys as the other questions (ConfirmCard).

signal chosen(on: bool)

const TITLE := "Let libresim use the internet?"
const BODY := "Once a day, when it starts, the game asks github.com if there is a new version. You choose when to download it."
const PRIVACY := "GitHub sees your IP address. No name, flight or settings are sent, and there is no account."
const NOTE := "The game works fully offline. You can change this in Options, Internet."

var allow_btn: Button
var stay_btn: Button
var _done := false


func _ready() -> void:
	name = "InternetOffer"
	var v := ConfirmCard.frame(self, 460.0)
	v.add_child(DialogIcon.new("globe", ScenicTheme.ACCENT))
	ConfirmCard.heading(v, TITLE)
	for t in [BODY, PRIVACY]:
		ConfirmCard.body(v, t).custom_minimum_size.x = 400.0
	var note := ConfirmCard.body(v, NOTE)
	note.add_theme_font_size_override("font_size", ScenicTheme.SIZE_HINT)
	note.add_theme_color_override("font_color", ScenicTheme.FAINT)
	allow_btn = ConfirmCard.stack_button(v, "Allow internet", true, ScenicTheme.ACCENT)
	allow_btn.pressed.connect(_answer.bind(true))
	stay_btn = ConfirmCard.stack_button(v, "Stay offline", false, ScenicTheme.ACCENT, "Esc")
	stay_btn.pressed.connect(_answer.bind(false))
	ConfirmCard.trap_focus([allow_btn, stay_btn])
	stay_btn.grab_focus.call_deferred()
	Motion.appear(self, false)


func _answer(on: bool) -> void:
	if _done:
		return
	_done = true
	Internet.answer(on)
	chosen.emit(on)


func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		_answer(false)


func _unhandled_key_input(_e: InputEvent) -> void:
	if is_visible_in_tree():
		get_viewport().set_input_as_handled()
