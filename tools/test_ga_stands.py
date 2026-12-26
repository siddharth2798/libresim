"""Generated tie-downs (13_airport_ops.synth_ga_stands): python3 tools/test_ga_stands.py. No data/ files."""
import importlib
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
from shapely.geometry import Polygon  # noqa: E402

from airport import stand_remote as SR  # noqa: E402

ops = importlib.import_module("13_airport_ops")


def stands(apron, taxiway, runway_y=0.0):
    """Tie-downs on one apron (corners), with a runway along y = runway_y and one taxiway (two points)."""
    nodes = {"a": [-500.0, runway_y], "b": [500.0, runway_y], "c": taxiway[0], "d": taxiway[1]}
    taxi = {"nodes": nodes, "edges": [["a", "b", 0, "", "runway"], ["c", "d", 0, "", "taxiway"]]}
    out = {"VAAA": {"stands": [], "taxi": taxi}}
    site = SR.Site(taxi, [Polygon(apron)], None)
    ops.synth_ga_stands(out, {"VAAA": site}, [{"pts": [list(p) for p in apron]}], lambda x, y: "VAAA", {})
    return [(s["x"], s["y"]) for s in out["VAAA"]["stands"]]


def box(x0, y0, x1, y1):
    return [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]


def test_a_large_apron_keeps_the_18_m_grid():
    got = stands(box(0, 100, 150, 200), [[-20.0, 0.0], [-20.0, 150.0]])
    assert len(got) > 20 and all((x - 12) % 18 == 0 and (y - 112) % 18 == 0 for x, y in got)


def test_a_small_apron_beside_the_runway_gets_some():
    """Agatti: the whole apron is within 80 m of the runway; it had no stand at all."""
    got = stands(box(0, 20, 160, 78), [[80.0, 0.0], [80.0, 40.0]])
    assert got, "no tie-down"
    assert all(y >= SR.GA_RUNWAY_CLEAR_M for _, y in got)
    assert all(math.dist(p, q) >= 18 for i, p in enumerate(got) for q in got[:i])
    assert all(math.hypot(x - 80, max(y - 40, 0)) >= SR.GA_TAXI_CLEAR_M for x, y in got)


def test_nothing_beyond_the_runway_end():
    """A turning pad mapped as an apron, 50 to 120 m past the runway's end at x = 500 (Agatti)."""
    assert stands(box(550, -40, 620, 40), [[0.0, 200.0], [0.0, 260.0]]) == []


def test_no_room_stays_empty():
    assert stands(box(0, 10, 160, 50), [[80.0, 0.0], [80.0, 40.0]]) == []


if __name__ == "__main__":
    tests = [f for n, f in sorted(globals().items()) if n.startswith("test_")]
    for f in tests:
        f()
    print(f"test_ga_stands: {len(tests)} tests passed")
