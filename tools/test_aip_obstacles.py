"""Self-check for the AIP obstacles (FINDINGS_visual.md V11): the AD 2.10 extractor (tools/aip_obstacles.py), what the extract
changes in a building tile (tools/building/aip_tops.py), the masts (building/mast_mesh.py) and the red lights
(building/obstacle_lights.py); and the landing T positions of tools/ref/aerodromes_aip.json (V9).
No data/ files needed. Run: python3 tools/test_aip_obstacles.py
"""
import gzip
import importlib
import json
import math
import sys
import tempfile
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).parent))
import aip_obstacles as AO  # noqa: E402
from building import aip_tops as AT  # noqa: E402
from building import classes as bc  # noqa: E402
from building import footprints as bf  # noqa: E402
from building import geom as bg  # noqa: E402
from building import mast_mesh as mm  # noqa: E402
from building import obstacle_lights as OL  # noqa: E402
from building import structure_mesh as sm  # noqa: E402
from building import structure_tags as ST  # noqa: E402
from building import tags as BT  # noqa: E402

REF = Path(__file__).parent / "ref"
GROUND, SIZE = 10.0, 7680.0


def ground(xs, ys):
    return np.full(np.shape(xs), GROUND)


def ob(x, y, top, kind="building", body=None, rod=False, lit=0, marked=False, tol=8.0):
    return AT.Ob(x, y, top, kind, body, rod, lit, marked, tol, "TEST")


def box(x, y, half, bid=1):
    r = np.array([(x - half, y - half), (x + half, y - half), (x + half, y + half), (x - half, y + half)], float)
    return bf.Fp(BT.Bld(id=bid), 0, r, 4.0 * half * half, r.mean(0))


def plan(obs, items=(), clear=None):
    return AT.plan((obs, clear or AT.Clear(Path("/nonexistent"))), list(items), ground, 0.0, 0.0, SIZE)


# --- the extractor

def _tr(typ, pos, top, mark="", rem=""):
    return f"<tr><td>area</td><td>{typ}</td><td>{pos}</td><td>{top}</td><td>{mark}</td><td>{rem}</td></tr>"


def test_extract_rows():
    page = ("<h4>AD 2.10 <</h4><table>"
            + _tr("BUILDING", "190530.0N 0725200.0E", "328 FEET", "LGTD", "Building Top: 90 M, Lightning arrester")
            + _tr("ANTENNA", "190531.0N 0725201.5E", "<del>90 FT</del><ins>200 FT</ins>", "NIL", "Mobile tower")
            + _tr("TREE", "190532.0N 0725202.0E", "60 FT")
            + _tr("NATURAL HIGHPOINT", "190533.0N 0725203.0E", "100 M", "", "Hill")
            + _tr("POLE", "190534.0N 0725204.0E", "50 FT", "MARKED AND LGTD", "Electric pole")
            + "</table><h4>AD 2.11 <</h4>" + _tr("STACK", "190535.0N 0725205.0E", "90 M"))
    a = AO.extract(page)
    assert [r[3] for r in a["rows"]] == ["building", "mast", "pole"], a["rows"]
    assert a["left_out"] == {"trees": 1, "terrain": 1} and a["res_s"] == 0.1
    b, m, p = a["rows"]
    assert abs(b[0] - (19 + 5 / 60 + 30 / 3600)) < 1e-5 and abs(b[1] - (72 + 52 / 60)) < 1e-5
    assert b[2] == 100.0 and b[4] == 90.0 and b[6] == 1, "FEET is read, the roof is below the top, lit"
    assert m[2] == 61.0, "deleted text is not read"
    assert p[6:] == [1, 1]


def test_kinds():
    want = {("BUILDING", "CHIMNEY ON BUILDING"): "building", ("OTHER", "CHIMNEY"): "stack", ("OTHER", "OVERHEAD WATER TANK"): "tank",
            ("TRANSMISSION LINE", ""): "pylon", ("ANTENNA", "MAST"): "mast", ("POLE", "ELECTRIC POLE"): "pole"}
    for (typ, rem), kind in want.items():
        assert AO.kind_of(typ, rem) == (kind, None), (typ, rem, AO.kind_of(typ, rem))
    assert AO.kind_of("OTHER", "VEHICULAR TRAFFIC") == (None, "traffic")


