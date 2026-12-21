"""Self-check for airport/windsock_fill.py: an airport whose OSM data maps no windsock gets one beside its longest
runway, on the side away from its taxiways (A14 5.1.1.1; FINDINGS_visual.md V9). Plain asserts, no data/ files.
Run: tools/.venv/bin/python tools/test_windsock_fill.py"""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
from airport import windsock_fill as WF  # noqa: E402


def airport(length=2000.0, taxi_y=-200.0, socks=()):
    """An east-west runway way of `length` m (two OSM nodes) and a parallel taxiway node row at y = taxi_y."""
    nodes = {"r1": [0.0, 0.0], "r2": [length, 0.0], "t1": [100.0, taxi_y], "t2": [1000.0, taxi_y]}
    edges = [["r1", "r2", "09/27", "45", "runway"], ["t1", "t2", "A", "23", "taxiway"]]
    return {"windsocks": list(socks), "taxi": {"nodes": nodes, "edges": edges}}


def test_beside_the_runway_away_from_the_taxiway():
    s = WF.site(airport())
    assert s and abs(s["x"] - 300.0) < 0.5 and abs(s["y"] - 120.0) < 0.5, s  # north: the taxiway is to the south
    s2 = WF.site(airport(taxi_y=200.0))
    assert abs(s2["y"] + 120.0) < 0.5, s2


def test_short_runway_closer_in():
    s = WF.site(airport(length=900.0))
    assert abs(abs(s["y"]) - WF.OFF_SHORT_M) < 0.5 and abs(s["x"] - 225.0) < 0.5, s


def test_only_where_none_is_mapped():
    out = {"A": airport(socks=[{"x": 1.0, "y": 2.0}]), "B": airport(), "C": {"windsocks": [], "taxi": {"nodes": {}, "edges": []}}}
    assert WF.add_missing(out) == ["B"], out
    assert out["A"]["windsocks"] == [{"x": 1.0, "y": 2.0}] and out["B"]["windsocks"][0]["src"] == "fill"
    assert out["C"]["windsocks"] == [], "no runway in the graph: nothing to place it by"


if __name__ == "__main__":
    for name, fn in list(globals().items()):
        if name.startswith("test_"):
            fn()
            print("ok", name)
