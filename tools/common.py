"""Shared constants for the offline pipeline.

World frame = local Transverse Mercator centred on the world origin, so projected
metres are the game's ENU metres (x = east, y = north). Godot maps ENU to
Vector3(x, up, -y).
"""
from pathlib import Path

import region_defs

ROOT = Path(__file__).resolve().parent.parent
RAW = ROOT / "data" / "raw"
OUT = ROOT / "data" / "processed"

ORIGIN_LAT = 18.75
ORIGIN_LON = 73.40
REGISTRY = region_defs.default()  # tools/regions/*.json, parsed once (rule 7)
_GRID = REGISTRY.first_grid  # the base grid region (terrain/meta.json): BBOX and X/Y_MIN..MAX
BBOX = _GRID.bbox  # lon_min, lat_min, lon_max, lat_max

WORLD_PROJ = (f"+proj=tmerc +lat_0={ORIGIN_LAT} +lon_0={ORIGIN_LON} +k=1 "
              "+x_0=0 +y_0=0 +datum=WGS84 +units=m +no_defs")

# Terrain tiling: level-0 tile = TILE_N samples at DEM_RES m (+1 overlap sample).
DEM_RES = 30.0
TILE_N = 256
TILE_SIZE = DEM_RES * TILE_N  # 7680 m
# World extent in tile units, symmetric-ish around the origin (covers BBOX).
X_MIN, X_MAX = (t * TILE_SIZE for t in _GRID.tiles_x)   # -69.12 .. 76.80 km
Y_MIN, Y_MAX = (t * TILE_SIZE for t in _GRID.tiles_y)   # -53.76 .. 61.44 km
for _r in REGISTRY.regions:  # the world tiling is one grid: every region's DEM matches it
    if _r.dem_res_m != DEM_RES:
        raise ValueError(f"region {_r.id}: dem res_m {_r.dem_res_m} != world DEM_RES {DEM_RES}")
LEVELS = 5  # level k tile covers TILE_SIZE * 2^k

# Heights stored as uint16: h = v * H_SCALE + H_OFFSET
H_SCALE = 0.1
H_OFFSET = -100.0

IMG_RES = 10.0
IMG_N = 768  # pixels per imagery tile edge (all levels)


def transformer():
    """lon/lat (EPSG:4326, x=lon) -> world metres."""
    from osgeo import osr
    osr.UseExceptions()
    src = osr.SpatialReference()
    src.ImportFromEPSG(4326)
    src.SetAxisMappingStrategy(osr.OAMS_TRADITIONAL_GIS_ORDER)
    dst = osr.SpatialReference()
    dst.ImportFromProj4(WORLD_PROJ)
    ct = osr.CoordinateTransformation(src, dst)

    def fwd(lon, lat):
        x, y, _ = ct.TransformPoint(lon, lat)
        return x, y
    def many(lonlat):
        """The same for an (n, 2) array."""
        import numpy as np
        return np.asarray(ct.TransformPoints(np.asarray(lonlat, float)), float).reshape(-1, 3)[:, :2]
    fwd.many = many
    return fwd


def in_bbox(lon, lat, pad=0.0):
    return (BBOX[0] - pad <= lon <= BBOX[2] + pad and
            BBOX[1] - pad <= lat <= BBOX[3] + pad)

# Outer ring (coarse real data, levels >= OUTER_MIN_LEVEL): 8 x 8 level-3 tiles around the origin.
OUTER_MIN_LEVEL = 3
OUTER = (-4 * TILE_SIZE * 8, -4 * TILE_SIZE * 8, 4 * TILE_SIZE * 8, 4 * TILE_SIZE * 8)  # +/-245.76 km
LEVELS_TOTAL = 7  # levels 0..6; level 6 tiles are 491.52 km

