"""Perimeter walls (tools/airport_walls.py): how a line is made from an outline, and that the committed game/world/
airport_walls.json is sound. Needs no data/. Run: tools/.venv/bin/python tools/test_airport_walls.py"""
import gzip
import json
import re
import sys
from pathlib import Path

import numpy as np
import shapely
from shapely.geometry import LineString, Point, Polygon

sys.path.insert(0, str(Path(__file__).parent))
import airport_rules as ar  # noqa: E402
import airport_walls as aw  # noqa: E402

RING = [(0, 0), (1000, 0), (1000, 500), (0, 500), (0, 0)]
NONE = Polygon()
DOC = json.loads(aw.OUT.read_text())
LOOKS = json.loads(aw.LOOKS.read_text())


def make(surveyed=(), tagged=None, own=False, roads=(), solid=NONE, pavement=NONE, strips=NONE):
    return aw.wall(RING, list(surveyed), tagged, own, list(roads), solid, pavement, strips)


def test_evidence():
    lines, m = make([Point(500, 3)], LineString([(1002, 100), (1002, 300)]))
    assert abs(m["aip"] - 60) <= 1 and 200 <= m["map"] <= 217 and abs(sum(m.values()) - 3000) <= 2, m
    assert make([Point(500, 60)])[1]["aip"] == 0, "a fence point far from the line does not vouch for it"
    assert make(own=True)[1] == {"aip": 0, "map": 3000, "est": 0}


def test_gate_where_a_road_crosses():
    lines, m = make(roads=[(LineString([(200, -50), (200, 50)]), 3.0)])
    assert abs(sum(g.length for g in lines) - 2990) < 1 and all(g.distance(Point(200, 0)) > 4.9 for g in lines)


def test_off_a_road_beside_it():
    road = LineString([(0, 1), (1000, 1)])  # its carriageway covers the line
    lines, _ = make(roads=[(road, 3.0)])
    low = [q for g in lines for q in g.coords if 20 < q[0] < 980 and abs(q[1]) < 50]
    assert low and all(road.distance(Point(q)) >= 3.99 for q in low), "the wall stands beside the road, not on it"


def test_strip():
    zone = aw.strip_zone([(300, 40), (2000, 40)])
    est = make(strips=zone)[0]
    assert all(g.distance(Point(600, 0)) > 1 for g in est), "an estimated wall may not stand in the graded strip"
    assert any(g.distance(Point(600, 0)) < 0.1 for g in make([Point(600, 0)], strips=zone)[0]), "a surveyed one does"


def test_a_published_strip_wins():
    """Agatti's published strip is 70 m wide: its fence, 31 m or more from the centreline, had holes in a strip of 150 m."""
    assert aw.strip_zone([(0, 0), (1300, 0)], 70.0).bounds[3] == 35.0
    assert aw.strip_zone([(0, 0), (1300, 0)], 280.0).bounds[3] == aw.strip_zone([(0, 0), (1300, 0)]).bounds[3] == 75.0
    fact = {"runways": [{"ends": ["04", "22"], "strip": [1504.0, 70.0]}, {"ends": ["10", "28"]}]}
    assert aw.strip_width(fact, ["22", "04"]) == 70.0 and aw.strip_width(fact, ["10", "28"]) is None and aw.strip_width({}, ["04", "22"]) is None


def closed(lines, but=0.0):
    """The pieces are one wall all the way round, but for openings of this many metres in all."""
    ends = [Point(q) for g in lines for q in (g.coords[0], g.coords[-1])]
    return sum(min(e.distance(o) for o in ends if o is not e) for e in ends) / 2 <= but + 0.1


def test_a_building_is_the_boundary():
    house = shapely.box(480, -20, 520, 20)
    lines, _ = make(solid=house)
    assert all(not g.crosses(house) for g in lines) and any(g.distance(house) < 0.1 for g in lines), "it ends at the face"
    assert closed(make(solid=shapely.box(480, -20, 481, 20))[0]), "a corner that only grazes the line leaves no slit"


