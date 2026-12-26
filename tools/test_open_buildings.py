"""Self-check for the Google Open Buildings outlines beside OSM (43_open_buildings.py, open_buildings.py, s2_cells.py):
the right file is picked for a place, a row is read and filtered, OSM always wins, nothing stands on a runway or water,
small sheds far from any airport are left out, and a rebuild gives the same ids.
No data/ files needed. Run: tools/.venv/bin/python tools/test_open_buildings.py"""
import importlib.util
import sys
from collections import defaultdict
from pathlib import Path
from types import SimpleNamespace

import numpy as np

sys.path.insert(0, str(Path(__file__).parent))
import common as c  # noqa: E402
import region_defs  # noqa: E402
import s2_cells  # noqa: E402
import open_buildings as OB  # noqa: E402
from building import tags as BT  # noqa: E402

spec = importlib.util.spec_from_file_location("ob43", Path(__file__).parent / "43_open_buildings.py")
ob43 = importlib.util.module_from_spec(spec)
spec.loader.exec_module(ob43)

ROW = '{lat},{lon},{area},{conf},"POLYGON(({ring}))",7JMF6JCX+PQC8\n'


def square(x, y, s):
    return np.array([[x, y], [x + s, y], [x + s, y + s], [x, y + s]], float)


def fill_with(items):
    f = OB.Fill(None, set(), regions=())
    for k, (ring) in enumerate(items):
        key = tuple(int(v) for v in np.floor(ring.mean(0) / c.TILE_SIZE))
        f.tiles.setdefault(key, []).append((OB.FIRST_ID + k, ring))
    return f


def test_the_cell_of_a_place():
    assert s2_cells.token(69.6494, 23.2218, 6) == "3951"  # Bhuj: a row of the published file 3951 lies there
    assert s2_cells.token(70.2838, 23.4617, 6) == "3951"  # and so does this one
    assert len(s2_cells.token(-122.0841, 37.4220, 12)) == 7
    assert s2_cells.cells_of_boxes([(72.5, 22.9, 72.8, 23.2)], 6) >= {s2_cells.token(72.63, 23.07, 6)}


def test_rows_are_read_and_filtered():
    ring = "72.6000000 23.0000000, 72.6001000 23.0000000, 72.6001000 23.0001000, 72.6000000 23.0000000"
    rows = [ROW.format(lat=23.0, lon=72.6, area=50.0, conf=0.9, ring=ring),
            ROW.format(lat=23.0, lon=72.6, area=50.0, conf=0.5, ring=ring),  # not sure enough
            ROW.format(lat=25.0, lon=72.6, area=50.0, conf=0.9, ring=ring)]  # outside the circles
    info, off, pts = ob43.parse(rows, ob43.raster([(72.6, 23.0, 5.0)]), 0.7)
    assert len(info) == 1 and list(off) == [0, 3] and len(pts) == 3  # open ring
    assert tuple(pts[1]) == (726001000, 230000000)


def test_only_the_wanted_circles():
    reg = region_defs.default()["kerala_south"]
    assert len(ob43.circles(reg)) == len(reg.open_buildings["zones"]) < len(reg.zones)
    guj = region_defs.default()["gujarat"]
    assert len(ob43.circles(guj)) == len(guj.zones)
    assert region_defs.default()["mumbai_pune"].open_buildings is None


def test_osm_wins_and_nothing_stands_on_pavement_or_water():
    free, touching, on_osm = square(100, 100, 10), square(210, 200, 10), square(303, 303, 10)
    on_runway, on_water, on_island = square(1000, 5, 10), square(2005, 2005, 10), square(2045, 2045, 10)
    f = fill_with([free, touching, on_osm, on_runway, on_water, on_island])
    osm = {(0, 0): [square(200, 200, 10.5), square(300, 300, 10)]}
    blocked = OB.pavement([{"kind": "runway", "pts": [[500, 0], [1500, 0]]}], [],
                          [{"o": square(2000, 2000, 100).tolist(), "i": [square(2040, 2040, 30).tolist()]}])
    out = defaultdict(list)
    f.add(out, osm, blocked)
    got = [BT.pack(BT.Bld(id=OB.FIRST_ID + k, rings=[(r, [])])) for k, r in ((0, free), (1, touching), (5, on_island))]
    assert out[(0, 0)] == got, f.stats
    assert f.stats["on OSM"] == 1 and f.stats["on pavement or water"] == 2 and f.stats["added"] == 3


