class_name ChallengeSetup
extends RefCounted
## The setup of a challenge in real terms (training/challenges.json "setup"), resolved into the flat setup the session takes,
## and the facts about it that texts and expressions can name.
##   wind  {head_kt, cross_kt, side "left" | "right"}: the steady wind as a pilot says it, a headwind (negative: tailwind) and a
##         crosswind that comes from `side` of the runway. Becomes wind_dir_deg (from the runway's TRUE heading, whole degrees)
##         and wind_kt (to 0.5 kt). An explicit wind_dir_deg / wind_kt still works and may not be given beside it.
##   da_ft the density altitude at the threshold the air should have, in ft. Becomes temp_c (to 0.1 C, the SEA-LEVEL
##         temperature the flight model takes: weather.gd delta_t = temp_c - 15) from the field elevation and qnh_hpa, with
##         the same AtmosphereISA the FDM uses. Not together with temp_c.
##   temp_c and qnh_hpa are always in the result: a challenge that does not state one gets the game default (Session.DEFAULT),
##         never the pilot's own Free-flight value (Session.begin_lesson only overrides the keys a setup sets).
## Facts (numbers unless noted): airport and runway (texts), the numeric setup values (FACT_KEYS), plus headwind_kt (steady wind, + head), xwind_kt (>= 0),
## gust_xwind_kt, wind_side ("left" | "right" | "none", text), lee_side (text), runway_m, runway_width_m, runway_hdg (deg true),
## elev_m, elev_ft, sigma (air density ratio at the threshold), da_ft (density altitude, ft), temp_field_c (air temperature at
## the threshold), tas_pct (true airspeed over indicated, per cent).
## Pure functions; problems go to `errs`.

const RHO0 := 1.225
const WIND_STEP_KT := 0.5
const TEMP_STEP_C := 0.1
const FACT_KEYS := ["wind_dir_deg", "wind_kt", "gust_kt", "temp_c", "qnh_hpa", "air_ft", "air_nm", "air_kt", "time_h", "turbulence", "visibility_m", "cloud_base_ft"]


## The air at `elev_m` for a sea-level temperature and QNH: {sigma, da_ft, temp_field_c}.
static func air(elev_m: float, temp_c: float, qnh_hpa: float) -> Dictionary:
	var a := AtmosphereISA.new()
	a.delta_t = temp_c - 15.0
	a.qnh_pa = qnh_hpa * 100.0
	a.update(elev_m)
	return {"sigma": a.density / RHO0, "da_ft": Units.m_to_ft(AtmosphereISA.density_altitude(a.density)), "temp_field_c": a.temperature - 273.15}


## The sea-level temperature (C, to TEMP_STEP_C) that gives density altitude `da_ft` at `elev_m` with `qnh_hpa`.
static func temp_for_density_altitude(da_ft: float, elev_m: float, qnh_hpa: float) -> float:
	var rho := RHO0 * pow(1.0 - AtmosphereISA.L * Units.ft_to_m(da_ft) / AtmosphereISA.T0, AtmosphereISA.EXP - 1.0)
	var t_std := AtmosphereISA.T0 - AtmosphereISA.L * elev_m
	var p := qnh_hpa * 100.0 * pow(t_std / AtmosphereISA.T0, AtmosphereISA.EXP)
	var t_air := p / (AtmosphereISA.R * rho)
	return snappedf(15.0 + (t_air - t_std), TEMP_STEP_C)


## The wind direction (from, deg true, whole degrees) and speed of a wind block on a runway of true heading `hdg`.
static func wind_from_block(w: Dictionary, hdg: float) -> Dictionary:
	var head := float(w.get("head_kt", 0.0))
	var cross := absf(float(w.get("cross_kt", 0.0)))
	var sgn := -1.0 if str(w.get("side", "right")) == "left" else 1.0
	return {"wind_dir_deg": fposmod(roundf(hdg + sgn * rad_to_deg(atan2(cross, head))), 360.0),
		"wind_kt": snappedf(sqrt(head * head + cross * cross), WIND_STEP_KT)}