def test_no_hole_beside_an_apron():
    """Kannur, 26 December 2026: the wall ran beside an apron and stopped there. The real one goes on (satellite picture)."""
    beside = shapely.box(400, 2, 600, 200)
    lines, m = make(pavement=beside)
    assert closed(lines) and abs(sum(m.values()) - 3000) < 2, m
    across = shapely.box(400, -60, 600, 200)  # the apron reaches past the mapped outline: the wall goes round it
    lines, m = make(pavement=across)
    assert closed(lines) and abs(sum(m.values()) - 3120) < 2, m
    assert all(g.intersection(across.buffer(-0.1)).length == 0 for g in lines) and any(g.distance(Point(500, -60)) < 0.1 for g in lines)


def test_moved_off_a_road_it_meets_no_building_and_no_other_road():
    road = (LineString([(0, 1), (1000, 1)]), 3.0)
    side = -1 if min(q[1] for g in make(roads=[road])[0] for q in g.coords if 20 < q[0] < 980) < -1 else 1
    y = 1 + 4 * side  # where the moved wall stands
    house = shapely.box(480, y - 0.6, 520, y + 0.6)
    lines, _ = make(roads=[road], solid=house)
    assert all(g.intersection(house).length < 0.1 for g in lines), "Goa: moved off a road into a house"
    lane = LineString([(300, y - 0.5), (300, y + 0.5)])  # crosses only the moved wall
    assert all(g.distance(Point(300, y)) > 3 for g in make(roads=[road, (lane, 2.0)])[0]), "a gate where the moved wall meets a road"


def test_an_outline_is_drawn_once():
    """Leh, 26 December 2026: its outline came from two files, and the wall was drawn twice."""
    again = [(x + 0.1, y) for x, y in RING[2:] + RING[1:3]]  # the same way, rounded and started elsewhere
    other = [(x + 3000, y) for x, y in RING]
    assert aw.distinct([RING, again, other]) == [RING, other]
    for icao, a in DOC["airports"].items():
        ls = [LineString([ln[i:i + 2] for i in range(0, len(ln), 2)]) for part in a["parts"] for ln in part["lines"]]
        twice = sum(g.buffer(1.0).intersection(h).length for i, g in enumerate(ls) for h in ls[i + 1:])
        assert twice < 60, f"{icao}: {twice:.0f} m of wall stands on another wall"


def test_a_strip_corner_leaves_no_hole():
    assert closed(make(strips=shapely.box(490, -50, 510, 50))[0]), "20 m of a corner"
    assert not closed(make(strips=shapely.box(400, -50, 600, 50))[0], 100), "a whole strip end stays open: nobody has seen a wall there"


def test_solids_are_the_drawn_buildings():
    import tempfile
    import common as c
    from building import obstacle_lights as OL
    ring = lambda x: np.array([(x, -5.0), (x + 20.0, -5.0), (x + 20.0, 5.0), (x, 5.0)])
    old = c.OUT
    with tempfile.TemporaryDirectory() as d:
        c.OUT = Path(d)
        (c.OUT / "buildings").mkdir()
        (c.OUT / "buildings" / "0_0.col").write_bytes(gzip.compress(OL.pack_col([(ring(100.0), 3.0, 12.0), (ring(300.0), 8.0, 9.0)])))
        got = aw.solids(LineString([(10, 0), (900, 0)]), [])
        c.OUT = old
    assert got.contains(Point(110, 0)) and not got.intersects(Point(310, 0)), "a house stops the wall, a canopy on posts does not"


def test_committed_file():
    law, base = ar.rules()["classes"]["licensed"]["boundary"], LOOKS["default"]
    assert (law["wall_m"], law["top_m"]) == (base["wall_m"], base["top_m"]) == (2.438, 0.457), "Aircraft (Security) Rules 2023, r 17"
    sheets = ar.sheets()
    for icao, a in DOC["airports"].items():
        assert icao in sheets and a["parts"][0]["look"] == icao and set(a["metres"]) == {"aip", "map", "est"}, icao
        ls = [LineString([ln[i:i + 2] for i in range(0, len(ln), 2)]) for part in a["parts"] for ln in part["lines"]]
        total = sum(g.length for g in ls)
        assert abs(total - sum(a["metres"].values())) < 0.03 * total + 20, (icao, total, a["metres"])
        assert shapely.union_all(ls).is_valid


