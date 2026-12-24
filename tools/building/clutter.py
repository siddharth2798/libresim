"""Near-detail building clutter for 10_buildings.py (docs/BUILDINGS-PLAN.md B3): rooftop water tanks (black
cylinders, a Mumbai signature), AC units on roofs and on facades, solar water heaters, antenna masts and industrial
chimneys. Drawn only near the camera (game/world/building_detail.gd), so it lives apart from the base mesh.

data/processed/buildings/<tx>_<ty>.det (gzip) = b"BDT1", u16 cell count, then per non-empty cell:
  u8 i, u8 j (CELL m cells from the tile's south-west corner), u32 nverts, u32 nidx,
  nverts * f32 xyz (render axes relative to the cell centre ((i + 0.5) CELL, 0, -(j + 0.5) CELL) in the tile; y is
  height AMSL), nverts * u8 rgba (CUSTOM0: rgb colour, a = kind), nidx * u32.
Kinds (shader look): 1 tank, 2 AC unit, 3 solar panel, 4 mast, 5 chimney.
Counts scale with class and area; none for houses, sheds, farms, airports or worship. Never more than CAP_PER_BUILDING
items. Placement is deterministic (the building's rnd) and always inside the roof (or on a facade edge).
The regional house shapes follow in the same file (building/shapes.py SHP1).
"""
import math

import numpy as np
from shapely.geometry import Point, Polygon

CELL = 960.0
TILE_CELLS = 8  # cells along a level-0 tile edge (7,680 m)
CAP_PER_BUILDING = 8
K_TANK, K_AC, K_SOLAR, K_MAST, K_CHIMNEY = 1, 2, 3, 4, 5
TANK_RGB = [(22, 22, 24), (30, 32, 36), (40, 60, 92), (160, 160, 150)]  # black, grey, blue, white tanks
AC_RGB = (205, 205, 198)
ROOF_CLASSES = ("apartment", "tower", "commercial", "informal", "institution")


