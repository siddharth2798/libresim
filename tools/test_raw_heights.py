#!/usr/bin/env python3
"""Steps run again by themselves give what a full build gives: 11_landclass.py takes low ground for sea, and must not see
the ground that 17_airport_fixups.py has raised since (raw_heights.py). No data/ needed, only GDAL.

Failed on 2026-12-17: after a run that skipped step 02, some water next to airports had become land.
Run: tools/.venv/bin/python tools/test_raw_heights.py"""
import gzip
import importlib.util
import json
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

import numpy as np
from osgeo import gdal

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
gdal.UseExceptions()
import common as c  # noqa: E402
import raw_heights  # noqa: E402


def load(name, file):
    spec = importlib.util.spec_from_file_location(name, HERE / file)
    m = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(m)
    return m


class RawHeights(unittest.TestCase):
    """One level-0 tile, all sea; the airport fix raises a part of it to 8 m."""

    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        w = Path(tmp.name)
        self.t = w / "processed" / "terrain"
        for d in ("h/0", "lc/0"):
            (self.t / d).mkdir(parents=True)
        (w / "raw" / "imagery").mkdir(parents=True)
        for k, v in {"OUT": w / "processed", "RAW": w / "raw"}.items():
            p = mock.patch.object(c, k, v)
            p.start()
            self.addCleanup(p.stop)
        p = mock.patch.object(raw_heights, "T", self.t)
        p.start()
        self.addCleanup(p.stop)
        self.addCleanup(raw_heights.patched.cache_clear)
        (self.t / "meta.json").write_text(json.dumps({"tile_n": c.TILE_N, "h_scale": c.H_SCALE, "h_offset": c.H_OFFSET,
                                                      "levels": [{"level": 0, "tiles": {"0_0": [0, 0]}}]}))
        ds = gdal.GetDriverByName("GTiff").Create(str(w / "raw/imagery/s2.tif"), 64, 64, 3, gdal.GDT_Byte)
        ds.SetGeoTransform((0, c.TILE_SIZE / 64, 0, c.TILE_SIZE, 0, -c.TILE_SIZE / 64))
        for b in (1, 2, 3):
            ds.GetRasterBand(b).Fill(90)
        ds = None
        self.step_02()
        self.land = load("step11", "11_landclass.py")
        self.io = load("fixups_io", "airport_fixups_io.py")

    def step_02(self, metres=0.0):
        h = np.full((c.TILE_N + 1, c.TILE_N + 1), round((metres - c.H_OFFSET) / c.H_SCALE), "<u2")
        h.tofile(self.t / "h/0/0_0.r16")

    def step_17(self):
        tiles = self.io.Tiles()
        tiles.prepare()
        h = tiles.read_h(0, 0, 0)
        h[: c.TILE_N // 2] = 8.0
        tiles.write_h(0, 0, 0, h)
        tiles.save()

    def step_11(self):
        raw_heights.patched.cache_clear()  # every step is a new process
        self.land.classify((0, 0, [], [], {"areas": [], "lines": []}))
        a = np.frombuffer(gzip.decompress((self.t / "lc/0/0_0.r8.gz").read_bytes()), np.uint8)
        return float((a == 255).mean())

    def test_the_land_class_is_the_same_before_and_after_the_airport_fixes(self):
        self.assertEqual(self.step_11(), 1.0)
        self.step_17()
        self.assertEqual(self.step_11(), 1.0, "run again by itself")
        self.step_17()
        self.assertEqual(self.step_11(), 1.0, "and once more")

    def test_new_heights_win_over_an_old_original(self):
        self.step_17()
        self.step_02(50.0)
        self.assertEqual(self.step_11(), 0.0, "step 02 made the tile again: the saved original is out of date")


if __name__ == "__main__":
    unittest.main(verbosity=1)