def test_committed_extract():
    d = json.loads((REF / "obstacles_aip.json").read_text())
    aip = json.loads((REF / "aerodromes_aip.json").read_text())
    assert d["cycle"] == aip["cycle"] and set(d["aerodromes"]) <= set(aip["aerodromes"])
    for icao, a in d["aerodromes"].items():
        lat, lon = aip["aerodromes"][icao]["arp"]
        for r in a["rows"]:
            assert len(r) == 8 and r[3] in (*AT.MAX_H, "light") and r[6] in (0, 1, 2), (icao, r)
            assert math.hypot(r[0] - lat, r[1] - lon) < 0.6, (icao, r)
            assert r[4] is None or r[4] < r[2], (icao, r)


# --- what it changes in a tile

def test_published_roofs():
    items = [box(100, 100, 10), box(200, 100, 10, 2), box(300, 100, 10, 3)]
    p = plan([ob(100, 100, 70.0), ob(215, 100, 40.0), ob(215, 101, 30.0)], items)
    apt = bc.CLS["apartment"]
    assert p.apply(0, bc.CLS["house"], 6.0, GROUND) == (bc.CLS["tower"], 60.0), "the roof inside its outline, up"
    assert p.apply(0, apt, 90.0, GROUND)[1] == 60.0, "and down"
    assert p.apply(1, apt, 12.0, GROUND)[1] == 30.0 and p.apply(1, apt, 44.0, GROUND)[1] == 44.0, "a near one is only raised"
    assert p.apply(2, apt, 12.0, GROUND) == (apt, 12.0), "no AIP point: untouched"
    assert p.beats(0, 59.0) and not p.beats(0, 61.0) and not p.beats(1, 0.0), "a tag loses only far below, inside its outline"
    assert not p.blocks


def test_rod_and_body_give_the_roof():
    assert ob(0, 0, 50.0).roof() == 50.0 and ob(0, 0, 50.0, rod=True).roof() == 47.0
    assert ob(0, 0, 50.0, body=41.0, rod=True).roof() == 41.0


def test_missing_buildings():
    p = plan([ob(500, 500, 60.0), ob(503, 500, 40.0), ob(900, 900, 15.0)], [box(100, 100, 10)])
    assert len(p.blocks) == 1, "one block for two roofs of one building, none for one lower than 10 m"
    assert p.apply(1, bc.CLS["apartment"], 9.0, GROUND)[1] == 50.0
    clear = AT.Clear(Path("/nonexistent"))
    clear.seg = np.array([[0.0, 500.0, 1000.0, 500.0, 22.5]])
    assert not plan([ob(500, 540, 60.0)], [], clear).blocks, "never beside a runway"
    assert plan([ob(500, 560, 60.0)], [], clear).blocks


def test_stacks_and_tanks():
    p = plan([ob(500, 500, 90.0, "stack"), ob(1000, 500, 40.0, "tank")])
    osm = [ST.Structure(1, ST.CHIMNEY, math.nan, math.nan, 520.0, 500.0)]
    out = AT.structures(p, osm, ground)
    assert len(out) == 2 and abs(out[0].height - 80.3) < 1e-6, "OSM's chimney takes the height, it is not doubled"
    assert out[1].kind == ST.WATER
    tagged = [ST.Structure(1, ST.CHIMNEY, 55.0, math.nan, 520.0, 500.0)]
    assert AT.structures(p, tagged, ground)[0].height == 55.0, "an OSM height stays"


def test_thin_ones():
    roof = [(box(100, 100, 10).ring, GROUND, 40.0)]
    p = plan([ob(100, 100, 46.0, rod=True, body=40.0), ob(400, 400, 60.0, "mast", lit=1), ob(700, 700, 50.0, "pylon"),
              ob(900, 700, 50.0, "pylon"), ob(1200, 100, 45.0, "pole"), ob(1300, 100, 14.0, "mast")])
    out = {(t.x, t.y): t for t in AT.thin(p, roof, ground)}
    assert (out[100, 100].z0, out[100, 100].z1, out[100, 100].kind) == (40.0, 46.0, "mast"), "a rod stands on its roof"
    assert out[400, 400].banded and out[400, 400].z1 == 60.0
    assert abs(math.sin(out[700, 700].azimuth)) < 1e-6, "a pylon faces along its line"
    assert (1200, 100) not in out and (1300, 100) not in out, "a 35 m pole and a 4 m mast are height-model differences"


