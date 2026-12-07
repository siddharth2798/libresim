"""Per-wing heights for L, U and T footprints (docs/BUILDINGS-PLAN.md B3, left over from B3a), used by
building_massing.build.

wings_plan(cls_name, ring, area, h, rnd) splits a concave flat-roofed block at its reflex corners into 2-4
near-rectangular wings and gives the smaller wings one or two floors less, so one block reads as several volumes.
The largest wing keeps the full height and comes last (rooftop clutter goes on it). Cuts run along the footprint's
main axis or across it, whichever gives fewer valid wings: every wing at least 12 % of the area and at least 85 %
of its bounding rectangle. Anything else returns None (one prism, as before). Heights never exceed h.
"""
import math

import numpy as np
from shapely.geometry import LineString, Polygon
from shapely.ops import split

WING_CLASSES = ("apartment", "commercial", "institution")
FLOOR = 3.0
MIN_AREA, MIN_H = 250.0, 9.0
MIN_SHARE, MIN_RECT = 0.12, 0.85
CONCAVE = 1.12  # convex hull / footprint area above which a footprint counts as L, U or T


def _ccw(p):
    p = np.asarray(p, float)
    a = float(np.dot(p[:, 0], np.roll(p[:, 1], -1)) - np.dot(p[:, 1], np.roll(p[:, 0], -1)))
    return p if a > 0 else p[::-1]


def _main_angle(ring):
    e = np.roll(ring, -1, 0) - ring
    k = int(np.argmax(np.hypot(e[:, 0], e[:, 1])))
    return math.atan2(e[k, 1], e[k, 0])


def _cut(poly, ring_r, axis):
    """Pieces of poly (in the rotated frame) cut by lines through its reflex corners along one axis."""
    n = len(ring_r)
    lo, hi = ring_r.min(0) - 10.0, ring_r.max(0) + 10.0
    pieces = [poly]
    for i in range(n):
        a, b, c = ring_r[i - 1], ring_r[i], ring_r[(i + 1) % n]
        if (b[0] - a[0]) * (c[1] - b[1]) - (b[1] - a[1]) * (c[0] - b[0]) >= 0:
            continue  # convex corner of a CCW ring
        line = (LineString([(b[0], lo[1]), (b[0], hi[1])]) if axis == 0
                else LineString([(lo[0], b[1]), (hi[0], b[1])]))
        out = []
        for p in pieces:
            out.extend(g for g in split(p, line).geoms if g.geom_type == "Polygon")
        pieces = out
    return pieces


def _valid(pieces, area):
    if not 2 <= len(pieces) <= 4:
        return False
    for p in pieces:
        if p.area < MIN_SHARE * area or p.interiors or p.area < MIN_RECT * p.minimum_rotated_rectangle.area:
            return False
    return True


def wings_plan(cls_name, ring, area, h, rnd):
    """[(wing ring CCW ndarray, height)] with the largest wing last, or None."""
    if cls_name not in WING_CLASSES or area < MIN_AREA or h < MIN_H or not 6 <= len(ring) <= 16:
        return None
    poly = Polygon(ring)
    if not poly.is_valid or poly.convex_hull.area < CONCAVE * area:
        return None
    ang = _main_angle(np.asarray(ring, float))
    ca, sa = math.cos(-ang), math.sin(-ang)
    rot = np.asarray(ring, float) @ np.array([[ca, sa], [-sa, ca]])
    prot = Polygon(rot)
    best = None
    for axis in (0, 1):
        pieces = _cut(prot, rot, axis)
        if _valid(pieces, area) and (best is None or len(pieces) < len(best)):
            best = pieces
    if best is None:
        return None
    back = np.array([[ca, -sa], [sa, ca]])
    rings = [_ccw(np.asarray(p.exterior.coords)[:-1] @ back) for p in sorted(best, key=lambda g: g.area)]
    low = min(h, 2 * FLOOR + 1.0)
    out = []
    for i, r in enumerate(rings[:-1]):
        drop = FLOOR * (1 + int(rnd(50 + i) * 2)) if rnd(60 + i) < 0.75 or i == 0 else 0.0
        out.append((r, max(h - drop, low)))
    out.append((rings[-1], h))
    return out
