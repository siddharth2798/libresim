"""The origin of a terminal model (16_terminal_models.py). Plain asserts. Run: tools/.venv/bin/python tools/test_terminal_origin.py"""
import importlib

import numpy as np

m = importlib.import_module("16_terminal_models")


def t(area, *centroid):
    return {"area_m2": area, "centroid": list(centroid)}


def test_small_terminals_have_an_origin():
    """Mysuru, Kalaburagi and HAL Bengaluru have none over 5,000 m2: the origin was not a number and the step stopped."""
    assert np.allclose(m.origin([t(4882.0, 10.0, 20.0)]), [10.0, 20.0])
    assert np.allclose(m.origin([t(1000.0, 0.0, 0.0), t(3000.0, 10.0, 20.0)]), [5.0, 10.0])


def test_large_terminals_decide_where_there_are_some():
    assert np.allclose(m.origin([t(6424.0, 100.0, 0.0), t(1104.0, 0.0, 0.0)]), [100.0, 0.0])


if __name__ == "__main__":
    n = 0
    for name, fn in sorted(globals().items()):
        if name.startswith("test_") and callable(fn):
            fn()
            n += 1
    print(f"test_terminal_origin: {n} tests passed")
