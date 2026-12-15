class_name Internet
extends RefCounted
## The player's answer to "Let libresim use the internet?" (ui/menu/internet_offer.gd; changed in Options > Internet).
## UserOptions "internet": "" not asked yet | "on" | "off". Nothing about updates goes online unless it is "on". Live weather
## keeps its own question (other sites, other data: ui/menu/live_weather_notice.gd), so it works while this is still
## unanswered, but "off" blocks it too.

const ON := "on"
const OFF := "off"


static func unanswered() -> bool:
	return str(UserOptions.get_v("internet")) == ""


static func allowed() -> bool:
	return str(UserOptions.get_v("internet")) == ON


## The player said no: nothing may go online, whatever else is switched on.
static func blocked() -> bool:
	return str(UserOptions.get_v("internet")) == OFF


static func answer(on: bool) -> void:
	UserOptions.set_v("internet", ON if on else OFF)


## May the game look for a new version by itself?
static func may_check_updates() -> bool:
	return allowed() and bool(UserOptions.get_v("update_check"))
