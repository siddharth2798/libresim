class_name FailureCatalog
extends RefCounted
## Every failure an aircraft can simulate. CATEGORIES is the full C172 list (a test pins it); categories() is the list for the
## aircraft being flown: aircraft.json "failures": {"disabled": [ids]} removes entries (and empty categories), and each engine
## beyond the first adds "engine_<n>" and "engine_partial_<n>" (read by FdmNode). Each id is a Props flag "failures/<id>" read
## by the owning module (engine_piston/fdm_node, systems/*, instruments/gyros, avionics/*).
## "systems.profile" "airliner" merges in AIRLINER_EXTRA (same-named category gets the entries added, others appended; engine
## fires per engine); its "failures.disabled" hides the piston ones (AIRLINER_HIDDEN). "failures.add" lists OPTIONAL entries
## (turboprop: flame-out, chip light, tank valves, starter, standby alternator) and "failures.labels" renames entries.
## Used by the start-screen failures page, the in-flight panel (F9) and the random-failure scheduler (failure_manager.gd).

const CATEGORIES := [
	["Engine", [
		["engine", "Engine failure (total)"],
		["engine_partial", "Partial power loss / rough running"],
		["mag_left", "Left magneto"],
		["mag_right", "Right magneto"],
	]],
	["Fuel", [
		["fuel_leak_left", "Left tank leak"],
		["fuel_leak_right", "Right tank leak"],
	]],
	["Electrical", [
		["alternator", "Alternator"],
		["battery", "Battery (dead)"],
	]],
	["Vacuum & gyros", [
		["vacuum_pump", "Vacuum pump"],
		["ai", "Attitude indicator gyro"],
		["hi", "Heading indicator gyro"],
		["tc", "Turn coordinator"],
	]],
	["Pitot-static", [
		["pitot_blocked", "Pitot tube blocked"],
		["static_blocked", "Static port blocked"],
	]],
	["Flight controls", [
		["flaps", "Flaps jammed"],
		["trim", "Elevator trim jammed"],
		["brake_left", "Left brake"],
		["brake_right", "Right brake"],
	]],
	["Avionics", [
		["com1", "COM1 radio"],
		["com2", "COM2 radio"],
		["nav1", "NAV1 receiver"],
		["nav2", "NAV2 receiver (ILS)"],
		["adf", "ADF receiver"],
		["dme", "DME"],
		["xpdr", "Transponder"],
		["gps", "GPS"],
	]],
]

## Airliner failures (profile "airliner"), merged into CATEGORIES by categories(). Readers: failures/hyd_G|B|Y
## airliner_hydraulics, gen1 / gen2 / apu_gen / battery airliner_electrical, fuel_pump_* airliner_fuel, engine_fire[_n] the FDM,
## apu (airliner_electrical; apu.gd should read it too), adr_* instruments/air_data_source.gd (PFD, control law, autoflight, E/WD), gear and spoilers the gear / flight-control code, ap the
## autoflight (both autopilots disconnect with the warning and cannot be engaged; the flight director and A/THR stay).
const AIRLINER_EXTRA := [
	["Electrical", [
		["gen1", "Generator 1"],
		["gen2", "Generator 2"],
		["apu_gen", "APU generator"],
	]],
	["Hydraulics", [
		["hyd_G", "Green hydraulic system"],
		["hyd_B", "Blue hydraulic system"],
		["hyd_Y", "Yellow hydraulic system"],
	]],
	["Fuel", [
		["fuel_pump_left", "Left tank pumps"],
		["fuel_pump_centre", "Centre tank pumps"],
		["fuel_pump_right", "Right tank pumps"],
	]],
	["Fire", []],  # "engine_fire" per engine, added by categories()
	["APU", [["apu", "APU failure"]]],
	["Air data", [
		["adr_1", "Air data reference 1"],
		["adr_2", "Air data reference 2"],
		["adr_3", "Air data reference 3"],
	]],
	["Landing gear & spoilers", [
		["gear", "Landing gear (will not retract / extend normally)"],
		["spoilers", "Spoilers"],
	]],
	["Autopilot", [["ap", "Autopilot (AP1 and AP2 lost)"]]],  # systems/autoflight_inputs.gd: disconnects both, refuses engagement
]
## Piston-only failures an airliner profile hides, to be listed in its aircraft.json "failures.disabled".
const AIRLINER_HIDDEN := ["mag_left", "mag_right", "vacuum_pump", "ai", "hi", "tc", "alternator"]

