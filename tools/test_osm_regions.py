"""Self-check for tools/osm_regions.py: reading several OSM extracts that overlap. Writes its own small ones; no data/ files.
Run: tools/.venv/bin/python tools/test_osm_regions.py"""
import sys
import tempfile
from pathlib import Path
from unittest import mock

import osmium

sys.path.insert(0, str(Path(__file__).parent))
import osm_regions as R  # noqa: E402

NODES = {1: (75.0, 20.0), 2: (76.9, 26.0), 3: (77.0, 28.5), 4: (77.5, 26.0)}  # 2 lies in both files, far north of 18.6


def extract(path, box, ids):
    h = osmium.io.Header()
    if box:
        h.add_box(osmium.osm.Box(*box))
    w = osmium.SimpleWriter(str(path), header=h)
    for i in ids:
        w.add_node(osmium.osm.mutable.Node(id=i, location=NODES[i], tags={"man_made": "tower"}))
    w.close()


def with_files(f):
    with tempfile.TemporaryDirectory() as d:
        west, north = Path(d) / "west.osm.pbf", Path(d) / "north.osm.pbf"
        extract(west, (67.0, 14.0, 77.0, 26.5), (1, 2))
        extract(north, (76.0, 25.8, 80.0, 33.0), (2, 3, 4))
        with mock.patch.object(R, "PBFS", [west, north]), mock.patch.object(R, "REGION_PBFS", []), mock.patch.object(R, "_BOXES", {}):
            f(west, north)


def test_an_object_in_two_extracts_comes_once_at_any_latitude():
    """Until 2026-12-26 doubles were dropped south of 18.6 N only: a third extract would have built Rajasthan's border twice."""
    def check(*_):
        got = [o.id for o in R.iter_osm(lambda p: osmium.FileProcessor(str(p)), R.first_location)]
        assert got == [1, 2, 3, 4], got
    with_files(check)


def test_an_airport_is_read_from_every_extract_that_reaches_it():
    def check(west, north):
        assert R.extracts_at([(75.0, 20.0)]) == [west]
        assert R.extracts_at([(77.1, 28.5)]) == [north]  # the third file was never read for terminals
        assert R.extracts_at([(76.5, 26.0)]) == [west, north]
    with_files(check)


def test_a_file_without_bounds_covers_the_region_it_was_fetched_for():
    leh = next(r for r in R.c.REGISTRY.regions if r.id == "leh")
    with tempfile.TemporaryDirectory() as d:
        f = Path(d) / leh.osm
        f.parent.mkdir()
        extract(f, None, (1,))
        with mock.patch.object(R.c, "RAW", Path(d)), mock.patch.object(R, "_BOXES", {}):
            b = R.extract_box(f)
    assert R.in_box(b, 77.55, 34.13) and not R.in_box(b, 72.87, 19.09), b


if __name__ == "__main__":
    for k, f in list(globals().items()):
        if k.startswith("test_"):
            f()
            print("ok", k)
