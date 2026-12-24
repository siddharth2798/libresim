"""Self-check for the near-only house shapes (building/shapes.py): which houses get a verandah or an upper room, that a
verandah stands outside a long wall and an upper room inside its roof, that the colours' seed is the house's own, and
that the SHP1 block follows BDT1 without disturbing it. No data/ files needed. Run: python3 tools/test_building_shapes.py
"""
import dataclasses
import math
import struct
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).parent))
from building import clutter as cl  # noqa: E402
from building import geom as bg  # noqa: E402
from building import roofs as br  # noqa: E402
from building import shapes as bs  # noqa: E402
from building import styles as BS  # noqa: E402

GOA = dataclasses.replace(BS.by_id("goa"), verandah=1.0)
LEH = dataclasses.replace(BS.by_id("ladakh"), upper_room=1.0)
TILE = br.Roof("hipped", br.KIND_TILE)


def rnd_of(seed):
    return lambda k: (math.sin(seed * 12.9898 + k * 37.719) * 43758.5453) % 1.0


def house(angle=0.4, w=12.0, d=8.0, at=(1000.0, 5000.0)):
    ca, sa = math.cos(angle), math.sin(angle)
    return np.array([(at[0] + ca * x - sa * y, at[1] + sa * x + ca * y)
                     for x, y in ((-w / 2, -d / 2), (w / 2, -d / 2), (w / 2, d / 2), (-w / 2, d / 2))])


def one(card, roof, ring=None, cls="house", area=96.0, h=6.0, crowd=0, seed=3):
    s = bs.Shapes(0.0, 0.0)
    n = bs.add(s, card, cls, house() if ring is None else ring, area, 100.0, h, roof, crowd, rnd_of(seed),
               (90, 100, 110, 21 << 2 | 1), (0xE1, 2, 0, 0))
    return n, s


def world(row, i, j, p):
    """A unit-mesh point through an instance's transform, back in world (east, north, up)."""
    m = np.array(row[:12]).reshape(3, 4)
    x, y, z = m[:, :3] @ np.asarray(p, float) + m[:, 3]
    return np.array([x + (i + 0.5) * cl.CELL, -(z - (j + 0.5) * cl.CELL), y])


def test_verandah_stands_outside_a_long_wall():
    from shapely.geometry import Point, Polygon
    for seed in range(12):
        n, s = one(GOA, TILE, seed=seed)
        assert n == 1 and s.count(bs.VERANDAH) == 1 and s.count(bs.UPPER_ROOM) == 0
        (i, j, shape), rows = next(iter(s.groups.items()))
        ring = Polygon(house())
        eave, wall = world(rows[0], i, j, (0, 1, 1)), world(rows[0], i, j, (0, 1, 0))
        assert not ring.contains(Point(eave[:2])) and abs(ring.exterior.distance(Point(eave[:2])) - bs.V_DEPTH) < 1e-6
        assert ring.exterior.distance(Point(wall[:2])) < 1e-6
        assert abs(math.dist(wall[:2], (1000.0, 5000.0)) - 4.0) < 1e-6  # on a 12 m wall, 4 m from the middle
        assert abs(eave[2] - (100.3 + bs.V_HEIGHT)) < 1e-6
        assert np.linalg.det(np.array(rows[0][:12]).reshape(3, 4)[:, :3]) > 0  # not mirrored


def test_upper_room_stands_inside_the_roof():
    from shapely.geometry import Polygon
    for seed in range(12):
        n, s = one(LEH, None, seed=seed)
        assert n == 1 and s.count(bs.UPPER_ROOM) == 1
        (i, j, _), rows = next(iter(s.groups.items()))
        room = [world(rows[0], i, j, p) for p in ((-.5, 0, -.5), (.5, 0, -.5), (.5, 0, .5), (-.5, 0, .5))]
        assert Polygon(house()).contains(Polygon([p[:2] for p in room]))
        assert abs(room[0][2] - 106.0) < 1e-6  # on the roof


def test_who_gets_a_shape():
    assert one(GOA, TILE, crowd=2)[0] == 0  # a neighbour within 3 m
    assert one(GOA, TILE, h=2.4)[0] == 0  # too low
    assert one(GOA, TILE, cls="apartment")[0] == 0 and one(GOA, TILE, area=400.0)[0] == 0
    assert one(LEH, TILE)[0] == 0  # no room on a pitched roof
    tri = np.array([[0, 0], [12, 0], [6, 9]], float)
    assert one(GOA, TILE, ring=tri)[0] == 0
    for sid in ("mumbai", "pune", "deccan"):
        assert BS.by_id(sid).verandah == BS.by_id(sid).upper_room == 0.0, sid
    share = sum(one(BS.by_id("kerala"), TILE, seed=k)[0] for k in range(600)) / 600
    assert abs(share - BS.by_id("kerala").verandah) < 0.07, share


def test_colour_seed_is_the_house_vertex():
    acc = bg.Acc()
    bg.add_building(acc, house(), 0.0, 0.0, 100.0, 6.0, (90, 100, 110), 21, rnd_of(3), TILE, 96.0, None, 1 | 1 << 4)
    s = bs.Shapes(0.0, 0.0)
    bs.add(s, GOA, "house", house(), 96.0, 100.0, 6.0, TILE, 0, rnd_of(3), acc.c0[0], acc.c1[0])
    row = next(iter(s.groups.values()))[0]
    assert row[12] == 21 * 4 + br.KIND_TILE and row[15] == 100.0
    assert (int(row[13]) | int(row[14]) << 8) == acc.c1[0][0] | acc.c1[0][1] << 8
    assert int(row[13]) & 15 == 1  # the class


def test_pack_follows_bdt1():
    cells = cl.Cells(0.0, 0.0)
    cells.prism([(10, 10), (12, 10), (12, 12)], 0.0, 1.0, (1, 2, 3), cl.K_TANK)
    head = cl.pack(cells)[0]
    _, s = one(GOA, TILE)
    b = head + bs.pack(s, 4)
    assert b[:4] == b"BDT1" and b[len(head):len(head) + 5] == b"SHP1\x04"
    i, j, shape, _, n = struct.unpack_from("<BBBBI", b, len(head) + 8)
    assert (i, j, shape, n) == (1, 5, bs.VERANDAH, 1) and len(b) == len(head) + 16 + 64
    assert bs.pack(bs.Shapes(0.0, 0.0), 4) == b""
    assert cl.CELL * cl.TILE_CELLS == 7680.0


def main():
    tests = [(n, f) for n, f in globals().items() if n.startswith("test_") and callable(f)]
    for name, fn in tests:
        fn()
        print("ok", name)
    print(f"all {len(tests)} passed")


if __name__ == "__main__":
    main()
