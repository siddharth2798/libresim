"""Self-check for tagged structures (docs/BUILDINGS-PLAN.md B3b; building/structure_tags.py, building/structure_mesh.py): tag routing,
the STR1 file round trip, and meshes for every kind: indices in range, no degenerate triangles, heights never
above the tagged value, the .col volume covers the mesh, canopy posts stand inside the outline.
No data/ files needed. Run: python3 tools/test_structures.py
"""
import math
import sys
import tempfile
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).parent))
from building import geom as bg  # noqa: E402
from building import structure_mesh as sm  # noqa: E402
from building import structure_tags as ST  # noqa: E402

GROUND = 12.0


def ground(xs, ys):
    return np.full(np.shape(xs), GROUND)


def mesh(s):
    acc = bg.Acc()
    col = sm.build(acc, s, ground, 0.0, 0.0)
    return acc, col


def check(acc):
    p = np.asarray(acc.pos, float)
    ix = np.asarray(acc.idx).reshape(-1, 3)
    assert len(ix) and ix.max() < len(p) and ix.min() >= 0
    a, b, c = p[ix[:, 0]], p[ix[:, 1]], p[ix[:, 2]]
    area = 0.5 * np.linalg.norm(np.cross(b - a, c - a), axis=1)
    assert (area > 1e-6).all(), "degenerate triangle"
    assert all(v[2] == sm.BAND_STRUCT for v in acc.c1)
    return p


def test_routing():
    assert ST.kind_of({"man_made": "chimney"}, node=True) == ST.CHIMNEY
    assert ST.kind_of({"man_made": "storage_tank", "building": "yes"}) == ST.TANK  # not drawn twice as a prism
    assert ST.kind_of({"building": "storage_tank"}) == ST.TANK
    assert ST.kind_of({"building": "roof", "amenity": "fuel"}) == ST.CANOPY
    assert ST.kind_of({"building": "roof"}, node=True) is None  # a canopy needs its outline
    assert ST.kind_of({"building:part": "roof"}) is None
    assert ST.kind_of({"building": "yes"}) is None and ST.kind_of({"man_made": "pier"}) is None
    assert ST.kind_of({"amenity": "fuel"}) is None  # the station ground is not a canopy


def test_round_trip():
    ss = [ST.from_tags(-5, ST.CHIMNEY, {"height": "60 m"}, 10.5, -3.25),
          ST.from_tags(9, ST.CANOPY, {}, 1.0, 2.0, [(0, 0), (8, 0), (8, 6), (0, 6)])]
    with tempfile.TemporaryDirectory() as d:
        f = Path(d) / "1_2.bin"
        f.write_bytes(ST.MAGIC + b"".join(ST.pack(s) for s in ss))
        back = ST.read_tile(f)
        assert ST.read_tile(Path(d) / "missing.bin") == []
    assert [b.id for b in back] == [-5, 9] and back[0].height == 60.0 and math.isnan(back[1].height)
    assert back[1].ring == [[0, 0], [8, 0], [8, 6], [0, 6]] and back[0].ring == []


def test_round_kinds():
    for kind in (ST.CHIMNEY, ST.TANK, ST.SILO, ST.COOLING, ST.WATER):
        for tags in ({}, {"height": "33"}, {"height": "9000"}, {"diameter": "2"}):
            s = ST.from_tags(kind * 100 + 7, kind, tags, 50.0, 40.0)
            acc, col = mesh(s)
            p = check(acc)
            top = p[:, 1].max() - GROUND
            if tags.get("height") == "33":
                assert top <= 33.0 + 0.3 + 1e-3, (kind, top)  # the tagged height, base sunk 0.3 m
            assert top <= sm.MAX_H + 1.0
            (ring, z0, z1), = col
            assert z0 <= p[:, 1].min() + 1e-3 and z1 >= p[:, 1].max() - 1e-3
            r = np.hypot(p[:, 0] - 50.0, -p[:, 2] - 40.0).max()
            assert r <= np.hypot(ring[:, 0] - 50.0, ring[:, 1] - 40.0).max() + 1e-3


def test_footprint_tank_size():
    ring = [(math.cos(a) * 20, math.sin(a) * 20) for a in np.linspace(0, 2 * math.pi, 24, endpoint=False)]
    s = ST.from_tags(3, ST.TANK, {}, 0.0, 0.0, ring)
    d, h = sm.size(s)
    assert 38.0 < d < 40.5 and 5.0 <= h <= 22.0


def test_canopy():
    ring = [(0, 0), (0, 12), (20, 12), (20, 0)]  # clockwise on purpose
    s = ST.from_tags(11, ST.CANOPY, {"height": "6"}, 10.0, 6.0, ring)
    acc, col = mesh(s)
    p = check(acc)
    assert abs(p[:, 1].max() - (GROUND - 0.3 + 6.0)) < 1e-3
    (cring, z0, z1), = col
    assert abs(z1 - z0 - sm.CANOPY_T) < 1e-6
    posts = sm.posts(np.asarray(ring, float))
    assert 1 <= len(posts) <= 6
    assert all(0 < x < 20 and 0 < y < 12 for x, y in posts)
    assert sm.build(bg.Acc(), ST.from_tags(1, ST.CANOPY, {}, 0, 0, [(0, 0), (1, 0), (1, 1)]), ground, 0, 0) == []


if __name__ == "__main__":
    for k, fn in list(globals().items()):
        if k.startswith("test_") and callable(fn):
            fn()
            print("ok", k)
