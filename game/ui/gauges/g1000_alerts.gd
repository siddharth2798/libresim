class_name G1000Alerts
extends RefCounted
## Crew alerts of the G1000 NXi-style PFD annunciation window, worked out from Props (no alerting system of its own):
## level 2 = warning (red), 1 = caution (amber), 0 = advisory (white). Texts and levels are the Caravan's CAS messages
## (Garmin G1000 NXi Cockpit Reference Guide for the 208, 190-00748-00, pp. 57-58; docs/knowledge/aircraft/c208_systems.md).
## Only the messages the sim has state for are raised; the guide's others (RSVR FUEL LOW, FUEL PRESS LOW, FUEL BOOST ON,
## VOLTAGE HIGH, EMERG PWR LVR, ENGINE FIRE, DOOR UNLATCHED, P/S HEAT, GENERATOR / ALTNR AMPS) have no model behind them.
## The chimes (warnings repeat until acknowledged, cautions once) are systems/cas_aural.gd's.
## In: engines/1/{oil_press_pa, itt_k, ng_pct, running, igniters}, systems/electrical/{low_volts, generator_online},
## controls/electrical/{master_alt, standby_alt}, failures/{chip_detector, standby_alt}, fuel/{left_kg, right_kg},
## controls/fuel/{left_tank, right_tank}, controls/{starter, starter_motor}.

const FUEL_LOW_GAL := 25.0  # per tank: about 25 gal (170 lb) or less, SD208


## Fill `out` (cleared first, reused by the caller) with [text, level] pairs, warnings first.
static func collect(out: Array) -> void:
	out.clear()
	var ng := Props.get_f("engines/1/ng_pct")
	var turning := ng > 10.0 or Props.get_b("engines/1/running")
	# warnings
	var oilp := G1000Data.shown("psi", Props.get_f("engines/1/oil_press_pa"))
	var reds: Array = G1000Data.eis("oilp").get("red", [])
	var low := float(reds.min()) if not reds.is_empty() else 40.0
	if turning and Props.has("engines/1/oil_press_pa") and oilp < low:
		out.append(["OIL PRESS LOW", 2])
	if Props.get_b("systems/electrical/low_volts"):
		out.append(["VOLTAGE LOW", 2])
	if Props.has("controls/fuel/left_tank") and not (Props.get_b("controls/fuel/left_tank") and Props.get_b("controls/fuel/right_tank")):
		out.append(["FUEL SELECT OFF", 2])
	# cautions
	if Props.get_b("controls/starter") or Props.get_b("controls/starter_motor"):
		out.append(["STARTER ON", 1])
	if turning and not _generator_on():
		out.append(["GENERATOR OFF", 1])
	if turning and Props.get_b("controls/electrical/standby_alt") and Props.get_b("failures/standby_alt"):
		out.append(["STBY PWR INOP", 1])
	if Props.get_b("failures/chip_detector"):  # metal in the engine oil
		out.append(["CHIP DETECT", 1])
	if Props.has("engines/1/itt_k") and G1000Data.state(G1000Data.eis("itt"), G1000Data.shown("c", Props.get_f("engines/1/itt_k"))) == 2:
		out.append(["ETM EXCEED", 1])  # the engine trend monitor records the ITT exceedance (the gauge itself is red)
	var kg_gal := float(AircraftDef.current().section("payload").get("fuel_kg_per_gal", 3.04)) if AircraftDef.current() else 3.04
	var low_l := Props.has("fuel/left_kg") and Props.get_f("fuel/left_kg") < FUEL_LOW_GAL * kg_gal
	var low_r := Props.has("fuel/right_kg") and Props.get_f("fuel/right_kg") < FUEL_LOW_GAL * kg_gal
	if low_l and low_r:
		out.append(["L-R FUEL LOW", 1])
	elif low_l or low_r:
		out.append(["L FUEL LOW" if low_l else "R FUEL LOW", 1])
	# advisories
	if Props.get_b("engines/1/igniters"):
		out.append(["IGNITION ON", 0])


## The starter-generator is online (electrical.gd publishes it); without that property, the generator switch.
static func _generator_on() -> bool:
	if Props.has("systems/electrical/generator_online"):
		return Props.get_b("systems/electrical/generator_online")
	return not Props.has("controls/electrical/master_alt") or Props.get_b("controls/electrical/master_alt")