## Optional failures [category, id, label] an aircraft lists by id in aircraft.json "failures.add" (the C208B's turboprop set);
## each id is appended to its category (made at the end when absent). Readers are generic, any aircraft may list them:
##   flameout, fuel_valve_left / _right  systems/fuel.gd (a flame-out cuts the fuel for FuelSystem.FLAMEOUT_S: the engine stays
##                                       out until the igniters relight it; a stuck valve stops that wing tank feeding)
##   starter, standby_alt                systems/electrical.gd (the starter contactor never closes; the standby alternator is off)
##   overvoltage, overvoltage_spike,     systems/circuit_breakers.gd: listed by the aircraft's breakers.json "failures", which adds to
##   short_*                             "failures.add"; its "faults" and "overvoltage" say which breaker opens
##   vacuum_pump_2                       systems/vacuum.gd (the second of two pumps; aircraft.json systems.vacuum "pumps": 2)
##   chip_detector                       ui/notifications.gd: the CHIP DETECT caution (metal in the oil; the engine keeps running)
##   oil_pressure, itt_hot,              fdm/turboprop_faults.gd through fdm/fdm_turboprop_props.gd (oil loss: feathering and
##   prop_governor_fine / _coarse        seizure; hot section: less power, more ITT; governor fails fine: the overspeed
##                                       governor holds; fails coarse: the blades go toward feather)
##   ahrs, ap                            glass panel and GFC 700 (ui/gauges/g1000_pfd.gd red X, systems/gfc700_inputs.gd)
## "failures.labels" {id: label} renames any entry for that aircraft (the C208B's "alternator" is its starter-generator).
const OPTIONAL := [
	["Engine", "flameout", "Engine flame-out (relight possible)"],
	["Engine", "chip_detector", "Chip detector light (metal in the oil)"],
	["Engine", "oil_pressure", "Oil pressure loss (propeller feathers, engine seizes later)"],
	["Engine", "itt_hot", "Hot section damage (power loss, high ITT)"],
	["Engine", "prop_governor_fine", "Propeller governor fails fine (overspeed governor holds)"],
	["Engine", "prop_governor_coarse", "Propeller governor fails coarse (blades go toward feather)"],
	["Fuel", "fuel_valve_left", "Left tank fuel valve stuck closed"],
	["Fuel", "fuel_valve_right", "Right tank fuel valve stuck closed"],
	["Electrical", "starter", "Starter (will not crank)"],
	["Electrical", "standby_alt", "Standby alternator"],
	["Electrical", "overvoltage", "Voltage regulator (over-voltage, ALT FLD trips again)"],
	["Electrical", "overvoltage_spike", "Over-voltage, passing (ALT FLD trips, one reset cures it)"],
	["Electrical", "short_flap", "Short circuit: flap motor (FLAP breaker trips)"],
	["Electrical", "short_pitot_ht", "Short circuit: pitot heat (PITOT HT breaker trips)"],
	["Electrical", "short_ldg_lt", "Short circuit: landing light (LDG LT breaker trips)"],
	["Electrical", "short_radio_1", "Short circuit: COM1 / NAV1 (RADIO 1 breaker trips)"],
	["Vacuum & gyros", "vacuum_pump_2", "Right vacuum pump"],
	["Avionics", "ahrs", "AHRS (attitude and heading on the PFD)"],
	["Autopilot", "ap", "Autopilot (disconnects, cannot be engaged)"],
]

