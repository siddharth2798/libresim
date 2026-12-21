#!/usr/bin/env python3
"""Self-check: a levelled airport (17_airport_fixups.py LEVELLED) loses the hill its builders cut.

Navi Mumbai (VANM) was built after the Copernicus DEM: the Ulwe hill, 85 m high and 300 m south of the runway,
stood outside the OSM aerodrome outline, so step 17 levelled the outline to 8 m and left the hill beside the
runway with a steep ramp up to it (imagery of the cut ground stretched over that ramp as a pale smear).
Failed on 2026-12-20: heights 300-600 m beside the runway stayed 50-85 m. Checks, on synthetic tiles: the hill that
pierces the transitional surface is cut to the platform, a hill clear of those surfaces stays, the ground
stays smooth, and the land class of the cut is bare (no trees). No data/ files needed.
Run: tools/.venv/bin/python tools/test_hill_cut.py
"""
import importlib.util
import sys
import unittest
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import common as c  # noqa: E402

spec = importlib.util.spec_from_file_location("fixups17", HERE / "17_airport_fixups.py")
F = importlib.util.module_from_spec(spec)
spec.loader.exec_module(F)

ELEV = F.LEVELLED["VANM"]
X0, X1, Y = 40000.0, 43700.0, 40000.0  # runway centreline, west to east
CUT_HILL = (40600.0, Y - 500.0, 85.0, 350.0)    # x, y, height, radius: pierces the transitional surface
KEPT_HILL = (43300.0, Y - 1300.0, 150.0, 250.0)  # 1.3 km off the centreline, clear of it


def ground(x, y):
    h = np.full(np.shape(x), 3.0)
    for hx, hy, top, r in (CUT_HILL, KEPT_HILL):
        h = np.maximum(h, top * np.exp(-((x - hx) ** 2 + (y - hy) ** 2) / (2 * (r / 2) ** 2)))
    return h


class FakeTiles:
    """Heights from ground(); land class all forest (class 1); writes kept."""

    def __init__(self):
        self.h, self.lc = {}, {}

    def read_h(self, level, tx, ty):
        if (level, tx, ty) in self.h:
            return self.h[(level, tx, ty)].copy()
        size, res = c.TILE_SIZE * 2 ** level, c.DEM_RES * 2 ** level
        xs = tx * size + np.arange(F.N + 1) * res
        ys = ty * size + np.arange(F.N + 1) * res
        return ground(*np.meshgrid(xs, ys))

    def write_h(self, level, tx, ty, a):
        self.h[(level, tx, ty)] = a

    def read_lc(self, level, tx, ty):
        return self.lc.get((level, tx, ty), np.ones((F.LCN, F.LCN), np.uint8)).copy()

    def write_lc(self, level, tx, ty, a):
        self.lc[(level, tx, ty)] = a

    def height(self, x, y):
        tx, ty = int(x // c.TILE_SIZE), int(y // c.TILE_SIZE)
        a = self.read_h(0, tx, ty)
        return a[int(round((y - ty * c.TILE_SIZE) / c.DEM_RES)), int(round((x - tx * c.TILE_SIZE) / c.DEM_RES))]


def airport():
    # outline north of the runway (the hill to the south is outside it, as at VANM)
    ad = {"icao": "VANM", "name": "test", "pts": [[X0 - 300, Y - 150], [X1 + 300, Y - 150], [X1 + 300, Y + 2000],
                                                 [X0 - 300, Y + 2000], [X0 - 300, Y - 150]]}
    rw = {"runways": [{"ends": [{"x": X0, "y": Y}, {"x": X1, "y": Y}], "width": 45.0}], "taxiways": []}
    return ad, rw


class HillCut(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.t = FakeTiles()
        ad, rw = airport()
        cls.n, _tw, _nz, cls.hill = F.fix_heights(cls.t, ad, rw, None)
        F.paved_polys = lambda rw, lo, hi: []  # no aeroways.json here
        F.fix_landclass(cls.t, ad, rw, cls.hill)

    def test_hill_beside_the_runway_is_cut(self):
        self.assertIsNotNone(self.hill, "no hill was cut")
        worst = max(self.t.height(x, y) for x in np.arange(X0, X1, 60.0) for y in np.arange(Y - 1000, Y, 30.0))
        self.assertLess(worst, ELEV + 3.0, f"ground beside the runway still reaches {worst:.0f} m")

    def test_hill_clear_of_the_surfaces_stays(self):
        hx, hy, top, _r = KEPT_HILL
        self.assertGreater(self.t.height(hx, hy), top - 5.0, "a real hill clear of the runway was flattened")

    def test_ground_stays_smooth(self):
        xs = np.arange(X0 - 1500, X1 + 1500, c.DEM_RES)
        for y in np.arange(Y - 2200, Y + 200, 150.0):
            h = np.array([self.t.height(x, y) for x in xs])
            if y < Y - 900:  # the kept hill is real, steep terrain
                h = h[xs < KEPT_HILL[0] - 2 * KEPT_HILL[3]]
            slope = np.abs(np.diff(h)).max() / c.DEM_RES
            self.assertLess(slope, 0.25, f"a {slope:.0%} step at y = {y:.0f}")

    def test_cut_ground_is_bare(self):
        hx, hy = CUT_HILL[:2]
        size = c.TILE_SIZE
        tx, ty = int(hx // size), int(hy // size)
        a = self.t.lc.get((0, tx, ty))
        self.assertIsNotNone(a, "land class not written over the cut")
        px = size / F.LCN
        i, j = int((hx - tx * size) / px), int((ty * size + size - hy) / px)
        self.assertEqual(int(a[j, i]), 0, "trees left on the cut hill")


if __name__ == "__main__":
    unittest.main()
