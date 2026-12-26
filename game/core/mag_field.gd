class_name MagField
## The Earth's magnetic field and the map's grid convergence over the region, for every true and magnetic direction the
## pilot sees (docs/USAGE.md "North references").
## North references: the world frame (the FDM heading and track, maps, runways.json heading_true, ils.json course_true,
## every ENU bearing) is GRID north of one Transverse Mercator projection centred at 18.75 N 73.40 E (Geo, tools/common.py).
##   true     = grid + convergence      (convergence ~ (lon - 73.40) * sin(lat), + east of 73.40)
##   magnetic = true - variation         (variation east +, WMM sign)
##   magnetic = grid + grid_to_mag_deg()
## Variation and dip: World Magnetic Model 2025 at 2026.97 on a 2 degree grid over India (mag_grid.gd, written by
## tools/mag_grid.py and checked there against NOAA's published values), interpolated between the four corners round a place:
## within 0.05 deg of the model. Outside 6-38 N, 66-98 E the nearest edge counts.
## World-position lookups (at(), the *_at helpers) are cached per CELL_M square, computed at the cell centre (the same value
## whatever path reached it): an instrument at 30 Hz pays one dictionary lookup, no allocation.

const CELL_M := 2000.0
const CACHE_MAX := 512
static var _cache := {}  # Vector2i cell -> Vector3(variation, convergence, dip)


## Magnetic variation (declination), deg, east positive.
static func variation_deg(lat: float, lon: float) -> float:
	return _grid(MagGrid.VARIATION, lat, lon)


## Inclination of the field below the horizontal, deg (north hemisphere positive).
static func dip_deg(lat: float, lon: float) -> float:
	return _grid(MagGrid.DIP, lat, lon)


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


static func _grid(values: Array[float], lat: float, lon: float) -> float:
	var y := clampf((lat - MagGrid.LAT0) / MagGrid.STEP, 0.0, MagGrid.ROWS - 1.0)
	var x := clampf((lon - MagGrid.LON0) / MagGrid.STEP, 0.0, MagGrid.COLS - 1.0)
	var r := mini(int(y), MagGrid.ROWS - 2)
	var c := mini(int(x), MagGrid.COLS - 2)
	var i := r * MagGrid.COLS + c
	var south := lerpf(values[i], values[i + 1], x - c)
	return lerpf(south, lerpf(values[i + MagGrid.COLS], values[i + MagGrid.COLS + 1], x - c), y - r)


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
