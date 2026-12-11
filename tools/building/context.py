"""Per-tile land-use context for building classes (docs/BUILDINGS-PLAN.md B1), used by 10_buildings.py.

TileContext(tx, ty, centroids, areas) gives, for every footprint centroid of a level-0 tile:
  landuse  the smallest OSM landuse / amenity-ground polygon holding it (building_tags.LANDUSE index;
           osm/landuse/<tx>_<ty>.bin from 04_osm_extract.py; 0 when none or the file is missing)
  builtup  WorldCover built-up share in a ~110 m window (terrain/wc/0/<tx>_<ty>.r8.gz, 10 m pixels;
           0.5 when the tile has no WorldCover data)
  cover    footprint area share in a ~150 m window (from the tile's own footprints)
All vectorised (numpy, shapely STRtree); nothing here reads another tile.
"""
import gzip

import numpy as np
import shapely
from shapely.geometry import Polygon

from building import tags as BT
import common as c

WC_BUILT = 5        # compact WorldCover code of built-up (19_worldcover.py)
WC_R = 5            # pixels each side (11 x 11 at 10 m ~ 110 m)
COVER_CELL = 30.0   # m
COVER_R = 2         # cells each side (5 x 5 at 30 m = 150 m)


def _box_mean(a, r):
    """Mean of a over a (2r+1)^2 window (edges clamped), via an integral image."""
    p = np.pad(a.astype(np.float64), r, mode="edge")
    s = np.pad(p.cumsum(0).cumsum(1), ((1, 0), (1, 0)))
    k = 2 * r + 1
    h, w = a.shape
    return (s[k:k + h, k:k + w] - s[:h, k:k + w] - s[k:k + h, :w] + s[:h, :w]) / (k * k)


def landuse_at(polys, pts):
    """Smallest land-use class polygon holding each point (0 = none)."""
    out = np.zeros(len(pts), np.uint8)
    if not polys or not len(pts):
        return out
    geoms, cls = [], []
    for k, ring in polys:
        g = Polygon(ring)
        if not g.is_valid:
            g = g.buffer(0)
        if not g.is_empty:
            geoms.append(g)
            cls.append(k)
    if not geoms:
        return out
    tree = shapely.STRtree(geoms)
    pi, gi = tree.query(shapely.points(pts), predicate="within")
    areas = shapely.area(np.asarray(geoms, dtype=object))
    best = np.full(len(pts), np.inf)
    cls = np.asarray(cls, np.uint8)
    for p, g in zip(pi, gi):
        if areas[g] < best[p]:
            best[p] = areas[g]
            out[p] = cls[g]
    return out


def builtup_at(tx, ty, pts):
    p = c.OUT / "terrain" / "wc" / "0" / f"{tx}_{ty}.r8.gz"
    if not p.exists() or not len(pts):
        return np.full(len(pts), 0.5)
    wc = np.frombuffer(gzip.decompress(p.read_bytes()), np.uint8).reshape(c.IMG_N, c.IMG_N)
    if not wc.any():
        return np.full(len(pts), 0.5)
    share = _box_mean(wc == WC_BUILT, WC_R)
    px = c.TILE_SIZE / c.IMG_N
    x0, y0 = tx * c.TILE_SIZE, ty * c.TILE_SIZE
    i = np.clip(((pts[:, 0] - x0) / px).astype(int), 0, c.IMG_N - 1)
    j = np.clip(((y0 + c.TILE_SIZE - pts[:, 1]) / px).astype(int), 0, c.IMG_N - 1)  # row 0 = north
    return share[j, i]


def cover_at(tx, ty, pts, areas):
    n = int(c.TILE_SIZE / COVER_CELL)
    if not len(pts):
        return np.zeros(0)
    x0, y0 = tx * c.TILE_SIZE, ty * c.TILE_SIZE
    i = np.clip(((pts[:, 0] - x0) / COVER_CELL).astype(int), 0, n - 1)
    j = np.clip(((pts[:, 1] - y0) / COVER_CELL).astype(int), 0, n - 1)
    grid = np.zeros((n, n))
    np.add.at(grid, (j, i), areas)
    share = np.minimum(_box_mean(grid, COVER_R) / (COVER_CELL * COVER_CELL), 1.0)
    return share[j, i]


class TileContext:
    def __init__(self, tx, ty, centroids, areas):
        pts = np.asarray(centroids, np.float64).reshape(-1, 2)
        polys = BT.read_landuse(c.OUT / "osm" / "landuse" / f"{tx}_{ty}.bin")
        self.landuse = landuse_at(polys, pts)
        self.builtup = builtup_at(tx, ty, pts)
        self.cover = cover_at(tx, ty, pts, np.asarray(areas, np.float64))


def aspect(ring):
    """Long / short extent of a footprint along its principal axes (1 = square-ish)."""
    d = ring - ring.mean(0)
    ev = np.linalg.eigvalsh(d.T @ d / len(d))
    return float(np.sqrt(max(ev[1], 1e-9) / max(ev[0], 1e-9)))


CROWD_M = (1.5, 3.0, 6.0)  # gap to the nearest other footprint (m) for crowding levels 3, 2, 1


def crowding(rings):
    """Crowding level 0..3 per footprint (B4b, ambient occlusion): 3 when another footprint in the tile is within
    1.5 m, 2 within 3 m, 1 within 6 m, else 0."""
    if len(rings) < 2:
        return np.zeros(len(rings), int)
    polys = [Polygon(r) for r in rings]
    tree = shapely.STRtree(polys)
    out = np.zeros(len(polys), int)
    (src, dst), dist = tree.query_nearest(polys, exclusive=True, return_distance=True, max_distance=CROWD_M[-1])
    gap = np.full(len(polys), np.inf)
    np.minimum.at(gap, src, dist)
    for lvl, d in zip((3, 2, 1), CROWD_M):
        out[(out == 0) & (gap <= d)] = lvl
    return out


def roof_sample(img, res, x0, y0, ring, cx, cy):
    """Roof colour (B4): the mean imagery pixel at the centroid and at up to four outline corners pulled 60 % of
    the way in, so neighbouring roofs that share the centroid pixel still differ. img: (n, n, 3) north-up over the
    tile at (x0, y0), res metres per pixel. Integer rgb."""
    npx = img.shape[0] - 1
    k = max(1, len(ring) // 4)
    pts = [(cx, cy)] + [(cx + 0.4 * (x - cx), cy + 0.4 * (y - cy)) for x, y in ring[::k][:4]]
    xy = np.asarray(pts, float)
    pi = np.clip((xy[:, 0] - x0) / res, 0, npx).astype(int)
    pj = np.clip((y0 + c.TILE_SIZE - xy[:, 1]) / res, 0, npx).astype(int)
    return np.round(img[pj, pi].astype(float).mean(0)).astype(int)
