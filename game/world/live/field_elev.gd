class_name FieldElev
extends RefCounted
## Aerodrome elevation by ICAO (or ident), from airports.json parsed once per run. 0 for an unknown code or
## without the data (a clean checkout). Used where the weather is set relative to the departure aerodrome
## (LiveApply: the cloud base on the start screen is a height above the field, weather/cloud_base_ft is AMSL).

static var _elev := {}  # code -> elevation in m


static func m(code: String) -> float:
	if _elev.is_empty():
		var list: Variant = Paths.load_json("airports.json") if FileAccess.file_exists(Paths.data("airports.json")) else null
		for a in (list if list is Array else []):
			if a is Dictionary:
				var id := str(a.get("icao", "")) if str(a.get("icao", "")) != "" else str(a.get("ident", ""))
				_elev[id] = float(a.get("elev_m", 0.0))
		if _elev.is_empty():
			_elev["-"] = 0.0
	return float(_elev.get(code, 0.0))


static func ft(code: String) -> float:
	return Units.m_to_ft(m(code))
