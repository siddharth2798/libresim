class_name PitotStatic
extends Node
## Pitot-static system: pitot (total) and static pressures seen by the instruments, with position error and failure modes:
##   failures/pitot_blocked  - pitot + drain blocked: pitot pressure frozen (ASI acts as altimeter)
##   failures/static_blocked - static port blocked: static pressure frozen
##   systems/alternate_static - cabin static source: reads ~ -0.1 inHg low (higher alt/IAS)
##   icing/pitot_blocked, icing/static_blocked (systems/icing.gd) act like the two failures; ice on the static port does not
##   matter with the alternate static source selected
## Publishes systems/pitot_static/{pitot_pa, static_pa}.

const ALT_STATIC_DP := -0.1 * 3386.389  # cabin pressure slightly below ambient

## Airspeed calibration: KIAS - KCAS (kt) by KCAS, from the aircraft's aircraft.json "systems.pitot_static":
##   "pos_err_kcas": [...], "pos_err_dkt": [...]  flaps up (or all flap settings)
##   "pos_err_flaps": [{"deg": 10, "kcas": [...], "dkt": [...]}, ...]  optional tables for flaps down, blended by fdm/flap_deg
## The book table is the whole installed error, angle of attack included, so nothing is added on top of it.
## Without a table there is no position error.
var _err_kcas: Array = []
var _err_dkt: Array = []
var _flap_tables: Array = []  # [{deg, kcas, dkt}] sorted by deg, flaps-up table first at 0
const TICK_HZ := 30.0  # docs/USAGE.md "Tick rates"

var def: AircraftDef = null  # the aircraft; null = AircraftDef.current() (tests set it)
var _loaded := false
var _tick := TickRate.new(TICK_HZ)

var _pitot_frozen := 0.0
var _static_frozen := 0.0


func _ready() -> void:
	add_to_group(SituationSystems.GROUP)


func _load_def() -> void:
	_loaded = true
	var ps: Dictionary = (def if def else AircraftDef.current()).section("systems").get("pitot_static", {})
	_err_kcas = ps.get("pos_err_kcas", [])
	_err_dkt = ps.get("pos_err_dkt", [])
	_flap_tables = []
	if not _err_kcas.is_empty():
		_flap_tables.append({"deg": 0.0, "kcas": _err_kcas, "dkt": _err_dkt})
		for t in ps.get("pos_err_flaps", []):
			_flap_tables.append({"deg": float(t["deg"]), "kcas": t["kcas"], "dkt": t["dkt"]})
		_flap_tables.sort_custom(func(a, b): return a["deg"] < b["deg"])


## KIAS - KCAS (kt) at this KCAS and flap angle: the flap tables either side, blended linearly.
func position_error_kt(kcas: float, flap_deg: float) -> float:
	if _flap_tables.is_empty() or kcas <= 20.0:
		return 0.0
	var lo: Dictionary = _flap_tables[0]
	var hi: Dictionary = lo
	for t in _flap_tables:
		if t["deg"] <= flap_deg:
			lo = t
		if t["deg"] >= flap_deg:
			hi = t
			break
	var e_lo := _interp(kcas, lo["kcas"], lo["dkt"])
	if hi["deg"] <= lo["deg"]:
		return e_lo
	var f := clampf((flap_deg - lo["deg"]) / (hi["deg"] - lo["deg"]), 0.0, 1.0)
	return lerpf(e_lo, _interp(kcas, hi["kcas"], hi["dkt"]), f)


## Saved with a flight situation (core/situation_systems.gd).
func save_key() -> String:
	return "pitot_static"


func save_state() -> Dictionary:
	return {"pitot_frozen": _pitot_frozen, "static_frozen": _static_frozen}


func load_state(d: Dictionary) -> void:
	_pitot_frozen = float(d.get("pitot_frozen", _pitot_frozen))
	_static_frozen = float(d.get("static_frozen", _static_frozen))


func _physics_process(dt: float) -> void:
	if _tick.step(dt) > 0.0:
		update()


## The pressures the instruments see, from the FDM now (no integrator: the rate does not change the values).
func update() -> void:
	if not _loaded:
		_load_def()
	var p := Props.get_f("atmosphere/pressure_pa", 101325.0)
	var cas := Props.get_f("fdm/cas_mps")
	var tas := Props.get_f("fdm/tas_mps")
	# Indicated (instrument) airspeed incl. position error, converted back to impact pressure.
	var dkt := position_error_kt(cas / Units.KT, Props.get_f("fdm/flap_deg"))
	var ias := maxf(cas + dkt * Units.KT, 0.0)
	var qc := _qc_from_cas(ias)
	var stat := p + (ALT_STATIC_DP if Props.get_b("systems/alternate_static") else 0.0)
	if Props.get_b("failures/static_blocked") or (Props.get_b("icing/static_blocked") and not Props.get_b("systems/alternate_static")):
		if _static_frozen == 0.0:
			_static_frozen = stat
		stat = _static_frozen
	else:
		_static_frozen = 0.0
	var pitot := p + qc
	if Props.get_b("failures/pitot_blocked") or Props.get_b("icing/pitot_blocked"):
		if _pitot_frozen == 0.0:
			_pitot_frozen = pitot
		pitot = _pitot_frozen
	else:
		_pitot_frozen = 0.0
	Props.set_v("systems/pitot_static/pitot_pa", pitot)
	Props.set_v("systems/pitot_static/static_pa", stat)
	Props.set_v("systems/pitot_static/oat_k", Props.get_f("atmosphere/temperature_k", 288.15) + 0.5 * tas * tas / 1005.0 * 0.8)


static func _qc_from_cas(cas: float) -> float:
	var m := cas / 340.294
	return 101325.0 * (pow(1.0 + 0.2 * m * m, 3.5) - 1.0)


static func _interp(x: float, xs: Array, ys: Array) -> float:
	if x <= xs[0]:
		return ys[0]
	for i in range(1, xs.size()):
		if x <= xs[i]:
			return lerpf(ys[i - 1], ys[i], (x - xs[i - 1]) / (xs[i] - xs[i - 1]))
	return ys[-1]