def test_osm_in_the_next_tile_counts():
    edge = c.TILE_SIZE
    f = fill_with([square(edge - 12, 50, 10)])
    out = defaultdict(list)
    f.add(out, {(1, 0): [square(edge - 9, 50, 20)]}, np.zeros(0, object))
    assert not out and f.stats["on OSM"] == 1


def test_a_full_tile_keeps_its_largest():
    old, OB.MAX_TILE = OB.MAX_TILE, 3
    try:
        f = fill_with([square(100, 100, 5), square(200, 100, 20), square(300, 100, 9), square(400, 100, 12)])
        out = defaultdict(list, {(0, 0): [b"osm"]})
        f.add(out, {}, np.zeros(0, object))
    finally:
        OB.MAX_TILE = old
    assert len(out[(0, 0)]) == 3 and out[(0, 0)][0] == b"osm", "OSM is never dropped"
    ids = [BT._HEAD.unpack_from(r, 0)[0] - OB.FIRST_ID for r in out[(0, 0)][1:]]
    assert ids == [1, 3] and f.stats["over the tile limit"] == 2


def test_small_sheds_only_near_an_airport():
    f = OB.Fill(None, set(), regions=())
    fwd = SimpleNamespace(many=lambda p: np.asarray(p) * 100000.0)  # 1 degree = 100 km
    z = {"info": np.array([[30, .9], [30, .9], [90, .9]], np.float32), "off": np.array([0, 4, 8, 12]),
         "pts": np.concatenate([np.round(square(x, 0.1, 0.0001) * 1e7).astype(np.int32) for x in (0.1, 0.5, 0.52)])}
    tiles = {(tx, ty) for tx in range(20) for ty in range(3)}
    f._read(z, fwd, tiles, np.array([[10000.0, 10000.0]]), 12000.0, 60.0)
    kept = [i for items in f.tiles.values() for i in items]
    assert len(kept) == 2 and f.stats["far small"] == 1, f.stats
    ids = {i for i, _ in kept}
    assert len(ids) == 2 and all(OB.FIRST_ID <= i < 1 << 62 for i in ids)
    assert OB.stable_id(*z["pts"][0]) in ids  # from the position: the same after a rebuild


def test_many_points_at_once_are_the_same_points():
    fwd, p = c.transformer(), np.array([[72.6, 23.0], [76.9, 8.5], [73.4, 18.75]])
    assert np.allclose(fwd.many(p), [fwd(*q) for q in p], atol=1e-6)


def test_a_wrong_zone_name_is_refused():
    d = {"id": "x", "label": "x", "order": 9, "kind": "zones", "dem": {"source": "x", "res_m": 30.0},
         "imagery": {"source": "x", "res_m": 20.0, "level": 1}, "airports": {"icao_prefixes": []}, "buildings": {},
         "zones": [[72.0, 21.0, 10, "A"]], "open_buildings": {"min_confidence": 0.7, "zones": ["B"]}}
    try:
        region_defs._region(d, "x.json")
    except ValueError as e:
        assert "'B'" in str(e)
    else:
        raise AssertionError("a zone that does not exist must be refused")


if __name__ == "__main__":
    tests = [(n, f) for n, f in globals().items() if n.startswith("test_") and callable(f)]
    for name, fn in tests:
        fn()
        print("ok", name)
    print(f"all {len(tests)} passed")
