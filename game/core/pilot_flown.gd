class_name PilotFlown
extends RefCounted
## "Have you flown before?", asked on the New pilot sheet (ui/menu/flown_question.gd) and kept with the pilot (PilotStore
## "flown"). The answer only sets where things start: the help level the Training page opens on, whether Home points at lesson 1
## until a lesson was flown, and the words of the welcome tour. Nothing is locked or hidden by it. "" = a pilot from before the
## question: the same as "sim", which is how the game always was.

const NEW := "new"
const SIM := "sim"
const REAL := "real"
## [key, answer, help level (training_page.gd ASSISTS), what it does]
const CHOICES := [
	[NEW, "New to flying", "full", "Home points you to lesson 1, and lessons give full guidance."],
	[SIM, "Other simulators", "full", "Lessons give full guidance. Start wherever you like."],
	[REAL, "Real aircraft", "light", "Lessons give hints only. Start wherever you like."],
]


static func clean(flown: String) -> String:
	return flown if CHOICES.any(func(c): return c[0] == flown) else ""


static func _row(flown: String) -> Array:
	for c in CHOICES:
		if c[0] == flown:
			return c
	return CHOICES[1]


## The help level lessons start with.
static func help(flown: String) -> String:
	return _row(flown)[2]


static func note(flown: String) -> String:
	return _row(flown)[3]


## The answer the sheet opens on: the pilot's own; for a new pilot "new" (who has never flown is the one likely to pass the
## question by), but "sim" for a first pilot who played here before there were pilots.
static func suggested(store: PilotStore, id: String) -> String:
	if id != "":
		var own := str(store.get_pilot(id).get("flown", ""))
		return own if own != "" else SIM
	return SIM if store.count() == 0 and store.has_legacy() else NEW
