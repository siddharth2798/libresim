class_name CloudTower
extends RefCounted
## Cumulonimbus towers (docs/CLOUD-PLAN.md C3): the storm cells of CloudStorm (same hash, drift and storm clock
## environment/storm_clock_s, so tower, rain curtain and the physics updraft line up) drawn above the cloud deck as a
## column to CB_TOP_M that leans downwind with the wind aloft and spreads into an anvil, eroded by the C1 3D noise.
## Pure functions: the shader twin is world/cloud_tower.gdshaderinc (tests/test_cloud_tower.gd compares the numbers);
## CloudPhysics adds the same density to the deck-wide tower it already had, so what is drawn is also flown through.

const MAX := 4  # towers drawn at once, nearest first (shader array size)
const REACH_M := 60000.0  # cells within this of the camera are candidates (a tower is visible far beyond the march)
const CORE_K := 1.1  # column radius, share of the cell radius (CloudStorm radius 1..3 km: a 2..7 km wide tower)
const ANVIL_K := 3.2  # anvil radius, share of the cell radius
const ANVIL_M := 1600.0  # anvil depth below the top
const LEAN_S := 120.0  # s: the top sits this many metres downwind per m/s of the wind aloft ...
const LEAN_MAX := 6000.0  # ... at most this far
const TOP_FADE_M := 300.0  # the top thins out over this height
const BULGE_M := 6000.0  # m: tile of the coarse noise that swells and pinches the column
const BULGE_K := 0.7  # radius change at the noise's extremes (+-35 %)
const TURRET_M := 2000.0  # m: tile of the finer noise that adds turrets (the cauliflower) ...
const TURRET_K := 0.35  # ... +-17 %
const SWELL := 1.0 + 0.5 * (BULGE_K + TURRET_K)  # the widest the radius gets (bounding cylinders)
const ERODE := 1.0  # erosion depth by the 3D noise (deeper than the cells': a ragged, lumpy edge)
const SHARP := 3.0  # edge firmness
const MOVE_M := 100.0  # rewrite the shader's cell array when a cell moved this far (PERFORMANCE-RULES 10)


## Up to MAX storm cells near cam_en (world east / north), nearest first: {center, radius, strength, dist}.
static func cells(cam_en: Vector2, t_s: float, wind_en: Vector2, storms: float) -> Array:
	return VfogRules.storm_cells(cam_en, t_s, wind_en, storms, 7, REACH_M, MAX)


## Cells close enough to matter for the physics at p_en: the widest anvil (3 km x ANVIL_K) plus the full lean.
static func cells_near(p_en: Vector2, t_s: float, wind_en: Vector2, storms: float) -> Array:
	return VfogRules.storm_cells(p_en, t_s, wind_en, storms, 7, 3000.0 * ANVIL_K * 1.2 * SWELL + LEAN_MAX, MAX)


## Feeds the camera's CloudLayer four times a second: the cells near the camera when the weather makes cumulonimbus
## with storms (the same conditions, clock and drift as CloudPhysics and the rain curtains), else none.
static func feed(layer: CloudLayer, cam_w: Vector3, dt: float) -> void:
	layer.tower_wait -= dt
	if layer.tower_wait > 0.0:
		return
	layer.tower_wait = 0.25
	var c := CloudPhysics.conditions()
	var list := []
	if layer.tower_steps > 0 and c.kind == CloudField.CUMULONIMBUS and float(c.storms) > 0.0:
		list = cells(Vector2(cam_w.x, cam_w.y), Props.get_f("environment/storm_clock_s"), c.wind_en, float(c.storms))
	layer.set_towers(list, float(c.base_m) + CloudField.slab_m(c.kind, true), CloudField.CB_TOP_M, lean(c.wind_en))


## Lean of the tower top (m, east / north) for the wind aloft (m/s, direction the air moves).
static func lean(aloft_en: Vector2) -> Vector2:
	return (aloft_en * LEAN_S).limit_length(LEAN_MAX)


## Radius (m) of a tower of cell radius r at height share zn (0 the deck top .. 1 the tower top), tower height_m tall:
## the column narrows a little upwards, then spreads into the anvil over the top ANVIL_M.
static func radius_at(r: float, zn: float, height_m: float) -> float:
	var a := clampf(ANVIL_M / maxf(height_m, 1.0), 0.05, 0.5)
	return r * (CORE_K * (1.0 - 0.15 * zn) + (ANVIL_K - CORE_K) * smoothstep(1.0 - a, 1.0, zn))


## Tower density 0..1 at ENU p for one cell {center, radius, strength} between z0 (the deck top) and top (CB_TOP_M).
static func density(p: Vector3, cell: Dictionary, z0: float, top: float, lean_en: Vector2) -> float:
	if p.z <= z0 or p.z >= top:
		return 0.0
	var zn := (p.z - z0) / (top - z0)
	var axis: Vector2 = (cell.center as Vector2) + lean_en * zn * zn
	var rad := radius_at(float(cell.radius), zn, top - z0)
	# the column swells and pinches: the same 3D noise at a coarse scale scales the radius (a straight cylinder read as a pipe)
	var bulge := (CloudShape.detail_at(Vector3(p.x, p.y, p.z) / BULGE_M) - 0.5) * BULGE_K \
		+ (CloudShape.detail_at(Vector3(p.x, p.y, p.z) / TURRET_M) - 0.5) * TURRET_K
	var inside := 1.0 - Vector2(p.x, p.y).distance_to(axis) / (rad * (1.0 + bulge))
	if inside <= -0.2:
		return 0.0
	var fade := 1.0 - smoothstep(top - TOP_FADE_M, top, p.z)
	var detail := CloudShape.detail_at(Vector3(p.x, p.y, p.z) / CloudShape.DETAIL_M)
	var thin := 1.0 - 0.6 * smoothstep(0.75, 1.0, zn) * smoothstep(0.3, 1.0, 1.0 - inside)  # the anvil's edge is thin
	return clampf((inside * 1.2 + 0.3 - (1.0 - detail) * ERODE) * SHARP * float(cell.strength), 0.0, 1.0) * fade * thin


## The strongest tower density at p over a list of cells.
static func density_all(p: Vector3, list: Array, z0: float, top: float, lean_en: Vector2) -> float:
	var d := 0.0
	for c in list:
		d = maxf(d, density(p, c, z0, top, lean_en))
	return d