def test_mast_meshes():
    for kind, h in (("mast", 12.0), ("mast", 240.0), ("pylon", 45.0), ("pole", 9.0)):
        acc = bg.Acc()
        vols = mm.build(acc, mm.Thin(kind, 50.0, 60.0, GROUND, GROUND + h, kind == "mast"), 0.0, 0.0)
        pos, ix = np.asarray(acc.pos, float), np.asarray(acc.idx).reshape(-1, 3)
        assert len(ix) and ix.max() < len(pos) and all(v[2] == sm.BAND_STRUCT for v in acc.c1), kind
        a, b, c = pos[ix[:, 0]], pos[ix[:, 1]], pos[ix[:, 2]]
        assert (np.linalg.norm(np.cross(b - a, c - a), axis=1) > 1e-7).all(), f"{kind}: degenerate triangle"
        up = [i for i in range(3) if abs(pos[:, i].max() - (GROUND + h)) < 0.5]
        assert up, f"{kind}: the mesh reaches the published top"
        assert len(vols) == 1 and vols[0][1:] == (GROUND, GROUND + h)
    assert mm.bands(100.0) == 7 and mm.bands(300.0) % 2 == 1 and 300.0 / mm.bands(300.0) <= 30.0


# --- the lights

def test_lights():
    low, = OL.lights_of(ob(0, 0, 40.0), GROUND, [38.0])
    assert low[2] == 40.3 and low[3] == 0, "under 45 m: one steady low-intensity light at the top"
    top, *mid = OL.lights_of(ob(0, 0, 130.0, "mast"), GROUND, [130.0])
    assert top[3] == 1 and len(mid) == 4 and all(r[3] == 0 for r in mid), "120 m mast: flashing top, two levels of two"
    levels = sorted({r[2] for r in mid} | {GROUND, 130.0})
    assert max(b - a for a, b in zip(levels, levels[1:])) <= 52.0
    assert OL.lights_of(ob(0, 0, 60.0), GROUND, [30.0])[0][2] == 34.3, "not in the air above a lower drawn roof"
    assert OL.lights_of(ob(0, 0, 60.0, "light"), GROUND, [])[0][2] == 20.3
    assert len(OL.merged([[0, 0, 50, 1], [4, 0, 40, 0], [30, 0, 40, 0]])) == 2


def test_col_round_trip_and_file():
    vols = [(box(100, 100, 10).ring, GROUND, 40.0)]

    class Flat:
        def at(self, x, y):
            return ground(x, y)

    with tempfile.TemporaryDirectory() as tmp:
        d = Path(tmp)
        (d / "0_0.col").write_bytes(gzip.compress(OL.pack_col(vols)))
        back = OL.read_col(d / "0_0.col")
        assert np.allclose(back[0][0], vols[0][0]) and back[0][1:] == (10.0, 40.0) and OL.read_col(d / "9_9.col") == []
        old = AT.load
        AT.load = lambda ref: [ob(100, 100, 41.0, lit=1), ob(100, 105, 41.0)]
        try:
            OL.write(d / "ref", d, lambda tx, ty: Flat(), SIZE, d / "o.json")
        finally:
            AT.load = old
        assert json.loads((d / "o.json").read_text()) == {"TEST": [[100, 100, 41.3, 0]]}, "only what the AIP says is lit"


# --- landing T (V9)

def test_landing_t_sites():
    rw = importlib.import_module("09_runways")
    aip = json.loads((REF / "aerodromes_aip.json").read_text())["aerodromes"]
    fwd = lambda lon, lat: (lon * 1000.0, lat * 1000.0)
    n = 0
    for icao, a in aip.items():
        ldi = a["lights"].get("ldi")
        if not ldi:
            continue
        n += 1
        assert sum(k in ldi for k in ("thr", "arp_m", "at")) == 1, f"{icao}: one way to place the landing T"
        assert "est" not in ldi or "at" in ldi, icao
        if "at" in ldi:
            assert math.hypot(ldi["at"][0] - a["arp"][0], ldi["at"][1] - a["arp"][1]) < 0.02, f"{icao}: on the aerodrome"
            out = rw.aerodrome_facts(icao, a["lights"], a, [], fwd)["ldi"]
            assert abs(out["y"] - ldi["at"][0] * 1000.0) < 0.1 and out.get("est") == ldi.get("est"), icao
    assert n == 13
    assert "est" not in aip["VOML"]["lights"]["ldi"], "VOML's position is published (AD 2.10)"
    assert aip["VILH"]["lights"]["ldi"]["lit"], "VILH: lighted since AMDT 06-2026"


def main():
    tests = [(n, f) for n, f in globals().items() if n.startswith("test_") and callable(f)]
    for name, fn in tests:
        fn()
        print("ok", name)
    print(f"all {len(tests)} passed")


if __name__ == "__main__":
    main()
