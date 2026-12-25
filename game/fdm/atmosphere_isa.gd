class_name AtmosphereISA
extends RefCounted
## International Standard Atmosphere (troposphere) with temperature offset and
## sea-level pressure (QNH). Heights are geometric metres MSL (geopotential
## difference ignored below 4 km: < 0.1 %).

const T0 := 288.15
const P0 := 101325.0
const L := 0.0065
const R := 287.053
const G0 := 9.80665
const GAMMA := 1.4
const EXP := G0 / (R * L)  # 5.2559

var delta_t := 0.0     # K, ISA deviation (hot Pune afternoon ~ +15)
var humidity_k := 0.0  # virtual-temperature extra, applied to density only (not to the temperature icing reads)
var qnh_pa := P0       # sea-level pressure
## Elevation (m) of the station the QNH was measured at. Up to there QNH is reduced through the ISA (that is what QNH means, so
## the altimeter reads the elevation on the ground); above it the pressure falls through the real air, slower when it is warm: a
## warm day's altimeter under-reads and a cold day's over-reads (F-03). NAN = heights are pressure altitudes (book cards, FDM rigs).
var station_m := NAN

# outputs of update()
var temperature := T0  # K
var pressure := P0     # Pa
var density := 1.225   # kg/m^3
var sound_speed := 340.294


func update(h: float) -> void:
	var t_std := T0 - L * h
	temperature = t_std + delta_t
	pressure = qnh_pa * pow(1.0 - L * altimeter_m(h, station_m, delta_t) / T0, EXP)
	density = pressure / (R * (temperature + maxf(humidity_k, 0.0)))
	sound_speed = sqrt(GAMMA * R * temperature)


## What an altimeter set to the QNH reads (m) at true altitude `h`, with the station at `station` and the air `dt` K off the ISA.
## Hydrostatics above the station: p = p_s ((T0 + dt - L h) / (T0 + dt - L s))^EXP, with p_s = QNH ((T0 - L s) / T0)^EXP. The
## exponents cancel in the altimeter's own formula, which leaves the height above the station times the ratio of ISA to real
## temperature there: about 4 % per 10 K. NAN station: h itself.
static func altimeter_m(h: float, station: float, dt: float) -> float:
	if is_nan(station):
		return h
	var ts := T0 - L * station
	return station + (h - station) * ts / maxf(ts + dt, 1.0)


## The true altitude (m) at which that altimeter reads `ind`.
static func true_m(ind: float, station: float, dt: float) -> float:
	if is_nan(station):
		return ind
	var ts := T0 - L * station
	return station + (ind - station) * maxf(ts + dt, 1.0) / ts


## Pressure altitude (m) for a static pressure, standard datum.
static func pressure_altitude(p: float) -> float:
	return T0 / L * (1.0 - pow(p / P0, 1.0 / EXP))


## Indicated altitude for an altimeter set to kollsman_pa.
static func indicated_altitude(p: float, kollsman_pa: float) -> float:
	return T0 / L * (1.0 - pow(p / kollsman_pa, 1.0 / EXP))


## Virtual-temperature increment (K) from a dew point. 36/19 C at 1013 hPa is about +2.5 K.
static func virtual_extra_k(temp_c: float, dew_c: float, p_hpa: float) -> float:
	var e := minf(6.112 * exp(17.67 * dew_c / (dew_c + 243.5)), p_hpa * 0.5)
	var w := 0.622 * e / maxf(p_hpa - e, 1.0)
	return (temp_c + 273.15) * 0.608 * w


static func density_altitude(rho: float) -> float:
	return T0 / L * (1.0 - pow(rho / 1.225, 1.0 / (EXP - 1.0)))


## Calibrated airspeed from impact pressure (subsonic, compressible).
static func cas_from_qc(qc: float) -> float:
	return 340.294 * sqrt(5.0 * (pow(qc / P0 + 1.0, 2.0 / 7.0) - 1.0))


## Mach number of calibrated airspeed `cas` (m/s) at static pressure `p` (Pa): the inverse of cas_at_mach. Only the pressure matters
## (the sound speed cancels), so a Mach target converts to the same CAS at any temperature.
static func mach_from_cas(cas: float, p: float) -> float:
	var qc := P0 * (pow(1.0 + 0.2 * pow(cas / 340.294, 2.0), 3.5) - 1.0)
	return sqrt(5.0 * (pow(qc / maxf(p, 1.0) + 1.0, 2.0 / 7.0) - 1.0))


## Calibrated airspeed (m/s) of Mach `m` at static pressure `p` (Pa).
static func cas_at_mach(m: float, p: float) -> float:
	return cas_from_qc(p * (pow(1.0 + 0.2 * m * m, 3.5) - 1.0))
