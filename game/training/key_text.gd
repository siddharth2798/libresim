class_name KeyText
extends RefCounted
## Key names in lesson texts: "{pitch_up}" in a text becomes the key that is bound to that action now, so a text is right after
## a rebind (core/key_bindings.gd). Of an action's keys the first one that every keyboard has is named: compact laptops have no
## Page Up, Home, End or number pad, and their F keys dim the screen unless Fn is held. Pure statics.

const NOT_ON_EVERY_KEYBOARD := [KEY_PAGEUP, KEY_PAGEDOWN, KEY_HOME, KEY_END, KEY_INSERT, KEY_DELETE, KEY_KP_0, KEY_KP_1, KEY_KP_2,
	KEY_KP_3, KEY_KP_4, KEY_KP_5, KEY_KP_6, KEY_KP_7, KEY_KP_8, KEY_KP_9, KEY_KP_ADD, KEY_KP_SUBTRACT, KEY_KP_MULTIPLY,
	KEY_KP_DIVIDE, KEY_KP_ENTER, KEY_KP_PERIOD, KEY_F1, KEY_F2, KEY_F3, KEY_F4, KEY_F5, KEY_F6, KEY_F7, KEY_F8, KEY_F9, KEY_F10, KEY_F11, KEY_F12]
const NONE := "no key set"


## The key of `action` as text ("↓", "Shift+↓"); `table` defaults to the pilot's bindings.
static func of(action: String, table := {}) -> String:
	var slots: Array = (table if not table.is_empty() else KeyBindings.load_from()).get(action, [])
	if slots.is_empty():
		return NONE
	for s in slots:
		if not int(s.key) in NOT_ON_EVERY_KEYBOARD:
			return KeyBindings.describe(s)
	return KeyBindings.describe(slots[0])


## `text` with every {action} replaced by its key; a {word} that is no action stays.
## `as_key`: how a key is written ("[%s]" in the lessons flown: "with = and −" does not read as two keys).
static func fill(text: String, table := {}, as_key := "%s") -> String:
	if not text.contains("{"):
		return text
	var t: Dictionary = table if not table.is_empty() else KeyBindings.load_from()
	for a in actions(text).filter(func(n): return t.has(n)):
		text = text.replace("{%s}" % a, as_key % of(a, t))
	return text


## The action names used in a text.
static func actions(text: String) -> Array:
	var out := []
	for m in RegEx.create_from_string("\\{([a-z0-9_]+)\\}").search_all(text):
		out.append(m.get_string(1))
	return out