## Scheduled-failure trigger modes (flight setup).
const MODES := ["Off", "At start", "After time", "Above altitude", "Above airspeed"]
const MODE_UNITS := ["", "", "min", "ft AGL", "kt"]


static var _cache := {}  # aircraft id -> categories()


## CATEGORIES adapted to the current aircraft (see the header). Same structure as CATEGORIES.
static func categories() -> Array:
	var def := AircraftDef.current()
	var n := def.engine_count()
	var airliner: bool = str(def.section("systems").get("profile", "ga")) == "airliner"
	var key := "%s/%d/%s" % [def.id, n, "airliner" if airliner else "ga"]
	if _cache.has(key):
		return _cache[key]
	var sec := def.section("failures")
	var off: Array = sec.get("disabled", [])
	var names: Dictionary = sec.get("labels", {})
	var out := []
	for c in _with_optional(_base(airliner, n), sec.get("add", []) + CircuitBreakers.data(def).get("failures", [])):
		var items := []
		for f in c[1]:
			if not (f[0] in off):
				items.append([f[0], str(names[f[0]])] if names.has(f[0]) else f)
		if c[0] == "Engine" and n > 1:
			var first := []
			var more := []
			for f in items:
				if f[0] == "engine":
					first.append(["engine", "Engine 1 failure (total)"])
				elif f[0] == "engine_partial":
					first.append(["engine_partial", "Engine 1 partial power loss / rough running"])
				else:
					more.append(f)
			for e in range(2, n + 1):
				if not ("engine" in off):
					first.append(["engine_%d" % e, "Engine %d failure (total)" % e])
				if not ("engine_partial" in off):
					first.append(["engine_partial_%d" % e, "Engine %d partial power loss / rough running" % e])
			items = first + more
		if not items.is_empty():
			out.append([c[0], items])
	_cache[key] = out
	return out


## CATEGORIES, with the airliner entries merged in for an airliner (see the header).
static func _base(airliner: bool, engines: int) -> Array:
	if not airliner:
		return CATEGORIES
	var out := CATEGORIES.duplicate(true)
	for x in AIRLINER_EXTRA:
		var items: Array = x[1].duplicate(true)
		if x[0] == "Fire":
			for e in range(1, engines + 1):
				items.append(["engine_fire" if e == 1 else "engine_fire_%d" % e, "Engine %d fire" % e])
		var found := false
		for c in out:
			if c[0] == x[0]:
				c[1].append_array(items)
				found = true
		if not found:
			out.append([x[0], items])
	return out


## `base` with the OPTIONAL entries whose ids are in `add` (aircraft.json "failures.add"), in OPTIONAL order; an unknown id is ignored.
static func _with_optional(base: Array, add: Array) -> Array:
	if add.is_empty():
		return base
	var out := base.duplicate(true)
	for o in OPTIONAL:
		if not (o[1] in add):
			continue
		var cat: Array = []
		for c in out:
			if c[0] == o[0]:
				cat = c
		if cat.is_empty():
			cat = [o[0], []]
			out.append(cat)
		cat[1].append([o[1], o[2]])
	return out


static func all_ids() -> Array:
	var out := []
	for c in categories():
		for f in c[1]:
			out.append(f[0])
	return out


static func label(id: String) -> String:
	for c in categories():
		for f in c[1]:
			if f[0] == id:
				return f[1]
	return id


static func ids_in(cats: Array) -> Array:
	var out := []
	for c in categories():
		if c[0] in cats:
			for f in c[1]:
				out.append(f[0])
	return out


static func category_names() -> Array:
	return categories().map(func(c): return c[0])


## Clear every failure flag (repair all).
static func clear_all() -> void:
	for id in all_ids():
		Props.set_v("failures/" + id, false)
