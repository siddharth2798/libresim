class_name G1000Data
extends RefCounted
## Data of the G1000 NXi-style displays (g1000_pfd.gd, g1000_mfd.gd), read once per aircraft and shared:
## the speed-tape bands and V-speed bugs from aircraft.json "limits", and the engine indication (EIS) gauges from
## "limits.gauges" with turboprop fallbacks (PT6A-140 figures of docs/C208-PLAN.md, approximate) for keys the aircraft
## does not give. A gauge entry is {min, max, green: [lo, hi], yellow (optional): [lo, hi] or [[lo, hi], ...],
## red (optional): one value or a list of red lines} like ui/gauges/engine_strip.gd reads.
## Pure helpers (no drawing): unit conversion of each EIS value from its SI prop, wind from environment/wind_ned.

const Strip = preload("res://ui/gauges/engine_strip.gd")
const VAR_DEG := -0.3  # magnetic variation near Mumbai, as avionics/gps.gd and instruments/adirs.gd
const NM_LB := 1.3558179  # N·m per ft-lb
const LB := 0.45359237

## EIS gauges: [id, label, prop, unit, candidate limits.gauges keys, fallback range]. unit says how the SI prop is shown.
const EIS := [
	["trq", "TRQ FT-LB", "engines/1/torque_nm", "ftlb", ["torque_ftlb", "torque_ft_lb", "trq_ftlb"],
		{"min": 0.0, "max": 2600.0, "green": [0.0, 2397.0], "red": 2397.0}],
	["itt", "ITT °C", "engines/1/itt_k", "c", ["itt_c"],
		{"min": 100.0, "max": 1100.0, "green": [400.0, 805.0], "yellow": [805.0, 850.0], "red": 850.0}],
	["prop", "PROP RPM", "engines/1/rpm", "raw", ["prop_rpm", "propeller_rpm"],
		{"min": 0.0, "max": 2100.0, "green": [1600.0, 1900.0], "red": 1900.0}],
	["ng", "NG %", "engines/1/ng_pct", "raw", ["ng_pct"],
		{"min": 0.0, "max": 110.0, "green": [52.0, 101.6], "red": 101.6}],
	["oilp", "OIL PSI", "engines/1/oil_press_pa", "psi", ["oil_press_psi"],
		{"min": 0.0, "max": 120.0, "green": [85.0, 105.0], "yellow": [40.0, 85.0], "red": [40.0, 105.0]}],
	["oilt", "OIL °C", "engines/1/oil_temp_k", "c", ["oil_temp_c"],
		{"min": -40.0, "max": 110.0, "green": [10.0, 99.0], "yellow": [-40.0, 10.0], "red": 104.0}],
	["ff", "FFLOW PPH", "engines/1/fuel_flow_kgs", "pph", ["fuel_flow_pph", "fuel_flow_lbh"],
		{"min": 0.0, "max": 500.0, "green": [0.0, 500.0]}],
	["fuel", "FUEL QTY LB", "", "lb", ["fuel_lb", "fuel_qty_lb"],
		{"min": 0.0, "max": 1120.0, "green": [170.0, 1120.0], "yellow": [0.0, 170.0]}],
	["amps", "GEN AMPS", "systems/electrical/battery_amps", "raw", ["amps", "gen_amps", "ammeter_a"],
		{"min": -50.0, "max": 250.0, "green": [-10.0, 200.0], "red": 200.0}],
	["volts", "BUS VOLTS", "systems/electrical/bus_volts", "raw", ["volts", "bus_volts"],
		{"min": 20.0, "max": 32.0, "green": [24.5, 29.0], "yellow": [22.0, 24.5], "red": [22.0, 30.5]}],
]

static var _id := "-"
static var _speed := {}
static var _eis := {}


## Forget the cached tables (tests that change the aircraft or its json).
static func clear_cache() -> void:
	_id = "-"
	_speed = {}
	_eis = {}