class Cells:
    """Per-cell vertex / index lists of one tile."""

    def __init__(self, x0, y0):
        self.x0, self.y0 = x0, y0
        self.cells = {}

    def _cell(self, x, y):
        k = (min(max(int((x - self.x0) // CELL), 0), 7), min(max(int((y - self.y0) // CELL), 0), 7))
        return self.cells.setdefault(k, ([], [], []))

    def prism(self, pts, z0, z1, rgb, kind, top=True):
        """Vertical prism over a CCW ring of world (x, y) points from z0 to z1 (no bottom)."""
        pos, col, idx = self._cell(*np.mean(pts, axis=0))
        n, b = len(pts), len(pos)
        for z in (z0, z1):
            for x, y in pts:
                pos.append((x - self.x0, z, -(y - self.y0)))
                col.append((*rgb, kind))
        for k in range(n):
            k2 = (k + 1) % n
            idx.extend((b + k, b + n + k, b + k2, b + k2, b + n + k, b + n + k2))
        if top:
            for k in range(1, n - 1):
                idx.extend((b + n, b + n + k + 1, b + n + k))

    def quad2(self, pts3, rgb, kind):
        """A two-sided quad from 4 world (x, y, z) corners."""
        pos, col, idx = self._cell(*np.mean([p[:2] for p in pts3], axis=0))
        b = len(pos)
        for x, y, z in pts3:
            pos.append((x - self.x0, z, -(y - self.y0)))
            col.append((*rgb, kind))
        idx.extend((b, b + 2, b + 1, b, b + 3, b + 2, b, b + 1, b + 2, b, b + 2, b + 3))


def _circle(c, r, n=6):
    return [(c[0] + r * math.cos(2 * math.pi * i / n), c[1] + r * math.sin(2 * math.pi * i / n)) for i in range(n)]


def _box(c, ang, w, d):
    ca, sa = math.cos(ang), math.sin(ang)
    return [(c[0] + ca * a - sa * b, c[1] + sa * a + ca * b) for a, b in ((-w / 2, -d / 2), (w / 2, -d / 2), (w / 2, d / 2), (-w / 2, d / 2))]


def _spot(poly, rnd, k, tries=6):
    """A point inside poly from the building's hash (or None)."""
    x0, y0, x1, y1 = poly.bounds
    for t in range(tries):
        p = (x0 + (x1 - x0) * rnd(k + t * 2), y0 + (y1 - y0) * rnd(k + t * 2 + 1))
        if poly.contains(Point(p)):
            return p
    return None


def add(cells, cls_name, ring, area, base, h, rnd, flat=True, floor_h=3.0, holes=(), facades=True):
    """Clutter for one building (ring = its top section, h = its full height); returns the number of items placed.
    flat: the roof is flat (no pitched roof or dome); holes: courtyards kept clear; facades: one prism from the
    ground (no setback), so facade AC units hang on real walls."""
    if cls_name not in ROOF_CLASSES + ("industrial", "warehouse") or area < 40.0:
        return 0
    roof = Polygon(ring, [list(map(tuple, hr)) for hr in holes]).buffer(-1.0, join_style=2)
    if roof.is_empty or roof.geom_type != "Polygon":
        return 0
    top = base + h
    e = ring[1] - ring[0]
    ang = math.atan2(e[1], e[0])
    placed, k = 0, 60
    if cls_name in ("industrial", "warehouse"):
        if area >= 800.0 and rnd(50) < 0.25 and (p := _spot(roof, rnd, k)) is not None:
            cells.prism(_circle(p, 0.6 + 0.8 * rnd(51), 8), top, top + 10.0 + 14.0 * rnd(52), (120, 108, 98), K_CHIMNEY)
            placed += 1
        return placed
    if not flat:
        return 0
    n_tank = min(1 + int(area / 600.0), 2) if rnd(53) < 0.8 else 0
    n_ac = min(int(area / 300.0), 2)
    for i in range(n_tank):
        if placed >= CAP_PER_BUILDING or (p := _spot(roof, rnd, k)) is None:
            break
        k += 12
        r = 0.55 + 0.35 * rnd(k)
        rgb = TANK_RGB[0] if rnd(k + 1) < 0.6 else TANK_RGB[int(rnd(k + 2) * 3) + 1]
        cells.prism(_circle(p, r), top, top + 1.1 + 0.5 * rnd(k + 3), rgb, K_TANK)
        placed += 1
    for i in range(n_ac):
        if placed >= CAP_PER_BUILDING or (p := _spot(roof, rnd, k)) is None:
            break
        k += 12
        cells.prism(_box(p, ang, 0.9, 0.4), top, top + 0.65, AC_RGB, K_AC)
        placed += 1
    if cls_name in ("apartment", "informal") and rnd(54) < 0.3 and (p := _spot(roof, rnd, k)) is not None:
        k += 12
        a = _box(p, ang, 2.0, 1.0)  # panel tilted ~25 deg towards the long edge's normal
        cells.quad2([(*a[0], top + 0.4), (*a[1], top + 0.4), (*a[2], top + 0.85), (*a[3], top + 0.85)], (40, 52, 80), K_SOLAR)
        placed += 1
    if cls_name in ("tower", "commercial") and rnd(55) < 0.4 and (p := _spot(roof, rnd, k)) is not None:
        cells.prism(_box(p, ang, 0.15, 0.15), top, top + 3.0 + 5.0 * rnd(56), (150, 150, 155), K_MAST)
        placed += 1
    if cls_name == "apartment" and facades:
        placed += _wall_ac(cells, ring, base, h, rnd, floor_h, CAP_PER_BUILDING - placed)
    return placed


def _wall_ac(cells, ring, base, h, rnd, floor_h, cap):
    """Split AC units hung on facades: on long edges, a few floors up, 0.35 m proud of the wall."""
    floors = int((h - 1.0) // floor_h)
    if floors < 2 or cap <= 0:
        return 0
    n_want = min(cap, 4, max(1, int(floors * 0.3)))
    placed = 0
    for i in range(len(ring)):
        if placed >= n_want:
            break
        a, b = ring[i], ring[(i + 1) % len(ring)]
        L = float(np.hypot(*(b - a)))
        if L < 6.0:
            continue
        out = np.array([b[1] - a[1], a[0] - b[0]]) / L  # right of a CCW edge = outside
        for j in range(2):
            if placed >= n_want:
                break
            t = 0.15 + 0.7 * rnd(70 + i * 7 + j)
            f = 1 + int(rnd(71 + i * 7 + j) * (floors - 1))
            c = a + (b - a) * t + out * 0.2
            z = base + f * floor_h + 0.4
            cells.prism(_box(c, math.atan2(b[1] - a[1], b[0] - a[0]), 0.85, 0.35), z, z + 0.6, AC_RGB, K_AC)
            placed += 1
    return placed


def pack(cells):
    """BDT1 payload (before gzip) and the vertex count."""
    out, nv_all = [b"BDT1", len(cells.cells).to_bytes(2, "little")], 0
    for (i, j), (pos, col, idx) in sorted(cells.cells.items()):
        p = np.asarray(pos, np.float64) - [(i + 0.5) * CELL, 0.0, -(j + 0.5) * CELL]  # relative to the cell centre
        p = p.astype("<f4")
        out.append(bytes((i, j)) + len(p).to_bytes(4, "little") + len(idx).to_bytes(4, "little"))
        out.append(p.tobytes() + np.asarray(col, np.uint8).tobytes() + np.asarray(idx, "<u4").tobytes())
        nv_all += len(p)
    return b"".join(out), nv_all
