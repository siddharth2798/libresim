class_name CaptainOffer
extends Control
## "Thrustmaster Captain Pack found" modal on the start screen (ui/menu/captain_watch.gd shows it): a dim backdrop and a
## centred panel offering the calibrated profile with three answers, "Use the Captain Pack profile" (focused first),
## "Not now" (asks again next time) and "Don't ask again". Esc = Not now. Tab and the arrows stay inside the three
## buttons; while it is open it takes every key. Built like FlyConfirm (MenuTheme tokens only).
## "use" writes the table through CaptainDetect.apply_profile (the same code as the Controls page's reset button) to
## `bindings_path` and stores "applied"; "never" stores "declined"; "later" stores nothing. Then `chosen` fires with
## "use" | "later" | "never"; the caller frees the node.

signal chosen(what: String)

const BODY := "Use its calibrated profile for the A320 and the C172? You can change it any time on the Controls page: Joystick & gamepad > Reset: Airbus Captain Pack."
const LINUX_NOTE := "Linux numbering is not verified for this hardware."

var bindings_path := CaptainDetect.bindings_path  # where "use" saves; tests point it at a scratch file
var use_btn: Button
var later_btn: Button
var never_btn: Button
var body_label: Label
var _done := false


## The body text; the running OS adds the Linux line.
static func body_text(os_name: String) -> String:
	return BODY + ("\n" + LINUX_NOTE if os_name == "Linux" else "")


func _ready() -> void:
	name = "CaptainOffer"
	var v := ConfirmCard.frame(self, 440.0)  # UI plan C dialogs option B: badge, centred title and text, stacked buttons
	v.add_child(DialogIcon.new("pad", ScenicTheme.ACCENT))
	ConfirmCard.heading(v, "Captain Pack found")
	body_label = ConfirmCard.body(v, body_text(OS.get_name()))
	body_label.custom_minimum_size.x = 380.0
	use_btn = ConfirmCard.stack_button(v, "Use the Captain Pack profile", true, ScenicTheme.ACCENT)
	use_btn.pressed.connect(_answer.bind("use"))
	later_btn = ConfirmCard.stack_button(v, "Not now", false, ScenicTheme.ACCENT, "Esc")
	later_btn.pressed.connect(_answer.bind("later"))
	never_btn = ConfirmCard.stack_button(v, "Don't ask again", false, ScenicTheme.ACCENT)
	never_btn.pressed.connect(_answer.bind("never"))
	var note := ConfirmCard.body(v, "Not now asks again next time. Don't ask again stops this offer.")
	note.add_theme_font_size_override("font_size", ScenicTheme.SIZE_HINT)
	note.add_theme_color_override("font_color", ScenicTheme.FAINT)
	ConfirmCard.trap_focus([use_btn, later_btn, never_btn])
	use_btn.grab_focus.call_deferred()
	Motion.appear(self, false)


func _answer(what: String) -> void:
	if _done:
		return
	_done = true
	if what == "use":
		CaptainDetect.apply_profile(bindings_path)
	elif what == "never":
		CaptainDetect.set_state(CaptainDetect.DECLINED)
	chosen.emit(what)


func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		_answer("later")


func _unhandled_key_input(_e: InputEvent) -> void:
	if is_visible_in_tree():
		get_viewport().set_input_as_handled()  # steps, Ctrl+Enter and the like stay behind the dialog
