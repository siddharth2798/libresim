"""Self-check for tools/state_check.py. No data/ files. Run: tools/.venv/bin/python tools/test_state_check.py"""
import gzip
import sys
import tempfile
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).parent))
import state_check as S  # noqa: E402


def runway(a, b, length, width=45.0):
    return {"ends": [{"ident": a}, {"ident": b}], "length": length, "width": width}


AIP = {"elev_ft": 100.0, "runways": [{"length": 2900.0, "width": 45.0, "ends": {"04": {}, "22": {}}}]}
OURS = {"elev_m": 30.5, "runways": [{"length_m": 1800.0, "le": {"ident": "04"}, "he": {"ident": "22"}}]}


def flagged(*a):
    return [ln for ln in S.compare("VAXX", *a) if ln.startswith("!")]


def test_a_runway_as_published_is_quiet():
    assert flagged(AIP, [runway("22", "04", 2910.0)], OURS, []) == []


def test_a_stopway_is_not_runway_length():
    r = runway("04", "22", 3300.0)
    assert flagged(AIP, [r], OURS, [])
    r["ends"][0]["rex"] = 400.0
    assert flagged(AIP, [r], OURS, []) == []


def test_each_difference_is_named():
    for built, ours, word in [([runway("04", "22", 2500.0)], OURS, "2900 m published"), ([runway("04", "22", 2900.0, 30.0)], OURS, "wide"),
                              ([runway("05", "23", 2900.0)], OURS, "not built"), ([runway("04", "22", 2900.0)], {**OURS, "elev_m": 40.0}, "elevation")]:
        lines = flagged(AIP, built, ours, [])
        assert any(word in ln for ln in lines), (word, lines)
    assert any("not published" in ln for ln in flagged(AIP, [runway("04", "22", 2900.0), runway("09", "27", 900.0)], OURS, []))


def test_an_airport_outside_the_eaip_is_held_against_ourairports():
    assert flagged(None, [runway("04", "22", 1810.0)], OURS, []) == []
    assert flagged(None, [runway("04", "22", 2600.0)], OURS, []) and flagged(None, [runway("09", "27", 1800.0)], OURS, [])


def test_built_land_is_read_at_the_level_the_region_has():
    keep = S.c.OUT
    with tempfile.TemporaryDirectory() as d:
        S.c.OUT = Path(d)
        try:
            assert S.built_km2(0.0, 0.0) is None
            w = Path(d) / "terrain/wc/1"
            w.mkdir(parents=True)
            for i in (-1, 0):
                for j in (-1, 0):
                    (w / f"{i}_{j}.r8.gz").write_bytes(gzip.compress(np.full((S.c.IMG_N,) * 2, S.BUILT, np.uint8).tobytes()))
            assert abs(S.built_km2(0.0, 0.0) - np.pi * 100.0) < 1.0  # all of the 10 km circle
        finally:
            S.c.OUT = keep


def test_boxes_cover_only_the_states_own_squares():
    import shapely
    c = S.CELL
    regs = [{"id": "old", "south_m": -1e9}, {"id": "new"}]
    borders = {"A": shapely.box(0, 0, 2.9 * c, c), "B": shapely.box(2.9 * c, 0, 5 * c, c), "C": shapely.box(0, c, c, 2 * c)}
    assert S.boxes("new", ["A"], borders, regs) == [[0.0, 0.0, 3 * c, c]]
    assert S.boxes("new", ["A", "C"], borders, regs) == [[0.0, 0.0, 3 * c, c], [0.0, c, c, 2 * c]]
    assert S.boxes("old", ["A"], borders, regs) == []  # there already


def test_rectangles_cover_each_cell_once():
    cells = {(0, 0), (1, 0), (0, 1), (1, 1), (2, 1), (5, 5)}
    got = [(i, j) for a, b, x, y in S.rectangles(cells) for i in range(a, x) for j in range(b, y)]
    assert sorted(got) == sorted(cells)


def test_a_district_belongs_to_one_state():
    names = [n for v in S.BY_DISTRICT.values() for n in v]
    assert len(names) == len(set(names))


if __name__ == "__main__":
    for k, f in list(globals().items()):
        if k.startswith("test_"):
            f()
            print("ok", k)
