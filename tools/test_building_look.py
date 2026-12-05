"""Self-check for the neighbourhood look (docs/BUILDINGS-PLAN.md B4): class and look region in the BLD4 wall-height
field, the religion of a place of worship in its pid, a tagged roof:colour as roof type 3, the look regions by tile,
the roof colour sampled over the footprint, and the twins with the shader include and the game.
No data/ files needed. Run: python3 tools/test_building_look.py
"""
import math
import re
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).parent))
import building_class as bc  # noqa: E402
import building_context as bx  # noqa: E402
import building_geom as bg  # noqa: E402
import building_tags as BT  # noqa: E402
import common as c  # noqa: E402

ROOT = Path(__file__).parent.parent
SQ = np.array([[0, 0], [20, 0], [20, 15], [0, 15]], float)


def rnd(k):
    return (math.sin(k * 37.719) * 43758.5453) % 1.0


def build(look, roof_rgb=None, roof=None, h=12.0):
    acc = bg.Acc()
    bg.add_building(acc, SQ, 0.0, 0.0, 5.0, h, (90, 80, 70), 21, rnd, roof, 300.0, None, look, roof_rgb=roof_rgb)
    return acc


def test_look_bits():
    look = bc.CLS["worship"] | (2 << 4)
    acc = build(look)
    raw = {c1[0] | c1[1] << 8 for c1 in acc.c1}
    assert all(r & 63 == look for r in raw)  # class and region on every vertex
    assert all(abs((r & ~63) * 0.01 + 0.32 - (12.0 + bg.PARAPET_H)) <= 0.33 for r in raw)  # height within 32 cm


def test_tagged_roof_colour():
    tagged = build(bc.CLS["apartment"], roof_rgb=(200, 30, 40))
    assert {s & 3 for *_, s in tagged.c0} == {bg.ROOF_TAGGED}
    assert {tuple(v[:3]) for v in tagged.c0} == {(200, 30, 40)}
    plain = build(bc.CLS["apartment"])
    assert {s & 3 for *_, s in plain.c0} == {0}


def test_look_region():
    assert bc.look_region(True, -800000.0) == 0  # the grid is always the city look
    assert bc.look_region(False, 0.0) == 1 and bc.look_region(False, bc.KERALA_NORTH_Y + 1.0) == 1
    assert bc.look_region(False, bc.KERALA_NORTH_Y - 1.0) == 2
    lat = 18.75 + bc.KERALA_NORTH_Y / 110574.0
    assert 12.6 < lat < 12.9  # Kerala's northern tip


def test_worship_pid():
    for rel in range(len(BT.RELIGIONS)):
        for pid in (0, 5, 63):
            p = bc.worship_pid(rel, pid)
            assert 0 <= p < 64 and p >> 3 == rel


def test_roof_sample_varies():
    n = 100
    img = np.zeros((n + 1, n + 1, 3), np.uint8)
    img[:, : n // 2] = (200, 0, 0)  # west half red, east half blue
    img[:, n // 2:] = (0, 0, 200)
    res, mid = c.TILE_SIZE / n, c.TILE_SIZE / 2
    d = 3.0 * res  # a footprint straddling the colour edge, 6 pixels wide
    ring = np.array([[mid - d, mid], [mid + d, mid], [mid + d, mid + d], [mid - d, mid + d]], float)
    rgb = bx.roof_sample(img, res, 0.0, 0.0, ring, mid + 0.3 * res, mid + d / 2)
    assert 0 < rgb[0] < 200 and 0 < rgb[2] < 200, rgb  # a blend, not one pixel


def test_twins():
    inc = (ROOT / "game/world/building_palette.gdshaderinc").read_text()
    for name in ("unclassified", "house", "informal", "industrial", "warehouse", "worship", "farm", "shed"):
        m = re.search(rf"const float CLS_{name.upper()} = (\d+)\.0;", inc)
        assert m and int(m.group(1)) == bc.CLS[name], name
    assert f"REGION_KONKAN = {bc.LOOK_REGIONS.index('konkan')}.0" in inc
    assert f"REGION_KERALA = {bc.LOOK_REGIONS.index('kerala')}.0" in inc
    gd = (ROOT / "game/world/buildings.gd").read_text()
    assert 'const LOOK_REGIONS := ["city", "konkan", "kerala"]' in gd and bc.LOOK_REGIONS == ["city", "konkan", "kerala"]
    assert BT.RELIGIONS[2:6] == ["hindu", "muslim", "christian", "sikh"]  # worship_palette's codes


if __name__ == "__main__":
    for k, fn in list(globals().items()):
        if k.startswith("test_") and callable(fn):
            fn()
            print("ok", k)
