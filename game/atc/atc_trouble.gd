class_name AtcTrouble
extends RefCounted
## What an emergency call needs to know about the aircraft, read from the property tree into the world snapshot
## (atc_world.gd): the code the transponder really sends (w.xpdr), the serious trouble it is in (w.trouble), and the
## "persons on board, endurance" of the message (w.pob, w.endurance_h). The calls and replies are in atc_emergency.gd.
## w.trouble = {} or {level: "mayday" | "pan", nature: "engine failure"}: distress is grave and imminent danger, urgency
## concerns safety without the need for immediate help (docs/knowledge/cpl/radiotelephony.md).

const PERSON_KG := 80.0
## Failure flags of the urgency kind, in the order they are named.
const PAN_FAILURES := [["engine_partial", "partial engine failure"], ["engine_partial_2", "partial engine failure"],
	["fuel_leak_left", "fuel leak"], ["fuel_leak_right", "fuel leak"], ["gear", "landing gear failure"]]


static func sense(airborne: bool) -> Dictionary:
	return {"xpdr": squawk(), "trouble": trouble(airborne), "endurance_h": endurance_h(), "pob": people(Session.setup)}


## The code on the air, "" when the transponder sends nothing (off, standby, no power, failed).
static func squawk() -> String:
	if int(Props.get_v("controls/xpdr/mode", 3)) < 2 or Props.get_b("failures/xpdr") or not Props.get_b("systems/electrical/avionics_powered", true) \
			or not CircuitBreakers.feed("xpdr"):
		return ""
	return "%04d" % int(Props.get_v("controls/xpdr/code", 7000))


static func trouble(airborne: bool) -> Dictionary:
	var n := maxi(int(Props.get_f("engine/count", 1.0)), 1)
	var stopped := 0
	for i in range(1, n + 1):
		if Props.get_b("failures/engine_fire" + ("" if i == 1 else "_%d" % i)):
			return {"level": "mayday", "nature": "engine fire"}
		if not Props.get_b("engines/%d/running" % i, true):
			stopped += 1
	if not airborne:  # on the ground a stopped engine is a parked aircraft
		return {}
	if stopped == n:
		return {"level": "mayday", "nature": "engine failure"}
	if fuel_below_reserve():
		return {"level": "mayday", "nature": "fuel below final reserve"}
	if Props.get_b("damage/structure"):
		return {"level": "mayday", "nature": "structural damage"}
	if stopped > 0:
		return {"level": "pan", "nature": "failure of one engine"}
	for f in PAN_FAILURES:
		if Props.get_b("failures/" + f[0]):
			return {"level": "pan", "nature": f[1]}
	return {}


## [cruise burn kg/h, final reserve kg] from the aircraft's payload section (as core/route_fuel.gd uses them).
static func _burn() -> Array:
	var def := AircraftDef.current()
	if def == null:
		return [0.0, 0.0]
	var pl: Dictionary = def.section("payload")
	if str(pl.get("fuel_unit", "gal")) == "kg":
		return [float(pl.get("cruise_kgh", 0.0)), float(pl.get("reserve_kg", 0.0))]
	var per := float(pl.get("fuel_kg_per_gal", 2.72))
	return [float(pl.get("cruise_gph", 0.0)) * per, float(pl.get("reserve_gal", 0.0)) * per]


static func fuel_below_reserve() -> bool:
	return Props.has("fuel/total_kg") and Props.get_f("fuel/total_kg") < float(_burn()[1])


## Hours of fuel at cruise burn, -1 when it is not known.
static func endurance_h() -> float:
	var kgh: float = _burn()[0]
	return Props.get_f("fuel/total_kg") / kgh if kgh > 0.0 and Props.has("fuel/total_kg") else -1.0


## Persons on board from the loading page: the pilot, a front passenger, the rear seats. 0 = not known (a loaded cabin
## may be freight).
static func people(setup: Dictionary) -> int:
	if float(setup.get("cabin_kg", 0.0)) > 0.0:
		return 0
	return 1 + (1 if float(setup.get("copilot_kg", 0.0)) > 0.0 else 0) + int(ceilf(float(setup.get("rear_kg", 0.0)) / PERSON_KG))


## ", 2 persons on board, endurance 1 hour 30 minutes" (either part is left out when it is not known).
static func rest_text(w: Dictionary) -> String:
	var t := ""
	var n := int(w.get("pob", 0))
	if n > 0:
		t += ", %d %s on board" % [n, "person" if n == 1 else "persons"]
	var h := float(w.get("endurance_h", -1.0))
	if h >= 0.0:
		var m := int(h * 60.0 / 5.0) * 5  # whole 5 minutes, rounded down
		var parts := []
		if m >= 60:
			parts.append("%d hour%s" % [m / 60, "" if m < 120 else "s"])
		if m % 60 > 0 or m < 60:
			parts.append("%d minutes" % (m % 60))
		t += ", endurance " + " ".join(parts)
	return t
