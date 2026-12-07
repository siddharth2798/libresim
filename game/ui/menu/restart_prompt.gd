class_name RestartPrompt
extends Control
## "Restart now?" modal when a change needs the other renderer (a preset on Forward+ vs Mobile, or the renderer switch):
## Godot only picks the renderer at start. Restart now relaunches libresim (RendererRestart, the flight is saved and
## resumed); Later keeps the "restart to apply" note. Same look and key rules as FlyConfirm (dim backdrop, focus trapped,
## Esc = Later, takes every key while open). Shown by Graphics on its own CanvasLayer over menus, pause screen and flight.

signal later
signal restart

var renderer_name := "Forward+"
var in_flight := false
var later_btn: Button
var restart_btn: Button


static func make(renderer: String, flying: bool) -> RestartPrompt:
	var p := RestartPrompt.new()
	p.renderer_name = "Forward+" if renderer == "forward_plus" else "Mobile"
	p.in_flight = flying
	return p


## The prompt's body text (pure, tested).
static func message(renderer_label: String, flying: bool) -> String:
	var s := "This setting uses the %s renderer. Godot picks the renderer when libresim starts, so it applies after a restart (a few seconds)." % renderer_label
	if flying:
		s += " Your flight is saved and carries on from where you are."
	return s


func _ready() -> void:
	name = "RestartPrompt"
	theme = MenuTheme.make()
	var v := ConfirmCard.frame(self)  # UI plan C dialogs option B: badge, centred title and sentence, stacked buttons
	v.add_child(DialogIcon.new("screen", ScenicTheme.ACCENT))
	ConfirmCard.heading(v, title_text())
	ConfirmCard.body(v, message(renderer_name, in_flight))
	restart_btn = ConfirmCard.stack_button(v, "Restart now", true, ScenicTheme.ACCENT)
	restart_btn.pressed.connect(func(): restart.emit())
	later_btn = ConfirmCard.stack_button(v, "Later", false, ScenicTheme.ACCENT, "Esc")
	later_btn.pressed.connect(func(): later.emit())
	ConfirmCard.trap_focus([restart_btn, later_btn])
	restart_btn.grab_focus.call_deferred()
	Motion.appear(self, false)


func title_text() -> String:
	return "Restart to switch to %s?" % renderer_name


func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		later.emit()


func _unhandled_key_input(e: InputEvent) -> void:
	if is_visible_in_tree():
		get_viewport().set_input_as_handled()
