"""Self-check for building massing (docs/BUILDINGS-PLAN.md B3): podium + tower setbacks, courtyards and building:part
volumes (building/massing.py, building/footprints.py, building_geom.add_building). Heights never exceed the building's
height, setbacks stay inside the footprint, .col volumes follow the sections, courtyard walls face into the courtyard,
parts keep their min_height and tagged top. No data/ files needed. Run: python3 tools/test_building_massing.py
"""
import math
import sys
from pathlib import Path

import numpy as np
from shapely.geometry import Polygon

sys.path.insert(0, str(Path(__file__).parent))
from building import footprints as bf  # noqa: E402
from building import geom as bg  # noqa: E402
from building import massing as bm  # noqa: E402
from building import tags as BT  # noqa: E402

BASE = 5.0


def rnd_of(seed):
    return lambda k: (math.sin(seed * 12.9898 + k * 37.719) * 43758.5453) % 1.0


def rect(w, d, ox=0.0, oy=0.0):
    return np.array([[ox, oy], [ox + w, oy], [ox + w, oy + d], [ox, oy + d]], float)


def build(ring, h, cls_name, holes=(), seed=1):
    acc = bg.Acc()
    a = abs(bf.area(ring))
    rise, col = bm.build(acc, ring, 0.0, 0.0, BASE, h, (120, 110, 100), 7, rnd_of(seed), None, a, None, 4,
                         cls_name, holes)
    return acc, rise, col


def test_podium_and_tower_inside_and_never_taller():
    for seed in range(30):
        ring = rect(30 + seed, 40)
        h = 30 + 2.5 * seed
        plan = bm.setback_plan("tower", ring, abs(bf.area(ring)), h, rnd_of(seed))
        assert plan is not None and 2 <= len(plan) <= 3
        outer = Polygon(ring).buffer(1e-6)
        prev_top = 0.0
        for r, z_a, z_b in plan:
            assert outer.contains(Polygon(r)), "setback outside the footprint"
            assert z_a == prev_top and z_b > z_a
            prev_top = z_b
        assert abs(prev_top - h) < 1e-9
        acc, rise, col = build(ring, h, "tower", seed=seed)
        top = max(p[1] for p in acc.pos)
        assert rise == 0.0 and top <= BASE + h + bg.PARAPET_H + 2.6 + 1.5 + 1e-6  # parapet + rooftop box at most
        assert len(col) == len(plan) and max(z1 for _, _, z1 in col) == BASE + h
        assert all(z0 == BASE for _, z0, _ in col)
        assert len(set(lo | hi << 8 for lo, hi, _, _ in acc.c1)) >= 2  # podium and tower each lay out their floors


def test_tower_sections_count_floors_from_the_street():
    ring = rect(40, 40)
    acc, _, _ = build(ring, 60.0, "tower")
    feet = [(p, c) for p, c in zip(acc.pos, acc.c1) if c[3] not in (0, 255)]
    assert feet, "upper sections should start part way up the facade (wall byte between 0 and 255)"
    for p, c in feet:
        full = (c[0] | c[1] << 8) / 100.0
        assert abs((p[1] - BASE) / full * 255 - c[3]) < 1.5


def test_no_setback_for_houses_small_blocks_or_short_towers():
    assert bm.setback_plan("house", rect(40, 40), 1600, 30, rnd_of(1)) is None
    assert bm.setback_plan("apartment", rect(20, 20), 400, 40, rnd_of(1)) is None
    assert bm.setback_plan("apartment", rect(40, 40), 1600, 15, rnd_of(1)) is None
    thin = rect(60, 7)
    assert bm.setback_plan("tower", thin, 420, 50, rnd_of(1)) is None  # the inset would leave too little
    acc, rise, col = build(rect(12, 10), 6.0, "house")
    assert len(col) == 1 and col[0][2] == BASE + 6.0


