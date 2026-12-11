"""Self-check: every script that reads data/processed/osm/buildings/<tx>_<ty>.bin goes through
building_tags.read_tile, so it reads BFP2 (what 04_osm_extract.py writes now) as well as the old layout.
Step 11 (land class) crashed with "buffer is smaller than requested size" on BFP2 files, and 17 (apron
flattening) and airport/jetway_footprints.py had the same old-layout reader. No data/ files needed.
Run: tools/.venv/bin/python tools/test_footprint_readers.py
"""
import struct
import sys
import tempfile
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).parent))
import apron_flatten as af  # noqa: E402
from building import tags as BT  # noqa: E402
import common as c  # noqa: E402
from airport import jetway_footprints as jf  # noqa: E402

SQ = np.array([[10.0, 10.0], [40.0, 10.0], [40.0, 40.0], [10.0, 40.0]])  # 900 m2


def _bfp2():
    house = BT.from_tags(11, {"building": "yes", "height": "12"}, [(SQ, [])])
    part = BT.from_tags(12, {"building:part": "yes", "min_height": "6"}, [(SQ, [])], part=True)
    return BT.MAGIC + BT.pack(house) + BT.pack(part)


def _old():
    return struct.pack("<Hf", 4, 9.0) + SQ.astype("<f4").tobytes()


def _put(root, data):
    d = Path(root) / "osm" / "buildings"
    d.mkdir(parents=True)
    (d / "0_0.bin").write_bytes(data)
    return d


def test_apron_reader_reads_bfp2_and_the_old_layout():
    keep = c.OUT
    for data in (_bfp2(), _old()):
        with tempfile.TemporaryDirectory() as root:
            _put(root, data)
            c.OUT = Path(root)
            try:
                out = af.read_buildings((0.0, 0.0), (100.0, 100.0))
            finally:
                c.OUT = keep
        assert len(out) == 1, len(out)  # the building:part inside the outline is not counted twice
        assert abs(out[0][0] - 900.0) < 1e-6


def test_jetway_reader_reads_bfp2_and_the_old_layout():
    keep = jf.SRC
    for data in (_bfp2(), _old()):
        jf._tiles.clear()
        with tempfile.TemporaryDirectory() as root:
            jf.SRC = _put(root, data)
            try:
                rings = jf._tile(0, 0)
            finally:
                jf.SRC = keep
                jf._tiles.clear()
        assert len(rings) == 1 and len(rings[0]) == 4, rings
        assert rings[0][0] == (10.0, 10.0)


def test_landclass_step_uses_the_shared_reader():
    # 11_landclass.py needs GDAL to import, so check its source: no private old-layout parsing left
    src = (Path(__file__).parent / "11_landclass.py").read_text()
    assert "BT.read_tile(" in src and "int.from_bytes(raw[i:i + 2]" not in src


if __name__ == "__main__":
    for name, fn in sorted(globals().items()):
        if name.startswith("test_"):
            fn()
            print("ok", name)
