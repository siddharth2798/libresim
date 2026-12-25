class_name G1000Alerts
extends RefCounted
## Crew alerts of the G1000 NXi-style PFD annunciation window, worked out from Props (no alerting system of its own):
## level 2 = warning (red), 1 = caution (amber), 0 = advisory (white). Texts and levels are the Caravan's CAS messages
## (Garmin G1000 NXi Cockpit Reference Guide for the 208, 190-00748-00, pp. 57-58; docs/knowledge/aircraft/c208_systems.md).
## Only the messages the sim has state for are raised; the guide's others (FUEL PRESS LOW, FUEL BOOST ON,
## VOLTAGE HIGH, EMERG PWR LVR, ENGINE FIRE, DOOR UNLATCHED, P/S HEAT, GENERATOR / ALTNR AMPS) have no model behind them.
## The chimes (warnings repeat until acknowledged, cautions once) are systems/cas_aural.gd's.
## In: engines/1/{oil_press_pa, itt_k, ng_pct, running, igniters}, systems/electrical/{low_volts, generator_online, standby_amps},
## controls/electrical/{master_alt, standby_alt}, failures/{chip_detector, standby_alt}, fuel/{left_kg, right_kg, reservoir},
## controls/fuel/{left_tank, right_tank}, controls/{starter, starter_motor}.

const RSVR_LOW := 0.5  # RSVR FUEL LOW: about half full (POH 7-20)
const STBY_ON_A := 10.0  # STBY PWR ON above this load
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
	var kg_gal := float(AircraftDef.current().section("payload").get("fuel_kg_per_gal", 3.04)) if AircraftDef.current() else 3.04
	var low_l := Props.has("fuel/left_kg") and Props.get_f("fuel/left_kg") < FUEL_LOW_GAL * kg_gal
	var low_r := Props.has("fuel/right_kg") and Props.get_f("fuel/right_kg") < FUEL_LOW_GAL * kg_gal
	var starter := Props.get_b("controls/starter") or Props.get_b("controls/starter_motor")
	if Props.has("controls/fuel/left_tank") and _select_off(low_l, low_r, starter):
		out.append(["FUEL SELECT OFF", 2])
	if Props.has("fuel/reservoir") and Props.get_f("fuel/reservoir") < RSVR_LOW:
		out.append(["RSVR FUEL LOW", 2])
	# cautions
	if starter and Props.get_b("systems/electrical/starter_ok", true):  # not once the starter has cut out at 46 % Ng
		out.append(["STARTER ON", 1])
	if turning and not _generator_on():
		out.append(["GENERATOR OFF", 1])
	if turning and (Props.get_b("failures/standby_alt") or not Props.get_b("controls/electrical/standby_alt", true)):
		out.append(["STBY PWR INOP", 1])
	if Props.get_b("failures/chip_detector"):  # metal in the engine oil
		out.append(["CHIP DETECT", 1])
	if Props.has("engines/1/itt_k") and G1000Data.state(G1000Data.eis("itt"), G1000Data.shown("c", Props.get_f("engines/1/itt_k"))) == 2:
		out.append(["ETM EXCEED", 1])  # the engine trend monitor records the ITT exceedance (the gauge itself is red)
	if low_l and low_r:
		out.append(["L-R FUEL LOW", 1])
	elif low_l or low_r:
		out.append(["L FUEL LOW" if low_l else "R FUEL LOW", 1])
	# advisories
	if Props.get_b("engines/1/igniters"):
		out.append(["IGNITION ON", 0])
	if Props.get_f("systems/electrical/standby_amps") > STBY_ON_A:
		out.append(["STBY PWR ON", 0])


## FUEL SELECT OFF (208B POH 3-43, 7-20): both tanks off, or one off while the other is low or the starter turns. One tank off
## to balance the fuel is normal (POH 4-28) and stays quiet.
static func _select_off(low_l: bool, low_r: bool, starter: bool) -> bool:
	var left := Props.get_b("controls/fuel/left_tank")
	var right := Props.get_b("controls/fuel/right_tank")
	if left and right:
		return false
	return left == right or starter or (low_l if left else low_r)


## The starter-generator is online (electrical.gd publishes it); without that property, the generator switch.
static func _generator_on() -> bool:
	if Props.has("systems/electrical/generator_online"):
		return Props.get_b("systems/electrical/generator_online")
	return not Props.has("controls/electrical/master_alt") or Props.get_b("controls/electrical/master_alt")
