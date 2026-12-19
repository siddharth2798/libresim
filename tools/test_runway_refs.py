"""Self-check for tools/09_runways.py on_segment: an OSM runway way's ref names the merged runway it lies along, not
every runway near it (Leh: the 07L/25R strip 90 m beside 07R/25L took 07R/25L too). Run: tools/.venv/bin/python tools/test_runway_refs.py"""
import importlib
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).parent))
rw09 = importlib.import_module("09_runways")


def test_a_way_along_the_runway_names_it():
    p0, p1 = np.array([0.0, 0.0]), np.array([3000.0, 0.0])
    assert rw09.on_segment([(10.0, 5.0), (1500.0, -8.0), (2990.0, 3.0)], p0, p1)


def test_a_parallel_strip_90_m_beside_it_does_not():
    p0, p1 = np.array([0.0, 0.0]), np.array([3000.0, 0.0])
    assert not rw09.on_segment([(200.0, 90.0), (2700.0, 90.0)], p0, p1), "the strip beside is not this runway"


def test_a_way_past_the_runway_end_does_not():
    p0, p1 = np.array([0.0, 0.0]), np.array([1000.0, 0.0])
    assert not rw09.on_segment([(900.0, 0.0), (1600.0, 0.0)], p0, p1)


if __name__ == "__main__":
    n = 0
    for name, fn in sorted(globals().items()):
        if name.startswith("test_") and callable(fn):
            fn()
            n += 1
    print(f"test_runway_refs: {n} tests passed")