# ---------------------------------------------------------------- regions
# The world frame stays the single TM above (Kochi is only ~3 deg of longitude from the central
# meridian: scale error ~0.13 %). Regions only add data, one json each in tools/regions/ (see
# region_defs.py): mumbai_pune (grid, 10 m imagery at level 0) and konkan_kerala (a coastal
# corridor 18.4 N -> 9.8 N, Mumbai -> Kochi, 30 m DEM at level 0, imagery at 20 m from level 1;
# level-0 tiles borrow their parent's imagery at runtime). The names below are the old constants,
# now read from the first corridor region, so `from common import ...` keeps working.
REGIONS = REGISTRY.ids
_COR = REGISTRY.corridors[0] if REGISTRY.corridors else None
COAST = list(_COR.coast) if _COR else []
CORRIDOR_SEA_DEG = _COR.sea_deg if _COR else 0.0
CORRIDOR_LAND_DEG = _COR.land_deg if _COR else 0.0
CORRIDOR_IMG_RES = _COR.img_res_m if _COR else IMG_RES
CORRIDOR_IMG_LEVEL = _COR.img_level if _COR else 0
# The outer ring spans level-6 tiles tx -1..0, ty -2..0 so Kochi (~ +330 km E, -955 km N) is
# inside; real 90 m DEM / 80 m imagery over OUTER plus OUTER_SOUTH.
OUTER_TOTAL = (-491520.0, -983040.0, 491520.0, 491520.0)
OUTER_SOUTH = (-245760.0, -983040.0, 491520.0, -245760.0)
# The rest of OUTER_TOTAL that has land (01d_fetch_corridor.py outer): Gujarat and Malwa, Kutch and Saurashtra, the Deccan.
OUTER_REST = {"north": (-491520.0, 245760.0, 491520.0, 491520.0), "west": (-491520.0, -245760.0, -245760.0, 245760.0),
              "east": (245760.0, -245760.0, 491520.0, 245760.0)}


def _region(region, regions=None):
    reg = regions or REGISTRY
    return reg[region] if isinstance(region, str) else region


def corridor_lonlat(region=None, regions=None):
    """Outline in lon/lat (shapely) of one corridor or zones region; with no region, of the
    only corridor, or the union of all corridors."""
    polys = [_region(region, regions).lonlat_polygon()] if region else \
        [r.lonlat_polygon() for r in (regions or REGISTRY).corridors]
    if len(polys) == 1:
        return polys[0]
    from shapely.ops import unary_union
    return unary_union(polys)


def _densify(poly, step_deg):
    from shapely.geometry import MultiPolygon, Polygon
    if poly.geom_type == "MultiPolygon":  # a region of separate zones
        return MultiPolygon([_densify(g, step_deg) for g in poly.geoms])
    fwd = transformer()
    ring = list(poly.exterior.coords)
    pts = []
    for (a, b), (cc, d) in zip(ring, ring[1:]):
        n = max(int(max(abs(cc - a), abs(d - b)) / step_deg), 1)
        pts += [fwd(a + (cc - a) * i / n, b + (d - b) * i / n) for i in range(n)]
    return Polygon(pts)


def corridor_world(step_deg=0.05, region=None, regions=None):
    """Corridor polygon in world metres (edges densified before projecting); region as corridor_lonlat
    (a union of several corridors is not densified: pass the region)."""
    return _densify(corridor_lonlat(region, regions), step_deg)


def region_tiles(region, level=0, regions=None):
    """(tx, ty) tiles of a region at a level: the grid's tile rectangle, or the tiles touching the
    corridor or the zones; minus the tiles of every earlier region (a tile belongs to the first region that has it).
    region = id or Region; regions = a region_defs.Registry (default: tools/regions/)."""
    import math
    reg, r = regions or REGISTRY, _region(region, regions)
    if (r.id, level) in reg.tiles:
        return list(reg.tiles[(r.id, level)])
    size = TILE_SIZE * 2 ** level
    claimed = {t for p in reg.before(r) for t in region_tiles(p, level, reg)}
    if r.kind == "grid":
        (x0, x1), (y0, y1) = ((t * TILE_SIZE for t in r.tiles_x), (t * TILE_SIZE for t in r.tiles_y))
        out = sorted({(tx, ty) for tx in range(math.floor(x0 / size), math.ceil(x1 / size))
                      for ty in range(math.floor(y0 / size), math.ceil(y1 / size))} - claimed)
    else:
        from shapely.geometry import box
        poly = corridor_world(region=r)
        x0, y0, x1, y1 = poly.bounds
        out = []
        for tx in range(math.floor(x0 / size), math.ceil(x1 / size)):
            for ty in range(math.floor(y0 / size), math.ceil(y1 / size)):
                if (tx, ty) not in claimed and poly.intersects(box(tx * size, ty * size, (tx + 1) * size, (ty + 1) * size)):
                    out.append((tx, ty))
    reg.tiles[(r.id, level)] = tuple(out)
    return out
