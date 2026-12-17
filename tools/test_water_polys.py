"""Self-check: OSM water areas keep their islands (tools/water_polys.py), from the extract (04) to the masks (11, 20).

Kochi's backwater is mapped as large natural=water multipolygons whose inner rings are the islands (Willingdon Island,
Vypin, Bolgatty). 04_osm_extract.py kept only the outer rings, so 11_landclass.py painted the islands as water and
3,673 OSM buildings stood on the water surface. No data/ files needed.
Run: tools/.venv/bin/python tools/test_water_polys.py
"""
import json
import sys
import tempfile
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

HERE = Path(__file__).parent
sys.path.insert(0, str(HERE))
import water_polys as WP  # noqa: E402

LAKE = [(0.0, 0.0), (100.0, 0.0), (100.0, 100.0), (0.0, 100.0), (0.0, 0.0)]
ISLAND = [(30.0, 30.0), (70.0, 30.0), (70.0, 70.0), (30.0, 70.0), (30.0, 30.0)]
POND = [(45.0, 45.0), (55.0, 45.0), (55.0, 55.0), (45.0, 55.0), (45.0, 45.0)]  # a pond on the island


class _Area:
    """Stands in for an osmium area: one outer ring with one inner ring."""
    def __init__(self, outer, inners):
        self._o, self._i = outer, inners

    def outer_rings(self):
        return [self._o]

    def inner_rings(self, ring):
        return self._i if ring is self._o else []


def _mask(polys):
    img = Image.new("L", (100, 100), 0)
    WP.draw(ImageDraw.Draw(img), polys, lambda pts: [(x, y) for x, y in pts], fill=2)
    return np.asarray(img)


def test_extract_keeps_the_islands():
    recs = WP.from_area(_Area(LAKE, [ISLAND]), lambda ring: list(ring))
    assert len(recs) == 1 and len(recs[0]["i"]) == 1, recs
    assert recs[0]["i"][0][0] == [30.0, 30.0]


def test_the_extract_step_uses_it():
    src = (HERE / "04_osm_extract.py").read_text()
    assert "WP.from_area(" in src


def test_an_island_is_land_and_the_lake_around_it_water():
    m = _mask(WP.normalise([{"o": LAKE, "i": [ISLAND]}]))
    assert m[50, 50] == 0 and m[50, 40] == 0, "the island is drawn as water"
    assert m[10, 10] == 2 and m[50, 90] == 2


def test_a_pond_on_an_island_stays_water_whatever_the_file_order():
    m = _mask(WP.normalise([{"o": POND, "i": []}, {"o": LAKE, "i": [ISLAND]}]))
    assert m[50, 50] == 2 and m[50, 35] == 0 and m[10, 10] == 2


def test_old_water_json_still_loads():
    with tempfile.TemporaryDirectory() as d:
        p = Path(d) / "water.json"
        p.write_text(json.dumps([[list(q) for q in LAKE]]))
        polys = WP.load(p)
        assert len(polys) == 1 and polys[0][1] == []
        assert WP.bbox(polys[0]) == (0.0, 0.0, 100.0, 100.0)
        assert WP.load(Path(d) / "none.json") == []


def test_mask_steps_cut_the_islands_out():
    # 11 (land class) and 20 (roads, rivers) need GDAL / scipy to import: check their source draws through WP
    for name in ("11_landclass.py", "20_roads_rivers.py"):
        src = (HERE / name).read_text()
        assert "WP.load(" in src and "WP.draw(" in src, name
        assert "d.polygon(tp(w)" not in src, name + " still fills the outer rings only"


if __name__ == "__main__":
    for name, fn in sorted(globals().items()):
        if name.startswith("test_"):
            fn()
            print("ok", name)