def test_every_look_has_a_source_or_says_estimate():
    """A look that nobody has seen may not pass for a real one."""
    assert set(LOOKS["airports"]) == set(DOC["airports"])
    for icao, a in LOOKS["airports"].items():
        for look in [a] + ([a["front"]] if "front" in a else []):
            assert look["basis"] in ("photo", "estimate") and len(look["estimate"]) > 5, f"{icao}: say what is an estimate"
            assert (look["basis"] == "photo") == bool(look.get("seen")), f"{icao}: a photo look needs its photos, an estimate has none"
            for s in look.get("seen", []):
                assert s["url"].startswith("https://") and s["by"] and s["what"], icao
                assert re.match(r"(20\d\d-\d\d|undated)", s["date"]), f"{icao}: when was the picture taken?"
            if look["basis"] == "estimate":
                told = {"kind", "style"} if look.get("official", {}).get("kind") == look.get("kind") and "kind" in look else set()
                assert not set(look) & set(aw.LOOK_KEYS) - told, f"{icao}: an unseen wall takes the default look, but for an official kind"


def test_heights_follow_the_photos():
    """Every height that was read off a picture is within 0.5 m (what the reading is good for); other walls have the law's."""
    n = 0
    for icao, a in LOOKS["airports"].items():
        for look in [a, a.get("front", {})]:
            read = [aw.photo_height(s, LOOKS) for s in look.get("seen", []) if "px" in s]
            for wall, wire in read:
                n += 1
                assert abs(wall - look["wall_m"]) < 0.5 and (wire is None or abs(wire - look["top_m"]) < 0.5), (icao, wall, wire)
            if "wall_m" in look and not read:
                assert "height" in look["estimate"], f"{icao}: a height without a reading is an estimate"
    assert n >= 10
    level = {"camera_m": 2.5, "horizon": 200.0}
    assert aw.photo_height({"px": [60, 100, 300]}, level) == (5.0, 1.0)  # as far above the horizon as the foot is below: 2 x 2.5 m


def test_drawn_looks_are_the_recorded_ones():
    look, fronts = aw.looks(LOOKS)
    want = {**look, **{k + " front": v[0] for k, v in fronts.items()}}
    assert DOC["looks"] == want, "run tools/airport_walls.py"
    for k, v in want.items():
        assert v["kind"] in ("wall", "fence") and v["style"] in ("plaster", "stone", "panel", "mesh", "railing"), k
        assert (v["kind"] == "fence") == (v["style"] in ("mesh", "railing")) and v["base_m"] < v["wall_m"], k
        assert all(0.0 < c < 0.9 for q in ("body", "pier", "coping", "mortar") for c in v[q]), k
    assert {p["look"] for a in DOC["airports"].values() for p in a["parts"]} == set(want)
    assert want["VARG"]["kind"] == "wall", "Ratnagiri has a wall (Street View, April 2023)"
    assert want["VOAT"]["kind"] == "fence", "all 21 points of Agatti in the AIP say fence"
    drawn = {k: sum(DOC["airports"][k]["metres"].values()) for k in ("VADN", "VADU")}
    assert drawn["VADN"] > 6000 and drawn["VADU"] > 7000, f"pictures show the walls of Daman and Diu in the strip: {drawn}"
    two = {k for k, v in want.items() if v["body2"] != v["body"]}
    assert two == {"VAAH", "VAHS", "VAKE", "VAKS", "VAPR", "VOJK"}, f"painted in two colours in turn: {two}"


def test_sheets_match():
    """An airport with a drawn wall may not still say that it has none, and the other way round."""
    for icao, s in ar.sheets().items():
        assert (icao in DOC["airports"]) == (s["topics"]["boundary"][0] in ("partial", "estimate")), icao
        if icao in DOC["airports"]:
            m = DOC["airports"][icao]["metres"]
            want = f"{m['aip']} m at surveyed points, {m['map']} m tagged in OSM, {m['est']} m on the OSM outline alone"
            assert want in s["topics"]["boundary"][1], f"{icao}: its sheet should say {want}"


if __name__ == "__main__":
    for name, fn in list(globals().items()):
        if name.startswith("test_"):
            fn()
            print("ok", name)
