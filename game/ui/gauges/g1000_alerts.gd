class_name G1000Alerts
extends RefCounted
## Crew alerts of the G1000 NXi-style PFD annunciation window, worked out from Props (no alerting system of its own):
## level 2 = warning (red), 1 = caution (amber), 0 = advisory (white). Approximations of the Caravan's CAS messages.
## In: engines/1/{oil_press_pa, itt_k, ng_pct, running, igniters}, systems/electrical/{low_volts, powered},
## controls/electrical/master_alt (generator), failures/chip_detector, fuel/{left_kg, right_kg}, controls/fuel/{left_tank, right_tank,
## firewall_shutoff}, controls/{starter, starter_motor, inertial_separator}.

const FUEL_LOW_GAL := 25.0  # per tank, Caravan FUEL LOW annunciator (approx.)


## Fill `out` (cleared first, reused by the caller) with [text, level] pairs, warnings first.
static func collect(out: Array) -> void:
	out.clear()
	var ng := Props.get_f("engines/1/ng_pct")
	var turning := ng > 10.0 or Props.get_b("engines/1/running")
	var oilp := G1000Data.shown("psi", Props.get_f("engines/1/oil_press_pa"))
	var reds: Array = G1000Data.eis("oilp").get("red", [])
	var low := float(reds.min()) if not reds.is_empty() else 40.0
	if turning and Props.has("engines/1/oil_press_pa") and oilp < low:
		out.append(["OIL PRESS LOW", 2])
	if Props.has("engines/1/itt_k") and G1000Data.state(G1000Data.eis("itt"), G1000Data.shown("c", Props.get_f("engines/1/itt_k"))) == 2:
		out.append(["ITT", 2])
	if Props.get_b("systems/electrical/low_volts"):
		out.append(["VOLTAGE LOW", 2])
	if Props.has("controls/electrical/master_alt") and not Props.get_b("controls/electrical/master_alt") and turning:
		out.append(["GENERATOR OFF", 1])
	if Props.get_b("failures/chip_detector"):  # metal in the engine oil (Caravan CHIP DETECTOR caution)
		out.append(["CHIP DETECTOR", 1])
	var kg_gal := float(AircraftDef.current().section("payload").get("fuel_kg_per_gal", 3.04)) if AircraftDef.current() else 3.04
	for side in ["left", "right"]:
		var k := "fuel/%s_kg" % side
		if Props.has(k) and Props.get_f(k) < FUEL_LOW_GAL * kg_gal:
			out.append(["%s FUEL LOW" % side.to_upper(), 1])
	if Props.has("controls/fuel/left_tank") and not (Props.get_b("controls/fuel/left_tank") and Props.get_b("controls/fuel/right_tank")):
		out.append(["FUEL SELECT OFF", 1])
	if Props.get_b("controls/fuel/firewall_shutoff"):
		out.append(["FUEL SHUTOFF", 1])
	if Props.get_b("controls/starter") or Props.get_b("controls/starter_motor"):
		out.append(["STARTER ON", 0])
	if Props.get_b("engines/1/igniters"):
		out.append(["IGNITION ON", 0])
	if Props.get_b("controls/inertial_separator"):
		out.append(["INERT SEP BYPASS", 0])
