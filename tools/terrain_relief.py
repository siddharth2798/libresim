"""Field relief baked into the terrain heights (helper of 17_airport_fixups.py; GRAPHICS-PLAN G9).

The DEM is smooth over fields. A gentle swell is added to level 0: value noise of two octaves (WAVE_M and WAVE_M / 2,
weights 2/3 and 1/3), at most PEAK_M up or down, slope under about 5 %. Levels 1-2 follow by 02's [1 2 1] decimation;
levels >= 3 (12_outer) are untouched (the swell is below their sample spacing).
It is part of the heights, so the flight model, tyres, trees, grass, vehicles and the drawn terrain stand on one ground
on every preset. It used to be a vertex offset in the terrain shader that nothing else saw: aircraft landing in a
field sank up to 2 m into it before they touched the flight model's ground.
Zero on water (land class 255, faded over WATER_FADE_M; no land class at any level counts as water) and on airfields:
inside every OSM aerodrome outline and within a runway's or taxiway's half-width (runways.json), plus AD_PAD_M, faded
over AD_FADE_M. Runways, aprons and taxiways keep the exact heights 02 and 17 gave them.
Seams: the noise is a pure function of world (x, y) on integer cells, and every block is a level-2 tile plus MARGIN
level-0 samples (more than the fades plus the decimation reach), so tiles, blocks and regions agree on shared samples.
"""
import functools

import numpy as np
import shapely
from matplotlib.path import Path as MplPath
from scipy.ndimage import distance_transform_edt

import common as c
from airport_fixups_io import LCN, downsample

PEAK_M = 2.0
WAVE_M = 160.0          # base wavelength (noise cell); the second octave is half of it, above the 60 m Nyquist limit
WATER_FADE_M = 60.0
AD_PAD_M = 160.0        # 02 flattens runways over 20 m shoulder + 120 m feather; 17 levels up to 150 m off an outline
AD_FADE_M = 200.0
RW_SHOULDER_M = 20.0
MARGIN = 16             # level-0 samples; > (AD_PAD_M + AD_FADE_M) / DEM_RES + 3 (decimation), and a multiple of 4
WATER = 255
_SEEDS = (0x2545F491, 0x9E3779B9)


def _hash01(ix, iy, seed):
    """Uniform [0, 1) per integer cell (ix, iy): integer mixing only, so it is the same on every machine."""
    h = (ix.astype(np.int64).astype(np.uint64) * np.uint64(0x9E3779B97F4A7C15)
         ^ iy.astype(np.int64).astype(np.uint64) * np.uint64(0xC2B2AE3D27D4EB4F)
         ^ np.uint64(seed))
    h ^= h >> np.uint64(31)
    h *= np.uint64(0xBF58476D1CE4E5B9)
    h ^= h >> np.uint64(29)
    return (h >> np.uint64(40)).astype(np.float64) / float(1 << 24)


def _vnoise(x, y, cell, seed):
    """Value noise in [0, 1] with smoothstep interpolation between integer cells of `cell` metres."""
    fx, fy = x / cell, y / cell
    ix, iy = np.floor(fx), np.floor(fy)
    u, v = fx - ix, fy - iy
    u, v = u * u * (3 - 2 * u), v * v * (3 - 2 * v)
    a = _hash01(ix, iy, seed) + (_hash01(ix + 1, iy, seed) - _hash01(ix, iy, seed)) * u
    b = _hash01(ix, iy + 1, seed) + (_hash01(ix + 1, iy + 1, seed) - _hash01(ix, iy + 1, seed)) * u
    return a + (b - a) * v


def relief(x, y):
    """Full-strength relief (m, within +-PEAK_M) at world (x, y) arrays."""
    s = (2 * _vnoise(x, y, WAVE_M, _SEEDS[0]) + _vnoise(x, y, WAVE_M / 2, _SEEDS[1])) / 3
    return (s - 0.5) * 2 * PEAK_M


def _smooth(t):
    t = np.clip(t, 0.0, 1.0)
    return t * t * (3 - 2 * t)


class LandClass:
    """Land class at world points from the finest lc tile that exists (level 0, else 1, else 2; the corridor has
    none at level 0). Points no tile covers are water."""

    def __init__(self, tiles):
        self.tiles = tiles
        self._read = functools.lru_cache(maxsize=96)(tiles.read_lc)

    def at(self, x, y):
        out = np.full(x.shape, -1, np.int32)
        for level in (0, 1, 2):
            size = c.TILE_SIZE * 2 ** level
            px = size / LCN
            todo = out < 0
            if not todo.any():
                break
            tx, ty = np.floor(x / size).astype(np.int64), np.floor(y / size).astype(np.int64)
            for ky in range(int(ty[todo].min()), int(ty[todo].max()) + 1):
                for kx in range(int(tx[todo].min()), int(tx[todo].max()) + 1):
                    a = self._read(level, kx, ky)
                    sel = None if a is None else todo & (tx == kx) & (ty == ky)
                    if sel is None or not sel.any():
                        continue
                    col = np.clip(((x[sel] - kx * size) / px).astype(np.int64), 0, LCN - 1)
                    row = np.clip(((ky * size + size - y[sel]) / px).astype(np.int64), 0, LCN - 1)  # row 0 = north
                    out[sel] = a[row, col]
        out[out < 0] = WATER
        return out

    def water(self, x, y):
        """Water at any of the 3 x 3 land-class pixels around each point (a 30 m sample spans three 10 m pixels)."""
        w = np.zeros(x.shape, bool)
        d = c.TILE_SIZE / LCN
        for ox in (-d, 0.0, d):
            for oy in (-d, 0.0, d):
                w |= self.at(x + ox, y + oy) == WATER
        return w


