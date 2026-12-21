class_name AtcAerodrome
extends RefCounted
## What ATC says relative to the aerodrome: altitudes that clear the field (w.apt_elev_m, AtcWorld), the
## transition altitude, the field's own temperature and the cloud height above it, and one-way runway rules.
## Per-aerodrome data: atc/facilities.json "transition_altitude_ft" (AIP ENR 1.7 §7) and "runway_rules"
## (AIP AD 2.20, e.g. Leh: land 07, take off 25). Sources: docs/knowledge/cpl/FINDINGS.md F-01, F-02, F-07, F-08, F-15.

const LAPSE := 0.0065         # K/m: weather/temp_c is the sea-level value (weather.gd), the field is cooler
const VFR_ABOVE_FT := 1500.0  # VFR departure "not above": the 500 ft step above circuit height + 500 (2000 at sea level)
const APPROACH_ABOVE_FT := 2500.0  # airline approach and go-around altitude: the 500 ft step above (3000 at sea level)
const INITIAL_ABOVE_FT := 4500.0   # airline initial climb: the 1000 ft step above (5000 at sea level), at most the TA
const CLIMB_FL := 100         # "climb flight level 100" after the handover, raised where the TA is higher
const TA_MIN_FT := 4000.0     # no TA in India is lower (AIP ENR 1.7 §2.1.1)
const TA_DEFAULT_FT := 6000.0 # an aerodrome missing from the table: the usual value of the region
const NONE := {}              # no rule (read only; runway_allowed runs at the snapshot rate, 4 Hz)


static func elev_ft(w: Dictionary) -> float:
	return Units.m_to_ft(float(w.get("apt_elev_m", 0.0)))


static func round_up(ft: float, step: float) -> float:
	return ceilf(ft / step - 1e-6) * step


## The next multiple of `step` above `ft` (1500 -> 2000, 1540 -> 2000, 2000 -> 2500).
static func step_above(ft: float, step: float) -> float:
	return (floorf(ft / step + 1e-6) + 1.0) * step


## "Climb not above ..." in a VFR clearance: more than 1500 ft above the field, a multiple of 500 ft.
static func vfr_limit_ft(w: Dictionary) -> float:
	return step_above(elev_ft(w) + VFR_ABOVE_FT, 500.0)


## Airline "descend ... cleared ILS approach" and "climb straight ahead ..." altitude.
static func approach_ft(w: Dictionary) -> float:
	return step_above(elev_ft(w) + APPROACH_ABOVE_FT, 500.0)


## Airline initial climb in the departure clearance: an altitude, so never above the TA.
static func initial_ft(w: Dictionary) -> float:
	return minf(step_above(elev_ft(w) + INITIAL_ABOVE_FT, 1000.0), transition_altitude_ft(w))


## The climb after the handover, as a flight level: FL100, or the first level 2000 ft above the TA where that is
## higher (a flight level is only used above the TA; the transition layer is at least 1000 ft).
static func climb_fl(w: Dictionary) -> int:
	return maxi(CLIMB_FL, int(round_up(transition_altitude_ft(w) + 2000.0, 1000.0) / 100.0))


## Transition altitude in feet: the aerodrome's from the table, else the region's usual one (never below the field).
static func transition_altitude_ft(w: Dictionary) -> float:
	var table: Dictionary = AtcFacilities.config().get("transition_altitude_ft", {})
	var icao := str(w.get("apt", ""))
	if table.has(icao):
		return maxf(float(table[icao]), TA_MIN_FT)
	return maxf(TA_DEFAULT_FT, round_up(elev_ft(w) + 4000.0, 1000.0))


## Transition level (F-11): the lowest flight level, in 500 ft steps, at least TL_LAYER_FT above the TA on today's QNH (D4444
## 4.10.2: the ATS unit sets it from QNH; India publishes only the TA). A flight level's altitude is its pressure height plus
## FT_PER_HPA x (QNH - 1013), with QNH in whole hPa as reported (1013 counts as standard). VABB (TA 6000) on 1013: FL70; on 995: FL75.
const TL_LAYER_FT := 1000.0
const FT_PER_HPA := 27.0


static func transition_level_fl(w: Dictionary) -> int:
	var shift := FT_PER_HPA * (floorf(float(w.get("qnh", 1013.0)) + 1e-6) - 1013.0)
	return int(ceilf((transition_altitude_ft(w) + TL_LAYER_FT - shift) / 500.0 - 1e-6)) * 5


## Observation time of the ATIS, UTC "hhmm": the sim's IST hour (w.time_h) less 5.5 h, rounded down to the half hour (Indian
## aerodromes observe at :00 and :30).
static func obs_time(w: Dictionary) -> String:
	var half := int(floorf(fposmod(float(w.get("time_h", 12.0)) - 5.5, 24.0) * 2.0 + 1e-6))
	return "%02d%02d" % [half / 2, (half % 2) * 30]


## The air temperature at the aerodrome (ATIS, tower): the sea-level weather value less the lapse to the field.
static func field_temp_c(w: Dictionary) -> float:
	return float(w.get("temp", 15.0)) - LAPSE * float(w.get("apt_elev_m", 0.0))


## Cloud base as reported: height above the aerodrome, rounded down to 100 ft (weather/cloud_base_ft is AMSL).
static func cloud_height_ft(w: Dictionary) -> float:
	var h := float(w.get("cloud_base_ft", 3000.0)) - elev_ft(w)
	return maxf(floorf(h / 100.0 + 1e-6) * 100.0, 0.0)


## May runway end `ident` be used for `use` ("land" | "takeoff") at `icao`? Only an aerodrome listed in
## facilities.json runway_rules restricts it; "07" allows 07, 07L and 07R.
static func runway_allowed(icao: String, use: String, ident: String) -> bool:
	var rules: Dictionary = AtcFacilities.config().get("runway_rules", NONE)
	var rule: Dictionary = rules.get(icao, NONE)
	if not rule.has(use):
		return true
	for r in rule[use]:
		if ident.begins_with(str(r)):
			return true
	return false
