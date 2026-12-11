"""Self-check for per-wing heights of L / U / T footprints (docs/BUILDINGS-PLAN.md B3 left-over; building/wings.py,
building_massing.build): wings cover the footprint without overlap, the largest keeps the full height and comes last,
no wing is taller than the building, at least one is lower, convex or small or odd footprints stay one prism, and
the massing returns one collision volume per wing. No data/ files needed. Run: python3 tools/test_building_wings.py
"""
import math
import sys
from pathlib import Path

import numpy as np
from shapely.geometry import Polygon
from shapely.ops import unary_union

sys.path.insert(0, str(Path(__file__).parent))
from building import geom as bg  # noqa: E402
from building import massing as bm  # noqa: E402
from building import wings as bw  # noqa: E402

L = np.array([[0, 0], [40, 0], [40, 12], [12, 12], [12, 30], [0, 30]], float)
U = np.array([[0, 0], [36, 0], [36, 30], [26, 30], [26, 10], [10, 10], [10, 30], [0, 30]], float)
T = np.array([[0, 20], [14, 20], [14, 0], [26, 0], [26, 20], [40, 20], [40, 30], [0, 30]], float)


def rnd_of(seed):
    return lambda k: (math.sin(seed * 12.9898 + k * 37.719) * 43758.5453) % 1.0


def rotated(p, ang, off=(500.0, -300.0)):
    c, s = math.cos(ang), math.sin(ang)
    return p @ np.array([[c, s], [-s, c]]) + np.asarray(off)


def area(p):
    return abs(Polygon(p).area)


def test_wings_cover_and_step():
    for shape, n_max in ((L, 2), (U, 3), (T, 3)):
        for ang in (0.0, 0.4, 1.9):
            ring = rotated(shape, ang)
            for seed in range(6):
                plan = bw.wings_plan("apartment", ring, area(ring), 21.0, rnd_of(seed))
                assert plan is not None, (shape.tolist(), ang)
                assert 2 <= len(plan) <= n_max
                polys = [Polygon(r) for r, _ in plan]
                assert abs(unary_union(polys).area - area(ring)) < 0.01 * area(ring)
                assert abs(sum(p.area for p in polys) - area(ring)) < 0.01 * area(ring)  # no overlap
                hs = [hw for _, hw in plan]
                assert hs[-1] == 21.0 and max(hs) <= 21.0 and min(hs) < 21.0 and min(hs) >= 7.0
                assert polys[-1].area == max(p.area for p in polys)
                for r, _ in plan:  # CCW rings
                    assert Polygon(r).exterior.is_ccw


def test_no_wings_where_not_wanted():
    sq = np.array([[0, 0], [30, 0], [30, 20], [0, 20]], float)
    assert bw.wings_plan("apartment", sq, 600.0, 21.0, rnd_of(1)) is None  # convex
    assert bw.wings_plan("house", L, area(L), 21.0, rnd_of(1)) is None  # class
    assert bw.wings_plan("apartment", L * 0.3, area(L * 0.3), 21.0, rnd_of(1)) is None  # small
    assert bw.wings_plan("apartment", L, area(L), 6.0, rnd_of(1)) is None  # low
    zig = np.array([[0, 0], [30, 0], [30, 5], [20, 5], [20, 6], [10, 6], [10, 5], [0, 5]], float)
    assert bw.wings_plan("apartment", zig, area(zig), 21.0, rnd_of(1)) is None  # slivers


def test_massing_builds_wings_with_volumes():
    ring = rotated(U, 0.7)
    acc = bg.Acc()
    rise, col = bm.build(acc, ring, 0.0, 0.0, 5.0, 21.0, (90, 90, 90), 3, rnd_of(2), None, area(ring), None, 3,
                         "apartment")
    assert rise == 0.0 and len(col) >= 2
    assert max(z1 for _, _, z1 in col) == 26.0 and all(z0 == 5.0 for _, z0, _ in col)
    top = max(p[1] for p in acc.pos)
    assert top <= 26.0 + bg.PARAPET_H + 2.4 + 1.5  # parapet, plus stairwell box and tank on the main wing


if __name__ == "__main__":
    for k, fn in list(globals().items()):
        if k.startswith("test_") and callable(fn):
            fn()
            print("ok", k)
