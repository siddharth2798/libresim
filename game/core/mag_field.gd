class_name MagField
## The Earth's magnetic field and the map's grid convergence over the region, for every true and magnetic direction the
## pilot sees (docs/USAGE.md "North references").
## North references: the world frame (the FDM heading and track, maps, runways.json heading_true, ils.json course_true,
## every ENU bearing) is GRID north of one Transverse Mercator projection centred at 18.75 N 73.40 E (Geo, tools/common.py).
##   true     = grid + convergence      (convergence ~ (lon - 73.40) * sin(lat), + east of 73.40)
##   magnetic = true - variation         (variation east +, WMM sign)
##   magnetic = grid + grid_to_mag_deg()
## Variation and dip: WMM 2025 at 2026.97 (docs/knowledge/cpl/FINDINGS.md F-04) at the region's airports. Between them,
## inverse-distance weighting (power 2): exact at each airport, never outside the table's range (no overshoot from a fit
## through seven points that cover 26 degrees of latitude), and smooth in between; at Delhi it gives about 1.0 E and 38 deg dip.
## A coarse grid would need values the table does not have. Dip at Pune and Goa is interpolated by latitude from the others.
## World-position lookups (at(), the *_at helpers) are cached per CELL_M square, computed at the cell centre (the same value
## whatever path reached it): an instrument at 30 Hz pays one dictionary lookup, no allocation.

const CELL_M := 2000.0
const CACHE_MAX := 512
## [lat, lon, variation deg (east +), dip deg]
const TABLE := [
	[19.0887, 72.8679, 0.0, 28.0],    # Mumbai VABB
	[18.5821, 73.9197, -0.1, 27.0],   # Pune VAPO (dip by latitude)
	[15.3808, 73.8314, -0.6, 20.0],   # Goa VOGO (dip by latitude)
	[13.1979, 77.7063, -1.0, 15.0],   # Bengaluru VOBL
	[10.1520, 76.4019, -1.5, 8.0],    # Kochi VOCI
	[8.4821, 76.9201, -1.7, 4.0],     # Thiruvananthapuram VOTV
	[34.1359, 77.5465, 2.45, 53.5],   # Leh VILH
]

static var _cache := {}  # Vector2i cell -> Vector3(variation, convergence, dip)


## Magnetic variation (declination), deg, east positive.
static func variation_deg(lat: float, lon: float) -> float:
	return _idw(lat, lon, 2)


## Inclination of the field below the horizontal, deg (north hemisphere positive).
static func dip_deg(lat: float, lon: float) -> float:
	return _idw(lat, lon, 3)


## Grid convergence of the world projection, deg: true = grid + convergence (Snyder TM, two terms; < 0.001 deg here).
static func convergence_deg(lat: float, lon: float) -> float:
	var phi := deg_to_rad(lat)
	var dl := deg_to_rad(lon - Geo.LON0)
	var eta2 := Geo.EP2 * cos(phi) ** 2
	var c := dl * cos(phi)
	return rad_to_deg(dl * sin(phi) * (1.0 + c * c / 3.0 * (1.0 + 3.0 * eta2 + 2.0 * eta2 * eta2)))


## Grid -> magnetic offset, deg: magnetic = grid + this (convergence - variation).
static func grid_to_mag_deg(lat: float, lon: float) -> float:
	return convergence_deg(lat, lon) - variation_deg(lat, lon)


static func _idw(lat: float, lon: float, col: int) -> float:
	var k := cos(deg_to_rad(lat))
	var sw := 0.0
	var sv := 0.0
	for r in TABLE:
		var dx: float = (lon - r[1]) * k
		var dy: float = lat - r[0]
		var d2 := dx * dx + dy * dy
		if d2 < 1.0e-8:
			return float(r[col])
		var w := 1.0 / d2
		sw += w
		sv += w * float(r[col])
	return sv / sw


## (variation, convergence, dip) in deg at a world position (ENU metres, x east, y north), cached per CELL_M cell.
static func at(enu: Vector2) -> Vector3:
	var cell := Vector2i(floori(enu.x / CELL_M), floori(enu.y / CELL_M))
	var v: Variant = _cache.get(cell)
	if v != null:
		return v
	var ll := Geo.to_latlon((cell.x + 0.5) * CELL_M, (cell.y + 0.5) * CELL_M)
	var out := Vector3(variation_deg(ll.x, ll.y), convergence_deg(ll.x, ll.y), dip_deg(ll.x, ll.y))
	if _cache.size() >= CACHE_MAX:
		_cache.clear()
	_cache[cell] = out
	return out


## magnetic = grid + this, at a world position.
static func grid_to_mag_at(enu: Vector2) -> float:
	var f := at(enu)
	return f.y - f.x


## The grid -> magnetic offset at the aircraft (fdm/position_enu).
static func aircraft_offset() -> float:
	var p: Vector3 = Props.get_v("fdm/position_enu", Vector3.ZERO)
	return grid_to_mag_at(Vector2(p.x, p.y))


## A grid direction (deg) as magnetic, 0..360, at a world position.
static func mag_from_grid(grid_deg: float, enu: Vector2) -> float:
	return fposmod(grid_deg + grid_to_mag_at(enu), 360.0)


## A grid direction (deg) as true, 0..360, at a world position.
static func true_from_grid(grid_deg: float, enu: Vector2) -> float:
	return fposmod(grid_deg + at(enu).y, 360.0)


## A true direction (deg, e.g. a METAR wind) in the world's grid axes, 0..360, at a world position.
static func grid_from_true(true_deg: float, enu: Vector2) -> float:
	return fposmod(true_deg - at(enu).y, 360.0)


## A true direction (deg) as magnetic, 0..360, at a world position (a wind for ATC).
static func mag_from_true(true_deg: float, enu: Vector2) -> float:
	return fposmod(true_deg - at(enu).x, 360.0)
