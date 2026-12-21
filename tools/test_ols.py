"""Self-check for building/ols.py: the approach and transitional surfaces that cap generated (class-rule) building
heights near runways (FINDINGS_visual.md V10). Plain asserts, no data/ files.
Run: tools/.venv/bin/python tools/test_ols.py"""
import json
import sys
import tempfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
from building import ols  # noqa: E402


def runways(length=3000.0, thr0=0.0, h=10.0, airport="VXXX"):
    """One east-west runway from x = 0 to x = length at height h, landing threshold of the west end thr0 m in."""
    rec = {"airport": airport, "width": 45.0, "length": length, "ends": [
        {"ident": "09", "x": 0.0, "y": 0.0, "h": h, "thr": thr0}, {"ident": "27", "x": length, "y": 0.0, "h": h}]}
    with tempfile.TemporaryDirectory() as d:
        p = Path(d) / "runways.json"
        p.write_text(json.dumps({"runways": [rec], "taxiways": []}))
        return ols.load(p)


def close(a, b, tol=0.05):
    return a is not None and abs(a - b) < tol


def test_transitional_beside_the_strip():
    rw = runways()[0]
    assert ols.limit(rw, 1500.0, 100.0) is None, "inside the strip: the strip rules, not a surface"
    assert close(ols.limit(rw, 1500.0, 210.0), 10.0 + 70.0 / 7.0), ols.limit(rw, 1500.0, 210.0)
    assert ols.limit(rw, 1500.0, 140.0 + 7.0 * 46.0) is None, "above the inner horizontal (45 m): no transitional"


def test_approach_from_the_landing_threshold():
    rw = runways(thr0=400.0)[0]
    # 1000 m out from the displaced threshold (x = 400): 940 m into the 2 % surface
    assert close(ols.limit(rw, -600.0, 0.0), 10.0 + 940.0 * 0.02), ols.limit(rw, -600.0, 0.0)
    # second section: 3000 m at 2 % then 2.5 %
    assert close(ols.limit(rw, 400.0 - 4060.0, 0.0), 10.0 + 60.0 + 1000.0 * 0.025), ols.limit(rw, -3660.0, 0.0)
    # beside the approach surface 1000 m out (half-width 140 + 0.15 * 940 = 281 m): its transitional side
    assert close(ols.limit(rw, -600.0, 321.0), 10.0 + 18.8 + 40.0 / 7.0), ols.limit(rw, -600.0, 321.0)


def test_cap_only_lowers_generated_heights_that_pierce():
    assert ols.cap(40.0, 10.0, 60.0) == 40.0, "52 m with its roof under a 60 m surface: unchanged"
    assert ols.cap(60.0, 10.0, 40.0) == 28.0, ols.cap(60.0, 10.0, 40.0)  # 40 - 10 - 2 m roof allowance
    assert ols.cap(30.0, 38.0, 40.0) == 3.0, "on ground at the surface: one storey stays"
    assert ols.cap(30.0, 10.0, None) == 30.0


def test_strips_and_short_runways():
    assert ols.load(Path("/nonexistent/runways.json")) == []
    assert runways(airport="IN-0001") == [], "unlicensed strips (IN-xxxx) have no surfaces here"
    short = runways(length=900.0)[0]
    assert close(ols.limit(short, 450.0, 60.0), 10.0 + 20.0 * 0.2), ols.limit(short, 450.0, 60.0)
    near = ols.tile_runways(runways(), 2000.0, 1000.0, 1000.0)
    far = ols.tile_runways(runways(), 40000.0, 40000.0, 1000.0)
    assert len(near) == 1 and far == [], (near, far)


if __name__ == "__main__":
    for name, fn in list(globals().items()):
        if name.startswith("test_"):
            fn()
            print("ok", name)
