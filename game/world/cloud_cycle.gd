class_name CloudCycle
extends RefCounted
## Cloud behaviour through the day (docs/CLOUD-PLAN.md C4), pure functions of the sim clock and the weather settings,
## so a place and time always give the same sky and everything holds while paused or replaying (the clock holds).
## - Cover: the cover setting is the most a cumulus day reaches. With convection, cover sinks to (1 - DEPTH) of it
##   while the ground is cold and grows back with the heating, LAG_H hours behind the sun (afternoon peak). Decks
##   (cover 0.7 to 0.85 and above fade out of it) and still air (no convection) do not cycle.
## - Base: the lifting condensation level, LCL_M_PER_C metres per degree of temperature minus dew point. The
##   afternoon widens the spread by SPREAD_RISE_C, so convective bases rise by up to that LCL step.
## - Cell life: each cumulus cell's top rises and sinks over LIFE_S seconds (phase from the shape map's alpha,
##   CloudShape), by at most LIFE_DEPTH of its top, on the storm clock (environment/storm_clock_s, saved and held).
## Rendering and physics read cover_now() / base_now_m() instead of the raw settings; the menus keep the settings.

const DEPTH := 0.45
const LAG_H := 1.5
const LCL_M_PER_C := 125.0
const SPREAD_RISE_C := 3.0
const LIFE_S := 2400.0
const LIFE_DEPTH := 0.35


## LCL height above the ground (m) for a temperature and dew point (deg C): about 125 m per degree of spread.
static func lcl_agl_m(temp_c: float, dewpoint_c: float) -> float:
	return maxf(temp_c - dewpoint_c, 0.0) * LCL_M_PER_C


## How much the day cycles a sky of this cover and convection (0 decks / still air .. 1 full convection, broken cover).
static func weight(cover: float, convection: float) -> float:
	return clampf(convection, 0.0, 1.0) * (1.0 - smoothstep(0.7, 0.85, cover))


## Effective cover for the setting and the lagged heating (0..1, CloudConvection.heating of the sun LAG_H ago).
static func cover_eff(cover: float, convection: float, heat_lag: float) -> float:
	return cover * (1.0 - DEPTH * weight(cover, convection) * (1.0 - clampf(heat_lag, 0.0, 1.0)))


## Effective base (m AMSL): the set base, raised in the afternoon by the LCL of the wider spread.
static func base_eff_m(base_m: float, cover: float, convection: float, heat_lag: float) -> float:
	return base_m + lcl_agl_m(SPREAD_RISE_C, 0.0) * weight(cover, convection) * clampf(heat_lag, 0.0, 1.0)


## A cell's life 0 (decayed, top low) .. 1 (mature, top high) at storm clock t_s, cell phase 0..1.
static func life(phase: float, t_s: float) -> float:
	return 0.5 + 0.5 * sin(TAU * (t_s / LIFE_S + phase))


## How far tops sink when a cell decays (share of its top), for this sky.
static func life_amp(cover: float, convection: float) -> float:
	return LIFE_DEPTH * weight(cover, convection)


## Heating LAG_H hours before time_h (IST) on day `day` at lat / lon (0..1).
static func heat_lag_at(time_h: float, day: float, lat: float, lon: float) -> float:
	return CloudConvection.heating(rad_to_deg(SkyTime.sun_position(time_h - LAG_H, day, lat, lon).x))


## heat_lag_at for the sim's place and time.
static func heat_lag_now() -> float:
	var site := SkySite.latlon()
	return heat_lag_at(Props.get_f("weather/time_h", 10.0), Props.get_f("weather/day_of_year", 45.0), site.x, site.y)


static func cover_now() -> float:
	var cover := Props.get_f("weather/cloud_cover")
	return cover_eff(cover, Props.get_f("weather/convection"), heat_lag_now())


static func base_now_m() -> float:
	var base := Units.ft_to_m(Props.get_f("weather/cloud_base_ft", 4500.0))
	return base_eff_m(base, Props.get_f("weather/cloud_cover"), Props.get_f("weather/convection"), heat_lag_now())


## (storm clock s, life amplitude) for CloudField.density and the shader's life_t / life_amp.
static func life_now() -> Vector2:
	return Vector2(Props.get_f("environment/storm_clock_s"), life_amp(Props.get_f("weather/cloud_cover"), Props.get_f("weather/convection")))
