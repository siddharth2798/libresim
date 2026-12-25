class_name TurbopropStart
extends RefCounted
## What cranks and cools an EngineTurboprop from outside its gas path: the starter against the bus voltage, the ram air that
## turns the gas generator in flight, and the oil cooler with its thermostat. Pure functions; numbers from the 208B POH where
## it gives them (docs/knowledge/aircraft/c208_abnormal.md), the rest estimates marked so.

const STARTER_VOLTS := 21.0  # bus volts while cranking on a charged battery: the config's ng_starter belongs to this
const STARTER_MIN := 0.5  # share of ng_starter left on a nearly dead battery
const WINDMILL_NG := 0.17  # Ng (fraction) the ram air holds at 100 m/s with the fire out (estimate: about 9 % at 100 KIAS)
const AIRSTART_MPS := 47.0  # from here (about 91 kt true; POH 3-12: 100 KIAS or more) the ram air can carry a relight up to idle
const AIRSTART_SLOWER := 2.0  # without the starter the engine takes this much longer to idle (estimate)
const OIL_THERMO_K := 350.0  # 77 C: the thermostat opens the cooler (POH 2-9 recommends 74-80 C)
const OIL_COOLER := 0.4  # share of the heat above that the cooler lets through (estimate: 99 C limit kept at ISA + 25)


## Ng the starter reaches at this bus voltage: a weak battery cranks slower, so the light-off comes hotter (POH 2-7: 24 V
## before a battery start).
static func starter_ng(ng_starter: float, volts: float) -> float:
	return ng_starter * clampf(volts / STARTER_VOLTS, STARTER_MIN, 1.0)


## How much hotter the light-off is on a weak battery: less air goes through the slower gas generator (estimate).
static func weak_heat(volts: float) -> float:
	return clampf(STARTER_VOLTS / maxf(volts, 1.0), 1.0, 2.0)


## Ng of a gas generator windmilling at this airspeed.
static func windmill_ng(airspeed: float) -> float:
	return clampf(airspeed / 100.0, 0.0, 1.0) * WINDMILL_NG


static func airstart_ok(airspeed: float) -> bool:
	return airspeed >= AIRSTART_MPS


## Settled oil temperature: heat over the outside air as before up to the thermostat, then the cooler takes most of the rest.
static func oil_target(t_amb: float, load: float, ng: float) -> float:
	var raw := t_amb + (45.0 + 30.0 * load) * clampf(ng / 0.5, 0.0, 1.0)
	return raw if raw < OIL_THERMO_K else OIL_THERMO_K + (raw - OIL_THERMO_K) * OIL_COOLER


## The share of the power lever's top that makes up for the inertial separator: only the last tenth of the travel, where the
## pilot pushes for the rating. Below it the fuel control holds Ng, and BYPASS costs torque (POH 4-14 check, 25 ft-lb at 400).
static func separator_makeup(throttle: float) -> float:
	return smoothstep(0.9, 1.0, throttle)
