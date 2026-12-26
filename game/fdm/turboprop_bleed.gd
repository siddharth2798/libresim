class_name TurbopropBleed
extends RefCounted
## What an EngineTurboprop pays for the air taken from it or kept from it, and the fuel it burns at idle. Data: config.json
## engines[] (the numbers and their sources: game/aircraft/c208/config.json _doc.engine); every key defaults to "no effect".
##   Inertial separator BYPASS: bypass_power (share of the gas power left), bypass_itt_k.
##   Cabin bleed heat ON: cabin_heat_ftlb [standing, flying] (torque lost at the rated rpm; the loss grows from the first to the
##   second by HEAT_CLIMB_MPS and fades out toward idle, where there is little power to lose), cabin_heat_itt_k,
##   cabin_heat_fuel_kgs (extra fuel at the same torque), cabin_heat_start_k (extra heat at a light-off).
##   Idle fuel: fuel_idle_kgs on top of the straight-line core flow at LOW IDLE, falling to nothing at fuel_idle_end_ng.

const FTLB := 1.3558179  # N m
const HEAT_CLIMB_MPS := 45.0  # about 87 KTAS: the climb figure applies from here
const HEAT_FULL_POWER := 0.4  # share of the rated power from which the whole loss applies
const IDLE_FUEL_MAX := 1.5  # the idle fuel below idle speed, during the start, over that at LOW IDLE

var sep_power: float
var sep_itt_k: float
var heat_w: Array  # W lost [standing, flying]
var heat_itt_k: float
var heat_fuel_kgs: float
var heat_start_k: float
var rated_w: float
var idle_kgs: float
var idle_from: float
var idle_end: float


func _init(cfg: Dictionary, rated: float, rpm_ref: float, ng_low_idle: float) -> void:
	rated_w = rated
	sep_power = cfg.get("bypass_power", 0.97)
	sep_itt_k = cfg.get("bypass_itt_k", 10.0)
	heat_w = (cfg.get("cabin_heat_ftlb", [0.0, 0.0]) as Array).map(func(t): return float(t) * FTLB * rpm_ref * TAU / 60.0)
	heat_itt_k = cfg.get("cabin_heat_itt_k", 0.0)
	heat_fuel_kgs = cfg.get("cabin_heat_fuel_kgs", 0.0)
	heat_start_k = cfg.get("cabin_heat_start_k", 0.0)
	idle_kgs = cfg.get("fuel_idle_kgs", 0.0)
	idle_from = ng_low_idle
	idle_end = maxf(cfg.get("fuel_idle_end_ng", 0.8), ng_low_idle + 0.01)


## Share of the full cabin heat loss at this gas power.
func _heat_share(gas_w: float) -> float:
	return clampf(gas_w / (HEAT_FULL_POWER * rated_w), 0.0, 1.0)


## Gas power (W) the cabin heat takes at the full loss.
func heat_loss(airspeed: float) -> float:
	return lerpf(heat_w[0], heat_w[1], clampf(airspeed / HEAT_CLIMB_MPS, 0.0, 1.0))


## Gas power the lever's top adds to keep the rating with the heat on.
func heat_makeup(heat: bool, airspeed: float) -> float:
	return heat_loss(airspeed) if heat else 0.0


## K added to the heat of a light-off.
func start_k(heat: bool) -> float:
	return heat_start_k if heat else 0.0


## Gas power left from `gas_w` with the separator in BYPASS (`sep`) and the cabin heat ON (`heat`).
func net(gas_w: float, sep: bool, heat: bool, airspeed: float) -> float:
	var w := gas_w * (sep_power if sep else 1.0)
	return w - heat_loss(airspeed) * _heat_share(w) if heat else w


## K over the plain ITT.
func itt_k(sep: bool, heat: bool) -> float:
	return (sep_itt_k if sep else 0.0) + (heat_itt_k if heat else 0.0)


## Fuel (kg/s, before the density correction) on top of the straight line through power and core speed.
func extra_fuel(ngc: float, gas_w: float, heat: bool) -> float:
	var idle := idle_kgs * clampf((idle_end - ngc) / (idle_end - idle_from), 0.0, IDLE_FUEL_MAX)
	return idle + (heat_fuel_kgs * _heat_share(gas_w) if heat else 0.0)
