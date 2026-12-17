"""Self-check: the field relief baked into the terrain heights (tools/terrain_relief.py, step 17).

The relief used to be a vertex offset in the terrain shader that the flight model never saw, so aircraft sank up to
2 m into fields. Now it is in the height tiles. Checks: bounded and gentle, deterministic, zero on water and airfields,
and neighbouring blocks agree on their shared samples at levels 0-2 (no seams). No data/ files needed.
Run: tools/.venv/bin/python tools/test_terrain_relief.py
"""
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).parent))
import common as c  # noqa: E402
import terrain_relief as TR  # noqa: E402

L2 = 4 * c.TILE_SIZE


class FakeLC:
    """Water west of x = WEST (a coast), land elsewhere."""
    WEST = -2000.0

    def water(self, x, y):
        return x < self.WEST


def _fields():
    # an aerodrome straddling the edge between blocks (0, 0) and (1, 0), and a taxiway crossing it
    poly = np.array([(L2 - 800.0, 3000.0), (L2 + 600.0, 3000.0), (L2 + 600.0, 4200.0), (L2 - 800.0, 4200.0)])
    rw = {"runways": [], "taxiways": [{"width": 23.0, "pts": [[L2 - 3000.0, 9000.0, 0.0], [L2 + 3000.0, 9100.0, 0.0]]}]}
    return TR.airfields([{"pts": poly.tolist()}], rw)


def test_bounded_and_gentle():
    x, y = np.meshgrid(np.arange(-20000.0, 20000.0, c.DEM_RES), np.arange(-5000.0, 5000.0, c.DEM_RES))
    r = TR.relief(x, y)
    assert np.abs(r).max() <= TR.PEAK_M + 1e-9, r.max()
    assert r.std() > 0.3, f"too flat to see: std {r.std():.2f} m"
    slope = max(np.abs(np.diff(r, axis=0)).max(), np.abs(np.diff(r, axis=1)).max()) / c.DEM_RES
    assert slope < 0.06, f"slope {slope:.3f}"
    assert np.array_equal(r, TR.relief(x, y)), "not deterministic"


def test_zero_on_water_and_airfields():
    x0, y0 = -4000.0, 2000.0
    X, Y = np.meshgrid(x0 + np.arange(600) * c.DEM_RES, y0 + np.arange(400) * c.DEM_RES)
    fields = ([np.array([(4000.0, 6000.0), (6000.0, 6000.0), (6000.0, 7000.0), (4000.0, 7000.0)])], [])
    w = TR.weight(X, Y, FakeLC(), fields)
    assert w[X < FakeLC.WEST].max() == 0.0, "relief on water"
    inside = (X > 4000) & (X < 6000) & (Y > 6000) & (Y < 7000)
    assert w[inside].max() == 0.0, "relief on the airfield"
    near = (X > 4000) & (X < 6000) & (Y > 7000) & (Y < 7000 + TR.AD_PAD_M)
    assert w[near].max() == 0.0, "relief within the airfield pad"
    far = (X > 8000) & (Y < 4000)
    assert w[far].min() == 1.0, "faded far from water and airfields"
    assert 0.0 < w.mean() < 1.0


def test_blocks_agree_on_shared_samples():
    lc, fields = FakeLC(), _fields()
    a = TR.block_deltas(0, 0, lc, fields)
    b = TR.block_deltas(1, 0, lc, fields)
    for level in range(3):
        m, n = TR.MARGIN >> level, 4 * c.TILE_N >> level
        ea = a[level][m:m + n + 1, m + n]  # east edge of block (0, 0)
        eb = b[level][m:m + n + 1, m]      # west edge of block (1, 0)
        assert np.abs(ea).max() > 0.0
        assert np.allclose(ea, eb, atol=1e-9), f"level {level}: seam up to {np.abs(ea - eb).max():.4f} m"


def test_whole_tiles_written_once():
    class FakeTiles:
        metas = {"meta.json": {"levels": [{"level": 0, "tiles": {"0_0": [0, 0], "1_0": [0, 0]}},
                                          {"level": 1, "tiles": {"0_0": [0, 0]}}]}}
        written = {}

        def read_h(self, level, tx, ty):
            lv = self.metas["meta.json"]["levels"]
            if level < len(lv) and f"{tx}_{ty}" in lv[level]["tiles"]:
                return np.full((c.TILE_N + 1, c.TILE_N + 1), 50.0)
            return None

        def read_lc(self, level, tx, ty):
            return np.zeros((TR.LCN, TR.LCN), np.uint8) if level == 0 and ty == 0 and tx in (-1, 0, 1, 2) else None

        def write_h(self, level, tx, ty, a):
            assert (level, tx, ty) not in self.written, "tile written twice"
            self.written[(level, tx, ty)] = a

    t = FakeTiles()
    n = TR.apply(t, [], {"runways": [], "taxiways": []})
    assert n == 3 and set(t.written) == {(0, 0, 0), (0, 1, 0), (1, 0, 0)}, t.written.keys()
    a, b = t.written[(0, 0, 0)], t.written[(0, 1, 0)]
    assert np.array_equal(a[:, -1], b[:, 0]), "shared edge differs"
    assert np.abs(a - 50.0).max() <= TR.PEAK_M and np.abs(a - 50.0).max() > 0.5


if __name__ == "__main__":
    fails = 0
    for name, fn in list(globals().items()):
        if name.startswith("test_") and callable(fn):
            try:
                fn()
                print("ok  ", name)
            except AssertionError as e:
                fails += 1
                print("FAIL", name, e)
    sys.exit(1 if fails else 0)
