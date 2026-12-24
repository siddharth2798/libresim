extends RefCounted
## What the emergency calls know about the aircraft (F-13, atc/atc_trouble.gd): failures, fuel, the transponder code on the air.


func test_emergency_trouble_is_read_from_the_aircraft() -> String:
	var snap: Dictionary = Props._p.duplicate(true)
	Props._p.clear()
	var err := _trouble()
	Props._p = snap
	return err


func _trouble() -> String:
	if not AtcTrouble.trouble(true).is_empty() or AtcTrouble.squawk() != "7000":
		return "nothing published yet: no trouble"
	Props.set_v("engine/count", 1)
	Props.set_v("engines/1/running", false)
	Props.set_v("fuel/total_kg", 60.0)
	if AtcTrouble.trouble(true).get("nature", "") != "engine failure" or not AtcTrouble.trouble(false).is_empty():
		return "an engine stopped in the air is distress, on the ground it is a parked aircraft"
	Props.set_v("engines/1/running", true)
	Props.set_v("fuel/total_kg", 2.0)
	if AtcTrouble.trouble(true).get("nature", "") != "fuel below final reserve":
		return "low fuel: %s" % [AtcTrouble.trouble(true)]
	Props.set_v("fuel/total_kg", 60.0)
	Props.set_v("failures/fuel_leak_left", true)
	if AtcTrouble.trouble(true).get("level", "") != "pan":
		return "a fuel leak is urgency: %s" % [AtcTrouble.trouble(true)]
	Props.set_v("failures/engine_fire", true)
	if AtcTrouble.trouble(false).get("level", "") != "mayday":
		return "a fire is distress on the ground too"
	Props.set_v("engine/count", 2)
	Props.set_v("failures/engine_fire", false)
	Props.set_v("failures/fuel_leak_left", false)
	Props.set_v("engines/2/running", false)
	if AtcTrouble.trouble(true).get("level", "") != "pan":
		return "one of two engines: %s" % [AtcTrouble.trouble(true)]
	Props.set_v("controls/xpdr/code", 7700)
	Props.set_v("controls/xpdr/mode", 1)
	if AtcTrouble.squawk() != "":
		return "standby sends nothing"
	Props.set_v("controls/xpdr/mode", 3)
	Props.set_v("failures/xpdr", true)
	if AtcTrouble.squawk() != "":
		return "a failed transponder sends nothing"
	return ""
