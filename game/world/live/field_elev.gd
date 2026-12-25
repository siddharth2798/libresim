class_name FieldElev
extends RefCounted
## Aerodrome elevation by ICAO (or ident), from airports.json parsed once per run. 0 for an unknown code or
## without the data (a clean checkout). Used where the weather is set relative to the departure aerodrome
## (LiveApply: the cloud base on the start screen is a height above the field, weather/cloud_base_ft is AMSL).

static var _elev := {}  # code -> elevation in m
static var _fields := PackedVector3Array()  # x, y (ENU m), elevation of the aerodromes that can stand for a QNH station


static func m(code: String) -> float:
	_load()
	return float(_elev.get(code, 0.0))


static func _load() -> void:
	if not _elev.is_empty():
		return
	var list: Variant = Paths.load_json("airports.json") if FileAccess.file_exists(Paths.data("airports.json")) else null
	for a in (list if list is Array else []):
		if a is Dictionary:
			var id := str(a.get("icao", "")) if str(a.get("icao", "")) != "" else str(a.get("ident", ""))
			_elev[id] = float(a.get("elev_m", 0.0))
			if str(a.get("type", "")) != "heliport" and float(a.get("elev_m", 0.0)) > 0.0:  # many helipads have no elevation (0)
				_fields.append(Vector3(float(a.get("x", 0.0)), float(a.get("y", 0.0)), float(a.elev_m)))
	if _elev.is_empty():
		_elev["-"] = 0.0


## Elevation (m) of the aerodrome the QNH at `p` (ENU m) stands for: that of a field at the field itself, and a smooth blend
## (weights 1 / distance^4) between fields, so the altimeter never jumps where another field becomes the nearest. 0 without data.
static func around(p: Vector2) -> float:
	_load()
	return blend(_fields, p)


## The aerodromes with a known elevation, no heliports: x, y (ENU m), elevation. Empty without data.
static func fields() -> PackedVector3Array:
	_load()
	return _fields


static func blend(fields: PackedVector3Array, p: Vector2) -> float:
	var sum := 0.0
	var weights := 0.0
	for f in fields:
		var w := 1.0 / maxf(pow(p.distance_squared_to(Vector2(f.x, f.y)), 2.0), 1.0)
		sum += w * f.z
		weights += w
	return sum / weights if weights > 0.0 else 0.0


static func ft(code: String) -> float:
	return Units.m_to_ft(m(code))
