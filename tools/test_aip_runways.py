"""Self-check for the eAIP runway facts (tools/ref/aerodromes_aip.json) in tools/09_runways.py (thresholds, runway
extremities, declared distances, unpublished runways, a short OSM way moved out) and tools/14_ils.py (the ILS at the
landing threshold, real antennas). Plain asserts. Run: tools/.venv/bin/python tools/test_aip_runways.py
No data/ files and no GDAL: a flat fake projection (1 deg = 100 km) stands in for the world one."""
import importlib
import json
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).parent))
rw09 = importlib.import_module("09_runways")
ils14 = importlib.import_module("14_ils")
ap05 = importlib.import_module("05_airports_navaids")

DEG = 100000.0


def fwd(lon, lat):
    return lon * DEG, lat * DEG


def pt(x, y=0.0):
    """[lat, lon] of world metres (x, y) under fwd."""
    return [y / DEG, x / DEG]


def aip_rw(a, b, thr_a, thr_b, end_a, end_b, **kw):
    """An east-west AIP runway: ident a lands eastward over thr_a (m east of x = 0), b westward over thr_b; END_a and
    END_b where each direction's runway ends. kw: per-ident extra keys, e.g. a={"tora": ...}."""
    ends = {a: {"thr": pt(thr_a), "end": pt(end_a) if end_a is not None else None},
            b: {"thr": pt(thr_b), "end": pt(end_b) if end_b is not None else None}}
    for k, v in kw.items():
        ends[k].update(v)
    return {"ends": ends}


P0, P1 = np.array([0.0, 0.0]), np.array([3470.0, 0.0])


def test_displaced_threshold_and_starter_extension():
    # VABB 09/27 seen from the east: 27 starts at the paved end, lands 483 m in; 09 ends 260 m before it
    r = aip_rw("27", "09", 483.0, 3308.0, 3448.0, 260.0, **{"27": {"tora": 3448.0, "lda": 2965.0},
                                                          "09": {"tora": 3188.0, "lda": 3048.0}})
    names = rw09.aip_match(P0, P1, r, fwd)
    assert names == {0: "27", 1: "09"}, names
    e27 = rw09.aip_end(P0, P1, 0, r, names, fwd)
    e09 = rw09.aip_end(P0, P1, 1, r, names, fwd)
    assert abs(e27["thr"] - 483.0) < 0.5 and "rex" not in e27, e27  # runway from the paved end: displaced threshold
    assert abs(e09["thr"] - 162.0) < 0.5 and abs(e09["rex"] - 22.0) < 0.5, e09  # 22 m of pavement past END 27
    assert e27["lda"] == 2965.0 and e27["tora"] == 3448.0


def test_stopways_are_not_runway():
    # VAPO: the runway proper starts 165 m in at both ends, the pavement before it is a stopway
    p1 = np.array([2870.0, 0.0])
    r = aip_rw("10", "28", 165.0, 2705.0, 2705.0, 165.0, **{"10": {"tora": 2540.0, "lda": 2540.0, "stopway": 267.0},
                                                          "28": {"tora": 2540.0, "lda": 2540.0, "stopway": 250.0}})
    names = rw09.aip_match(P0, p1, r, fwd)
    for i in (0, 1):
        e = rw09.aip_end(P0, p1, i, r, names, fwd)
        assert abs(e["thr"] - 165.0) < 0.5 and abs(e["rex"] - 165.0) < 0.5, e
    assert rw09.aip_extend(P0, p1, r, names, fwd)[0][0] == 0.0, "a stopway alone does not move the paved end"


def test_one_way_runway():
    # VILH: 07 lands only, 25 departs only from the pre-threshold area (TORA 3170 including it); no END coordinates
    p1 = np.array([3172.0, 0.0])
    r = aip_rw("07", "25", 1.0, 2772.0, None, None,
               **{"07": {"tora": None, "lda": 2774.0, "takeoff": False, "lights": {"papi": "right", "edge_m": 2134}},
                  "25": {"tora": 2774.0, "lda": None, "tora_alt": 3170.0, "landing": False}})
    names = rw09.aip_match(P0, p1, r, fwd)
    e07, e25 = (rw09.aip_end(P0, p1, i, r, names, fwd) for i in (0, 1))
    assert e07.get("takeoff") is False and "landing" not in e07 and "thr" not in e07, e07
    assert e07["lights"]["edge_m"] == 2134
    assert e25.get("landing") is False and abs(e25["thr"] - 400.0) < 0.5 and "rex" not in e25, e25