## {setup: the flat setup, facts: {name: number or text}} for a raw setup and the runway `rw` ({hdg, elev, length, width} or {}).
static func resolve(raw: Dictionary, rw: Dictionary, errs: Array, where: String) -> Dictionary:
	var s := raw.duplicate(true)
	var w = s.get("wind", null)
	var da_target = s.get("da_ft", null)
	s.erase("wind")
	s.erase("da_ft")
	if w != null:
		if s.has("wind_dir_deg") or s.has("wind_kt"):
			errs.append("%s: setup gives wind {head_kt, cross_kt, side} and also wind_dir_deg / wind_kt: use one" % where)
		elif not w is Dictionary or not w.has("head_kt") or not w.has("cross_kt") or not str(w.get("side", "")) in ["left", "right"]:
			errs.append("%s: setup wind must be {head_kt, cross_kt, side: left | right}, found %s" % [where, str(w)])
		elif float(w.cross_kt) < 0.0:
			errs.append("%s: setup wind cross_kt is a size (>= 0): the side says which way" % where)
		elif rw.is_empty():
			errs.append("%s: setup wind {head_kt, cross_kt} needs the runway %s %s, which is not in the runway data" % [where, raw.get("airport", "?"), raw.get("runway", "?")])
		else:
			s.merge(wind_from_block(w, true_hdg(rw)), true)
	if not s.has("qnh_hpa"):
		s.qnh_hpa = float(Session.DEFAULT.qnh_hpa)
	if da_target != null:
		if s.has("temp_c"):
			errs.append("%s: setup gives da_ft and temp_c: use one (da_ft works temp_c out)" % where)
		elif rw.is_empty():
			errs.append("%s: setup da_ft needs the runway elevation: the runway is not in the runway data" % where)
		else:
			s.temp_c = temp_for_density_altitude(float(da_target), float(rw.elev), float(s.qnh_hpa))
	if not s.has("temp_c"):
		s.temp_c = float(Session.DEFAULT.temp_c)
	return {"setup": s, "facts": facts(s, rw)}


static func facts(s: Dictionary, rw: Dictionary) -> Dictionary:
	var f := {"airport": str(s.get("airport", "")), "runway": str(s.get("runway", ""))}  # texts
	for k in FACT_KEYS:
		if s.has(k) and (s[k] is float or s[k] is int):
			f[k] = float(s[k])
	if rw.is_empty():
		return f
	var hdg := true_hdg(rw)
	var rel := deg_to_rad(float(s.get("wind_dir_deg", hdg)) - hdg)
	var kt := float(s.get("wind_kt", 0.0))
	var gust := float(s.get("gust_kt", 0.0))
	f.headwind_kt = tidy(kt * cos(rel))
	f.xwind_kt = tidy(absf(kt * sin(rel)))
	f.gust_xwind_kt = tidy(absf(maxf(gust, kt) * sin(rel)))
	var side := "none" if f.xwind_kt < 0.5 else ("right" if sin(rel) > 0.0 else "left")
	f.wind_side = side
	f.lee_side = "left" if side == "right" else ("right" if side == "left" else "none")
	f.runway_m = float(rw.length)
	f.runway_width_m = float(rw.get("width", 0.0))
	f.runway_hdg = hdg
	f.elev_m = float(rw.elev)
	f.elev_ft = Units.m_to_ft(float(rw.elev))
	var a := air(float(rw.elev), float(s.get("temp_c", 15.0)), float(s.get("qnh_hpa", 1013.25)))
	f.sigma = a.sigma
	f.da_ft = a.da_ft
	f.temp_field_c = a.temp_field_c
	f.tas_pct = (1.0 / sqrt(a.sigma) - 1.0) * 100.0
	return f


## The runway's TRUE heading: rw.hdg is the runways.json grid azimuth (core/mag_field.gd), rw.thr where it is.
static func true_hdg(rw: Dictionary) -> float:
	return MagField.true_from_grid(float(rw.hdg), rw.get("thr", Vector2.ZERO))


static func tidy(x: float) -> float:
	return roundf(x * 100.0) / 100.0