def test_courtyard_walls_face_in_and_roof_has_a_hole():
    ring = rect(40, 40)
    hole = rect(12, 12, 14, 14)[::-1]  # CW
    holes = bf._holes(ring, [hole[::-1]])
    assert len(holes) == 1 and bf.area(holes[0]) < 0
    acc, _, col = build(ring, 12.0, "apartment", holes)
    p = np.asarray(acc.pos, float)
    enu = np.stack([p[:, 0], -p[:, 2], p[:, 1]], 1)
    ix = np.asarray(acc.idx).reshape(-1, 3)
    a, b, c = enu[ix[:, 0]], enu[ix[:, 1]], enu[ix[:, 2]]
    n = -np.cross(b - a, c - a)
    cen = (a + b + c) / 3
    hc = np.array([20.0, 20.0])
    in_hole = (np.abs(cen[:, 0] - hc[0]) < 6.01) & (np.abs(cen[:, 1] - hc[1]) < 6.01)
    walls = np.abs(n[:, 2]) < 1e-6
    hole_walls = walls & in_hole
    assert hole_walls.sum() == 8
    assert np.all(np.einsum("ij,ij->i", n[hole_walls][:, :2], hc - cen[hole_walls][:, :2]) > 0)
    roof = ~walls
    assert not np.any(roof & in_hole & (np.abs(cen[:, 0] - hc[0]) < 5) & (np.abs(cen[:, 1] - hc[1]) < 5))
    roof_area = np.linalg.norm(n[roof], axis=1).sum() / 2
    assert abs(roof_area - (1600 - 144)) < 1.0, roof_area
    assert col == [(ring, BASE, BASE + 12.0)]


def test_bad_courtyards_are_dropped():
    ring = rect(30, 30)
    out = rect(10, 10, 25, 25)  # crosses the wall
    tiny = rect(2, 2, 10, 10)  # a light well
    ok = rect(8, 8, 3, 3)
    clash = rect(8, 8, 6, 6)  # overlaps ok
    holes = bf._holes(ring, [out, tiny, ok, clash])
    assert len(holes) == 1 and np.allclose(sorted(map(tuple, holes[0])), sorted(map(tuple, ok)))


def test_parts_assign_cover_and_span():
    parent = BT.from_tags(1, {"building": "yes"}, [(rect(20, 20), [])])
    part_hi = BT.from_tags(2, {"building:part": "yes", "height": "40", "min_height": "10"}, [(rect(10, 20), [])], True)
    part_lo = BT.from_tags(3, {"building:part": "yes"}, [(rect(10, 20, 10), [])], True)
    stray = BT.from_tags(4, {"building:part": "yes"}, [(rect(5, 5, 100, 100), [])], True)
    items = [bf.Fp(parent, 0, rect(20, 20), 400.0, np.array([10.0, 10.0]))]
    parts = [bf.Fp(b, 0, b.rings[0][0], abs(bf.area(b.rings[0][0])), b.rings[0][0].mean(0))
             for b in (part_hi, part_lo, stray)]
    by, covered, alone = bf.assign_parts(items, parts)
    assert covered == {0} and len(by[0]) == 2 and len(alone) == 1
    assert bf.part_span(parts[0], 9.0) == (10.0, 40.0)
    assert bf.part_span(parts[1], 9.0) == (0.0, 9.0)
    weird = BT.from_tags(5, {"building:part": "yes", "height": "6", "min_height": "30"}, [(rect(4, 4), [])], True)
    lo, hi = bf.part_span(bf.Fp(weird, 0, rect(4, 4), 16.0, np.array([2.0, 2.0])), 9.0)
    assert hi == 6.0 and 0.0 <= lo < hi  # never empty, never above the tagged top
    few = [parts[1]]
    assert bf.assign_parts(items, few)[1] == {0}
    small = [bf.Fp(part_lo, 0, rect(5, 5), 25.0, np.array([2.5, 2.5]))]
    assert bf.assign_parts(items, small)[1] == set()  # 25 of 400 m2: the parent is drawn, the part is not


if __name__ == "__main__":
    for k, fn in list(globals().items()):
        if k.startswith("test_") and callable(fn):
            fn()
            print("ok", k)