def airfields(aerodromes, rw):
    """(polygons, [(LineString, half_width)]): aerodrome outlines, runway and taxiway centrelines."""
    polys = [np.asarray(a["pts"], float) for a in aerodromes if len(a["pts"]) >= 4]
    lines = [(shapely.LineString([(e["x"], e["y"]) for e in r["ends"]]), r["width"] / 2 + RW_SHOULDER_M)
             for r in rw["runways"] if len(r["ends"]) >= 2]
    lines += [(shapely.LineString([p[:2] for p in t["pts"]]), t["width"] / 2)
              for t in rw["taxiways"] if len(t["pts"]) >= 2]
    return polys, [(ln, hw) for ln, hw in lines if ln.length > 1.0]


def weight(X, Y, lc, fields):
    """0 on water and airfields, 1 away from them, smoothstep in between."""
    polys, lines = fields
    water = lc.water(X, Y)
    core = np.zeros(X.shape, bool)
    lo, hi = (X[0, 0], Y[0, 0]), (X[-1, -1], Y[-1, -1])
    reach = AD_PAD_M + AD_FADE_M
    xy = None
    for p in polys:
        if p[:, 0].max() < lo[0] - reach or p[:, 0].min() > hi[0] + reach or \
                p[:, 1].max() < lo[1] - reach or p[:, 1].min() > hi[1] + reach:
            continue
        if xy is None:
            xy = np.c_[X.ravel(), Y.ravel()]
        core |= MplPath(p).contains_points(xy).reshape(X.shape)
    for ln, hw in lines:
        b = ln.bounds
        if b[2] < lo[0] - hw or b[0] > hi[0] + hw or b[3] < lo[1] - hw or b[1] > hi[1] + hw:
            continue
        win = (X >= b[0] - hw) & (X <= b[2] + hw) & (Y >= b[1] - hw) & (Y <= b[3] + hw)
        if win.any():
            core[win] |= shapely.distance(ln, shapely.points(X[win], Y[win])) <= hw
    w = np.ones(X.shape)
    if water.any():
        w = np.minimum(w, _smooth(distance_transform_edt(~water, sampling=c.DEM_RES) / WATER_FADE_M))
    if core.any():
        d = distance_transform_edt(~core, sampling=c.DEM_RES)
        w = np.minimum(w, _smooth((d - AD_PAD_M) / AD_FADE_M))
    return w


def blocks(tiles):
    """Level-2 keys over every height tile at levels 0-2 in any meta."""
    out = set()
    for m in tiles.metas.values():
        for lv in m["levels"]:
            level = int(lv.get("level", -1))
            if 0 <= level <= 2:
                for k in lv["tiles"]:
                    tx, ty = map(int, k.split("_"))
                    out.add((tx >> (2 - level), ty >> (2 - level)))
    return sorted(out, key=lambda b: (b[1], b[0]))


def block_deltas(bx, by, lc, fields):
    """[level 0, 1, 2 delta grids] over level-2 tile (bx, by) + MARGIN; the origin is on the level-2 lattice."""
    n0 = 4 * c.TILE_N + 2 * MARGIN
    x0 = bx * 4 * c.TILE_SIZE - MARGIN * c.DEM_RES
    y0 = by * 4 * c.TILE_SIZE - MARGIN * c.DEM_RES
    X, Y = np.meshgrid(x0 + np.arange(n0 + 1) * c.DEM_RES, y0 + np.arange(n0 + 1) * c.DEM_RES)
    d = [relief(X, Y) * weight(X, Y, lc, fields)]
    for _ in range(2):
        d.append(downsample(d[-1]))
    return d


def apply(tiles, aerodromes, rw):
    """Adds the relief to every height tile at levels 0-2. Returns the number of tiles written."""
    lc = LandClass(tiles)
    fields = airfields(aerodromes, rw)
    n = 0
    for bx, by in blocks(tiles):
        deltas = block_deltas(bx, by, lc, fields)
        for level, d in enumerate(deltas):
            k, m = 2 ** (2 - level), MARGIN >> level  # tiles of this level in the block, margin in its samples
            for j in range(k):
                for i in range(k):
                    tx, ty = bx * k + i, by * k + j
                    dd = d[m + j * c.TILE_N:m + (j + 1) * c.TILE_N + 1, m + i * c.TILE_N:m + (i + 1) * c.TILE_N + 1]
                    if np.abs(dd).max() < 0.05:
                        continue
                    a = tiles.read_h(level, tx, ty)
                    if a is None:
                        continue
                    tiles.write_h(level, tx, ty, a + dd)
                    n += 1
    return n