static func _fresh() -> void:
	var def := AircraftDef.current()
	var id := def.id if def else ""
	if id == _id:
		return
	_id = id
	var lim: Dictionary = def.section("limits") if def else {}
	_speed = speed_table(lim)
	_eis = {}
	var gauges: Dictionary = lim.get("gauges", {})
	for e in EIS:
		_eis[e[0]] = eis_range(gauges, e[4], e[5])


## Speed tape of a limits section: {vs0, vs1, vfe (full flap), vno, vne, vmo, bugs [[kt, "R"], ...], max}; 0 = not given.
static func speed_table(lim: Dictionary) -> Dictionary:
	var vfe := 0.0
	var rows: Variant = lim.get("vfe_kias", [])
	if rows is Array and not (rows as Array).is_empty():
		vfe = float(rows[-1][1]) if rows[-1] is Array else 0.0
	var bugs := []
	for k in [["vr_kias", "R"], ["vx_kias", "X"], ["vy_kias", "Y"], ["vg_kias", "G"]]:
		if lim.has(k[0]):
			bugs.append([float(lim[k[0]]), k[1]])
	return {"vs0": float(lim.get("vs0_kias", 0.0)), "vs1": float(lim.get("vs1_kias", 0.0)), "vfe": vfe,
		"vno": float(lim.get("vno_kias", 0.0)), "vne": float(lim.get("vne_kias", 0.0)), "vmo": float(lim.get("vmo_kias", 0.0)),
		"bugs": bugs}


## The first of `keys` found in limits.gauges, else `fallback`; each range made complete (floats, yellow and red as lists).
static func eis_range(gauges: Dictionary, keys: Array, fallback: Dictionary) -> Dictionary:
	var src := fallback
	for k in keys:
		if gauges.has(k) and gauges[k] is Dictionary:
			src = gauges[k]
			break
	var lo := float(src.get("min", fallback.get("min", 0.0)))
	var hi := float(src.get("max", fallback.get("max", 1.0)))
	if hi <= lo:
		hi = lo + 1.0
	var g: Array = src.get("green", [lo, hi])
	return {"min": lo, "max": hi, "green": [float(g[0]), float(g[1])], "yellow": bands(src.get("yellow", [])),
		"red": Strip.red_marks(src)}


## yellow as [[lo, hi], ...] from one [lo, hi] or a list of them.
static func bands(y: Variant) -> Array:
	if not y is Array or (y as Array).is_empty():
		return []
	if y[0] is Array:
		return (y as Array).map(func(b): return [float(b[0]), float(b[1])])
	return [[float(y[0]), float(y[1])]]


static func speeds() -> Dictionary:
	_fresh()
	return _speed


## Range of EIS gauge `id` ("trq", "itt", ...).
static func eis(id: String) -> Dictionary:
	_fresh()
	return _eis.get(id, {})


## Shown value of an EIS gauge from its SI prop (`unit` of the EIS table); the fuel gauge takes the tank kg in `si`.
static func shown(unit: String, si: float) -> float:
	match unit:
		"ftlb": return si / NM_LB
		"c": return Units.k_to_c(si)
		"psi": return Units.pa_to_psi(si)
		"pph": return si * 3600.0 / LB
		"lb": return si / LB
	return si


## Colour state of `v` on range `r`: 0 normal, 1 caution (in a yellow band), 2 warning (past a red line at the top or
## below one at the bottom, red lines under the green band count as low limits).
static func state(r: Dictionary, v: float) -> int:
	if r.is_empty():
		return 0
	var g: Array = r.green
	for red in r.red:
		if (red >= g[1] and v > red) or (red <= g[0] and v < red):
			return 2
	for b in r.yellow:
		if v >= b[0] and v <= b[1] and not (v >= g[0] and v <= g[1]):
			return 1
	return 0


## Wind from environment/wind_ned (m/s the way the air moves, NED): (from deg magnetic, kt), as the ND feed reads it.
static func wind(ned: Vector3) -> Vector2:
	var w := NdFeed.wind_from(ned)
	return Vector2(fposmod(w.x - VAR_DEG, 360.0), w.y)


## Magnetic heading (deg) from a true heading in rad.
static func mag_deg(true_rad: float) -> float:
	return fposmod(rad_to_deg(true_rad) - VAR_DEG, 360.0)
