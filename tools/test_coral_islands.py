"""Coral islands (tools/coral_islands.py), the jetties and the surveyed trees of Agatti.
No data/ files needed. Run: tools/.venv/bin/python tools/test_coral_islands.py"""
import json
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
import airport_trees as AT  # noqa: E402
import common as c  # noqa: E402
import coral_islands as CI  # noqa: E402
from building import landmarks as BL  # noqa: E402

AGATTI, KOCHI, MANGALURU, MUMBAI = (72.18, 10.85), (76.39, 10.15), (74.89, 12.96), (72.87, 19.09)


def test_only_lakshadweep_is_a_coral_island():
    fwd = c.transformer()
    assert CI.at(*fwd(*AGATTI)[:2])["name"] == "Lakshadweep"
    for place in (KOCHI, MANGALURU, MUMBAI):
        assert CI.at(*fwd(*place)[:2]) is None, place


def test_the_islands_thresholds_see_palms_the_mainland_ones_miss():
    """A palm canopy over a lagoon island is bluer and paler; sand and sea still carry no trees."""
    import importlib
    lc = importlib.import_module("11_landclass")
    isle = CI.load()[0]
    palm, sand = np.array([[[0.27, 0.36, 0.29]]]), np.array([[[0.62, 0.60, 0.52]]])
    assert lc.density(palm)[0, 0] < 0.3 < 0.8 < CI.density(palm, isle)[0, 0]
    assert CI.density(sand, isle)[0, 0] == 0.0


def test_fill_puts_land_in_the_sea_and_keeps_the_rest():
    isle = CI.load()[0]
    lc = np.array([[255, 200, 20, 0, 200]], np.uint8)
    codes = np.array([[8, 8, 8, 0, 5]], np.uint8)
    assert CI.fill(codes, lc, isle).tolist() == [[8, 1, 3, 6, 5]]
    empty = np.zeros((1, 5), np.uint8)  # a far level's empty mask says nothing about land
    assert CI.fill(codes, empty, isle).tolist() == codes.tolist()


def test_surveyed_trees_are_the_published_ones():
    d = json.loads(AT.OUT.read_text())
    assert sorted(d["airports"]) == sorted(AT.AIRPORTS)
    a = d["airports"]["VOAT"]
    assert a["strip"] == [35.0, 150.0]  # AD 2.12: 1504 x 70 m round a 1204 m runway
    tops = [t[2] for t in a["trees"]]
    assert len(tops) == 27 and min(tops) == 5.5 and max(tops) == 25.6


def test_agatti_has_its_jetties():
    marks = [m for m in BL.load() if any(f["kind"] == "jetty" for f in m.features)]
    assert len(marks) == 6
    for m in marks:
        assert 1.5 <= m.height <= 4.0 and m.ring is not None, m.name
        assert CI.at(m.x, m.y) is not None, m.name


if __name__ == "__main__":
    tests = [(k, v) for k, v in list(globals().items()) if k.startswith("test_")]
    for name, fn in tests:
        fn()
        print("ok", name)
    print(f"all {len(tests)} passed")