def test_a_parallel_strip_is_not_the_published_runway():
    r = aip_rw("07", "25", 1.0, 2772.0, 3172.0, 0.0)
    off = np.array([0.0, 95.0])
    assert rw09.aip_match(P0 + off, P1 + off, r, fwd) is None
    assert rw09.aip_match(P0, P1, r, fwd) is not None


def test_a_short_osm_way_is_moved_out_to_the_published_end():
    # VOGO: the OSM way stops 201 m short of END 26 (west), whose stopway adds 110 m
    p1 = np.array([3347.0, 0.0])
    r = aip_rw("08", "26", -50.0, 3226.0, 3226.0, -201.0, **{"26": {"stopway": 110.0}, "08": {"stopway": 90.0}})
    names = rw09.aip_match(P0, p1, r, fwd)
    q0, q1 = rw09.aip_extend(P0, p1, r, names, fwd)
    assert abs(q0[0] + 311.0) < 0.5 and q1[0] == 3347.0, (q0, q1)


def ils_runway(thr=0.0, landing=True):
    end = {"ident": "27", "x": 3000.0, "y": 0.0, "h": 20.0}
    if thr:
        end["thr"] = thr
    if not landing:
        end["landing"] = False
    return {"airport": "VABB", "width": 45.0, "length": 3000.0, "surface": "asphalt",
            "ends": [{"ident": "09", "x": 0.0, "y": 0.0, "h": 10.0}, end]}


def test_ils_at_the_displaced_threshold():
    s = ils14.record(ils_runway(483.0), 1, "ISCZ", 110.3, 3.0, False)
    assert abs(s["threshold"]["x"] - 2517.0) < 0.5, s["threshold"]
    assert abs(s["gs"]["x"] - (2517.0 - 300.0)) < 0.5, s["gs"]  # 300 m past the real threshold, not the paved end
    assert 10.0 < s["threshold"]["h"] < 20.0  # on the runway profile


def test_real_antennas_are_used():
    real = {"course_ok": True, "gp": {"lon": 2180.0 / DEG, "lat": -124.0 / DEG}, "loc": {"lon": -250.0 / DEG, "lat": 21.0 / DEG}}
    s = ils14.record(ils_runway(483.0), 1, "ISCZ", 110.3, 3.0, False, real=real, fwd=fwd)
    assert abs(s["gs"]["x"] - 2180.0) < 0.5 and abs(s["gs"]["y"] + 124.0) < 0.5, s["gs"]  # left of the runway, as AD 2.19
    assert abs(s["loc"]["x"] + 250.0) < 0.5 and abs(s["loc"]["y"]) < 0.5, s["loc"]  # on the extended centreline


def test_no_ils_on_an_end_closed_to_landing():
    out, _ = ils14.build([ils_runway(400.0, landing=False)], {"VOSH": (0.0, 0.0)}, {}, {}, set(), fwd)
    assert [s["runway"] for s in out] == ["09"], [s["runway"] for s in out]


def test_an_earth_strip_beside_a_runway_is_not_paved():
    """Jakkur: OSM's unnamed 671 m "ground" strip came out as a second asphalt runway."""
    way = lambda ref, surface, x, n: {"ref": ref, "surface": surface, "pts": [[x, 0.0], [x + n, 0.0]]}
    paved, strip = way("08/26", "asphalt", 0.0, 593.0), way("", "ground", 400.0, 671.0)
    assert rw09.without_earth_strips([paved, strip]) == [paved]
    far, named = way("", "ground", 90000.0, 700.0), way("05/23", "ground", 400.0, 700.0)
    assert rw09.without_earth_strips([paved, far, named]) == [paved, far, named]  # a field's only strip, a published one


