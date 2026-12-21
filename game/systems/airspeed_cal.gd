class_name AirspeedCal
extends RefCounted
## An aircraft's airspeed calibration: KIAS - KCAS (kt) by KCAS and flap angle, from aircraft.json "systems.pitot_static":
##   "pos_err_kcas": [...], "pos_err_dkt": [...]  flaps up (or all flap settings)
##   "pos_err_flaps": [{"deg": 10, "kcas": [...], "dkt": [...]}, ...]  optional tables for flaps down, blended by flap angle
## The book table is the whole installed error, angle of attack included, so nothing is added on top of it. Without a
## table there is no position error. Used by the instruments (systems/pitot_static.gd) and by the speed limits, which are
## in KIAS (fdm/damage.gd).

var _tables: Array = []  # [{deg, kcas, dkt}] sorted by deg, flaps-up table first at 0


static func for_def(def: AircraftDef) -> AirspeedCal:
	var cal := AirspeedCal.new()
	var ps: Dictionary = def.section("systems").get("pitot_static", {}) if def else {}
	var kcas: Array = ps.get("pos_err_kcas", [])
	if kcas.is_empty():
		return cal
	cal._tables.append({"deg": 0.0, "kcas": kcas, "dkt": ps.get("pos_err_dkt", [])})
	for t in ps.get("pos_err_flaps", []):
		cal._tables.append({"deg": float(t["deg"]), "kcas": t["kcas"], "dkt": t["dkt"]})
	cal._tables.sort_custom(func(a, b): return a["deg"] < b["deg"])
	return cal


## KIAS - KCAS (kt) at this KCAS and flap angle: the flap tables either side, blended linearly.
func error_kt(kcas: float, flap_deg: float) -> float:
	if _tables.is_empty() or kcas <= 20.0:
		return 0.0
	var lo: Dictionary = _tables[0]
	var hi: Dictionary = lo
	for t in _tables:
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


## Indicated airspeed (kt) at this KCAS and flap angle.
func kias(kcas: float, flap_deg: float) -> float:
	return maxf(kcas + error_kt(kcas, flap_deg), 0.0)


static func _interp(x: float, xs: Array, ys: Array) -> float:
	if x <= xs[0]:
		return ys[0]
	for i in range(1, xs.size()):
		if x <= xs[i]:
			return lerpf(ys[i - 1], ys[i], (x - xs[i - 1]) / (xs[i] - xs[i - 1]))
	return ys[-1]
