class_name ControlDevice
extends RefCounted
## Which device the controls lesson (training/control_lesson.gd) shows the moves of: Keyboard when no pad is connected, Joystick
## when one is, Captain Pack when CaptainDetect finds the Thrustmaster pack AND the saved joystick table carries its profile (with
## the default table the pack's buttons do other things, so its words would be wrong: it counts as a joystick then). Found again
## on every joypad (dis)connection; a choice from the Change menu ("your choice") stays until Automatic is picked. The words of a
## direction come from the lesson data: `stick` (joystick), `captain` (Captain Pack); the part to light from the control's `device`.

const KEYBOARD := "keyboard"
const JOYSTICK := "joystick"
const CAPTAIN := "captain"
const AUTO := "auto"
const NAMES := {KEYBOARD: "Keyboard", JOYSTICK: "Joystick", CAPTAIN: "Captain Pack"}
const CHOICES := [AUTO, KEYBOARD, JOYSTICK, CAPTAIN]
const DATA_KEY := {JOYSTICK: "stick", CAPTAIN: "captain"}
## The word on a direction's chip, by the lit part of the picture.
const CHIPS := {"stick": "STICK", "pedals": "PEDALS", "throttle": "THROTTLE", "buttons": "BUTTON", "twist": "TWIST",
	"levers": "LEVER", "flaps_lever": "LEVER", "hat": "HAT", "trigger": "TRIGGER"}

var kind := KEYBOARD  # shown now
var auto := true  # false: the pilot chose `kind`
var found := KEYBOARD  # what is plugged in


## What is plugged in: pads [{id, name, guid}], `table` the joystick bindings (read only when the pack is present).
static func detect(pads: Array, table: Dictionary) -> String:
	if pads.is_empty():
		return KEYBOARD
	return CAPTAIN if CaptainDetect.present(pads) and CaptainDetect.applied(table) else JOYSTICK


## Look again at the pads (CaptainDetect.pads_provider in tests). True when the device shown changed because of it.
func refresh() -> bool:
	var pads := CaptainDetect.connected_pads()
	var table := InputBindings.load_from(CaptainDetect.bindings_path) if CaptainDetect.present(pads) else {}
	found = detect(pads, table)
	if auto and kind != found:
		kind = found
		return true
	return false


## A pick from the Change menu: AUTO or a device.
func choose(what: String) -> void:
	auto = what == AUTO
	kind = found if auto else what


func title() -> String:
	return NAMES[kind]


## The pad's words for one direction ("pull the stick back"), "" on the keyboard or when the data has none.
func words(part: Dictionary) -> String:
	return str(part.get(DATA_KEY.get(kind, ""), "")) if kind != KEYBOARD else ""


## The part of the device's picture a control uses ("stick", "hat"), "" on the keyboard.
func part_of(control: Dictionary) -> String:
	return str(control.get("device", {}).get(DATA_KEY.get(kind, ""), "")) if kind != KEYBOARD else ""


func chip(control: Dictionary) -> String:
	return str(CHIPS.get(part_of(control), "PAD"))