def test_a_runway_known_from_another_official_paper():
    """Jakkur has no AIP page: it came out 45 m wide (the default) with no displaced threshold; AAIB says 20 m and 242 m."""
    ref = json.loads(rw09.AIP_FILE.read_text())
    assert "VOJK" not in ref["aerodromes"] and "http" in ref["other_papers"]["VOJK"]["source"]
    rw, fwd = rw09.published(ref)["VOJK"]["runways"][0], rw09.c.transformer()
    p0, p1 = np.array([455127.2, -624132.4]), np.array([456072.6, -623898.5])  # OSM's pavement, 974 m
    names = rw09.aip_match(p0, p1, rw, fwd)
    assert names == {0: "08", 1: "26"} and rw["width"] == 20.0
    a, b = (rw09.aip_end(p0, p1, i, rw, names, fwd) for i in (0, 1))
    assert abs(a["thr"] - a["rex"] - 242.0) < 1.0 and abs(b["thr"] - b["rex"]) < 1.0, (a, b)
    assert a["lights"]["edge_m"] == 0 and (a["lda"], b["tora"]) == (612.0, 612.0)


def test_a_runway_far_from_every_airport_is_not_theirs():
    """Vijayapura's new runway (not open in 2026) went to Gulbarga Heliport, 122 km away."""
    a = [{"ident": "IN-0191", "x": 366212.0, "y": -154326.0}, {"ident": "IN-0404", "x": 0.0, "y": 0.0}]
    assert rw09.airport_of(a, np.array([256558.0, -206821.0])) is None
    assert rw09.airport_of(a, np.array([16900.0, 0.0]))["ident"] == "IN-0404"


def test_a_space_before_the_decimal_point():
    """VOBG's page writes "125655 . 63N" and "2877 .0FT"; without tidy() it had no runway at all."""
    import aip_aerodromes as aa
    cell = aa.tidy("THR: 125655 . 63N 0773914 . 31E RWY END: 125705.26N 0774103.55E")
    assert aa.coord(cell, "THR:") == [12.9487861, 77.6539750] and aa.coord(cell, "END:") == [12.9514611, 77.6843194]
    assert aa.tidy("THR: 2877 .0FT") == "THR: 2877.0FT" and aa.tidy("a) 90 M. b) 75 M") == "a) 90 M. b) 75 M"


def test_a_second_read_keeps_what_a_person_placed():
    import aip_aerodromes as aa
    ldi = {"lit": True, "at": [1.0, 2.0], "est": "words"}
    old = {"lights": {"beacon": None, "ldi": ldi, "wdi_lit": True}}
    new = aa.keep_placed(old, {"arp": [1, 2], "lights": {"beacon": {"fpm": 24}}})
    assert new["lights"] == {"beacon": {"fpm": 24}, "ldi": ldi, "wdi_lit": True} and new["arp"] == [1, 2]
    read = {"lit": False, "at": [3.0, 4.0]}  # a published position wins
    assert aa.keep_placed(old, {"lights": {"ldi": read}})["lights"]["ldi"] == read
    assert aa.keep_placed(None, {"lights": {}}) == {"lights": {}}


def test_the_committed_aip_extract():
    d = json.loads(rw09.AIP_FILE.read_text())["aerodromes"]
    assert len(d) == 31 and d == ap05.aip_aerodromes()  # 15 read by hand, 16 by aip_aerodromes.py
    assert {k for k, a in d.items() if a.get("auto")} == set(
        "VASU VABV VABO VAAH VAHS VAPR VAKS VAKE VADN VOTV VOAT VOBL VOMY VOHB VOGB VOBG".split())
    assert abs(d["VANM"]["elev_ft"] - 33.0) < 0.1 and abs(d["VILH"]["elev_ft"] - 10839.0) < 0.1  # AD 2.2, not OurAirports
    for icao, a in d.items():
        assert len(a["arp"]) == 2, icao
        for r in a["runways"]:
            assert len(r["ends"]) == 2 and r["width"], icao
            for e in r["ends"].values():
                assert len(e["thr"]) == 2, icao
    assert [len(d["VILH"]["runways"]), d["VAJJ"]["runways"][0]["width"], d["VAJJ"]["runways"][1]["width"]] == [1, 30.0, 20.0]


if __name__ == "__main__":
    n = 0
    for name, fn in sorted(globals().items()):
        if name.startswith("test_") and callable(fn):
            fn()
            n += 1
    print(f"test_aip_runways: {n} tests passed")
