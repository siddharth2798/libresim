class_name TurbopropFaults
extends RefCounted
## Engine and propeller failures of a turboprop (EngineTurboprop holds one; PropellerGoverned reads it). The flags come from
## failures/<id> (engine n >= 2: failures/<id>_<n>) through fdm/fdm_turboprop_props.gd; the ids are OPTIONAL entries of
## systems/failure_catalog.gd an aircraft lists in aircraft.json "failures.add".
##   oil_pressure          oil pump or leak: the pressure falls to nothing (OIL_TAU_S). 208B POH p. 3-40 "Loss of oil
##                         pressure": the propeller springs and counterweights drive the blades into feather and the engine
##                         eventually seizes; reduced power prolongs the time. Here: below LOW_PSI the blades creep toward
##                         feather (FEATHER_DEG_S) and the oil-starved time runs at 0.5 + 1.5 x load per second; the power
##                         sags toward half as the bearings go, and at SEIZE_S the gas generator seizes (about 2 min at full
##                         power, 7 min at idle: estimates, no published figure). A seized engine cannot be relit.
##   itt_hot               hot-section damage (burnt nozzle / turbine): the same Ng gives HOT_POWER of the power at
##                         HOT_ITT_K more ITT, so the pilot must pull power back to stay inside 805 C (estimates).
##   prop_governor_fine    the primary governor fails to fine pitch: the blades run to the low-pitch stop and the propeller
##                         overspeeds until the overspeed governor (POH p. 7-59, its own flyweights and oil) holds it at
##                         PropellerGoverned.overspeed_rpm; the power-turbine governor section cuts fuel above np_limit_rpm.
##   prop_governor_coarse  the governor loses its oil supply: the counterweights drive the blades coarse toward feather
##                         (COARSE_DEG_S); the rpm falls and the thrust with it.

const OIL_TAU_S := 6.0
const LOW_PSI_PA := 15.0 * 6894.76  # POH p. 3-32: "if engine oil pressure drops below 15 psi, the propeller should be feathered"
const FEATHER_DEG_S := 0.5
const COARSE_DEG_S := 1.0
const SEIZE_S := 240.0
const HOT_ITT_K := 110.0
const HOT_POWER := 0.8

var oil_pressure := false
var itt_hot := false
var gov_fine := false
var gov_coarse := false
var starved_s := 0.0  # oil-starved running, load-weighted seconds (saved with the engine)
var seized := false


## Oil-pressure target factor (0 with the oil gone).
func oil_factor() -> float:
	return 0.0 if oil_pressure else 1.0


func starved(oil_press_pa: float) -> bool:
	return oil_pressure and oil_press_pa < LOW_PSI_PA


## Advances the oil-starved time of a running engine at gas-power load `load` (0..1).
func update(dt: float, running: bool, oil_press_pa: float, load: float) -> void:
	if running and starved(oil_press_pa):
		starved_s += dt * (0.5 + 1.5 * clampf(load, 0.0, 1.0))
		if starved_s >= SEIZE_S:
			seized = true


func power_factor() -> float:
	var k := HOT_POWER if itt_hot else 1.0
	return k * (1.0 - 0.5 * clampf(starved_s / SEIZE_S, 0.0, 1.0))


func itt_add_k() -> float:
	return (HOT_ITT_K if itt_hot else 0.0) + 60.0 * clampf(starved_s / SEIZE_S, 0.0, 1.0)


## Blade target and rate the failure imposes, or [] when the governor works: [deg, deg/s] (the fails-fine case is a
## governor at the overspeed setting: PropellerGoverned).
func blade_drift(oil_press_pa: float, feather_deg: float) -> Array:
	if gov_coarse:
		return [feather_deg, COARSE_DEG_S]
	if starved(oil_press_pa):
		return [feather_deg, FEATHER_DEG_S]
	return []
