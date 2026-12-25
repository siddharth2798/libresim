class_name Altimetry
extends RefCounted
## The altitude an altimeter set to the local QNH shows, from the true altitude and the air in the property tree
## (environment/station_m, environment/delta_t; AtmosphereISA.altimeter_m). For the readouts outside the cockpit (flight-data bar,
## pause screen, ATC), so they agree with the gauges on a warm or cold day. Worked out from fdm/alt_m, which a replay records.


## Metres.
static func shown_m() -> float:
	return AtmosphereISA.altimeter_m(Props.get_f("fdm/alt_m"), Props.get_f("environment/station_m", NAN), Props.get_f("environment/delta_t"))


static func shown_ft() -> float:
	return Units.m_to_ft(shown_m())


## True altitude (m) at which that altimeter will read `ind` m at `p` (ENU m), in the weather set now (weather/temp_c): for an
## air start at a planned altitude, before the weather node has run.
static func true_at(ind: float, p: Vector2) -> float:
	return AtmosphereISA.true_m(ind, FieldElev.around(p), Props.get_f("weather/temp_c", 15.0) - 15.0)
