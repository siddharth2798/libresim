"""Footprints of one tile for 10_buildings.py: simplified rings, courtyards, building:part volumes and classes.

footprints(path) -> (items, parts). items: Fp per outer ring of each building (CCW simplified ring, CW courtyard
rings that lie inside it, area, centroid); parts: Fp per building:part ring. assign_parts(items, parts) maps each
part to the building whose ring holds its centroid; a building whose parts cover >= PARTS_COVER of its area is drawn
as its parts (its own ring still collides). classify(tx, ty, items, grid, on_airfield) -> [(class, height)].
"""
from dataclasses import dataclass, field

import numpy as np
import shapely
from shapely.geometry import Polygon

from building import classes as bc
from building import context as bx
from building import tags as BT

MIN_AREA = 20.0
MIN_HOLE = 9.0  # m2: smaller courtyards are light wells, filled in
SIMPLIFY = 0.6  # m, Douglas-Peucker
PARTS_COVER = 0.5


@dataclass
class Fp:
    b: object
    ri: int
    ring: np.ndarray
    area: float
    c: np.ndarray
    holes: list = field(default_factory=list)


def dp(pts, eps):
    if len(pts) < 4:
        return pts
    a, b = pts[0], pts[-1]
    d = b - a
    L = np.hypot(*d) or 1e-9
    dist = np.abs(d[0] * (pts[:, 1] - a[1]) - d[1] * (pts[:, 0] - a[0])) / L
    k = int(np.argmax(dist))
    if dist[k] > eps:
        return np.vstack([dp(pts[:k + 1], eps)[:-1], dp(pts[k:], eps)])
    return np.vstack([a, b])


def simplify(ring):
    if len(ring) <= 4:
        return ring
    # split the closed ring at the farthest point so DP has two open chains
    k = int(np.argmax(np.hypot(*(ring - ring[0]).T)))
    p = np.vstack([dp(ring[:k + 1], SIMPLIFY)[:-1], dp(np.vstack([ring[k:], ring[:1]]), SIMPLIFY)[:-1]])
    return p if len(p) >= 3 else ring


def area(p):
    x, y = p[:, 0], p[:, 1]
    return 0.5 * (np.dot(x, np.roll(y, -1)) - np.dot(y, np.roll(x, -1)))


def _holes(ring, inners):
    """CW simplified courtyard rings strictly inside ring and apart from each other; invalid ones are dropped."""
    out, outer = [], Polygon(ring)
    if not outer.is_valid:
        return out
    for r in inners:
        if len(r) < 3:
            continue
        h = simplify(r)
        a = area(h)
        if abs(a) < MIN_HOLE:
            continue
        h = h if a < 0 else h[::-1]  # CW
        hp = Polygon(h)
        if not hp.is_valid or not outer.buffer(-0.3).contains(hp) or any(Polygon(o).intersects(hp) for o in out):
            continue
        out.append(h)
    return out


def footprints(path):
    items, parts = [], []
    for b in BT.read_tile(path):
        for k, (outer, inners) in enumerate(b.rings):
            if len(outer) < 3:
                continue
            ring = simplify(outer)
            a = area(ring)
            if abs(a) < MIN_AREA:
                continue
            ring = ring if a > 0 else ring[::-1]  # CCW seen from above
            fp = Fp(b, k, ring, abs(a), ring.mean(0))
            if b.part:
                parts.append(fp)
            else:
                fp.holes = _holes(ring, inners)
                items.append(fp)
    return items, parts


def assign_parts(items, parts):
    """({item index: [part]}, {item index drawn as its parts}); parts outside every building are standalone."""
    by, alone = {}, []
    if parts and items:
        polys = [Polygon(f.ring) for f in items]
        tree = shapely.STRtree(polys)
        pi, gi = tree.query(shapely.points([p.c for p in parts]), predicate="within")
        hit = {}
        for p, g in zip(pi, gi):
            if p not in hit or items[g].area < items[hit[p]].area:  # the smallest holding building
                hit[p] = g
        for p, g in hit.items():
            by.setdefault(int(g), []).append(parts[p])
        alone = [parts[p] for p in range(len(parts)) if p not in hit]
    else:
        alone = list(parts)
    covered = {g for g, ps in by.items() if sum(p.area for p in ps) >= PARTS_COVER * items[g].area}
    return by, covered, alone


def classify(tx, ty, items, grid, on_airfield, style=None):
    """[(class, height m)] per footprint, from tags, footprint, the tile's land-use context and the region style card."""
    if not items:
        return []
    ctx = bx.TileContext(tx, ty, [f.c for f in items], [f.area for f in items])
    out = []
    for k, f in enumerate(items):
        cx, cy = f.c
        feat = bc.Features(area=f.area, aspect=bx.aspect(f.ring), corners=len(f.ring), landuse=int(ctx.landuse[k]),
                           builtup=float(ctx.builtup[k]), cover=float(ctx.cover[k]), airfield=on_airfield(cx, cy),
                           grid=grid, cx=float(cx), cy=float(cy), key=bc.building_key(f.b.id, f.ri, cx, cy),
                           style=style)
        cls = bc.classify(f.b, feat)
        out.append((cls, bc.height(cls, f.b, feat)))
    return out


def part_span(p, parent_h):
    """(bottom, top) of a building:part above the ground: min_height (or min_level) to its tagged height, else the
    parent's height; never above the tagged top, never empty."""
    lo = p.b.min_height if np.isfinite(p.b.min_height) else 0.0
    t = p.b.tagged_height()
    hi = t if t is not None and 2.0 <= t <= bc.MAX_TAGGED_H else parent_h
    lo = min(max(lo, 0.0), hi - 1.0)
    return max(lo, 0.0), hi
