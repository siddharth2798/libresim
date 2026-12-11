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
from building import classes as bc  # noqa: E402
from building import context as bx  # noqa: E402
from building import geom as bg  # noqa: E402
from building import tags as BT  # noqa: E402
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
    roof = [v for v in tagged.c0 if v[3] & 3 == bg.ROOF_TAGGED]
    assert roof and {tuple(v[:3]) for v in roof} == {(200, 30, 40)}
    assert {v[3] & 3 for v in tagged.c0} == {0, bg.ROOF_TAGGED}  # the walls (own rings) keep type 0
    plain = build(bc.CLS["apartment"])
    assert {s & 3 for *_, s in plain.c0} == {0}


def test_look_region():
    from building import styles as BS  # B5: the look region is the style card's palette
    kerala_y = (12.79 - 18.75) * BS.M_PER_DEG_LAT  # Kerala's northern tip
    assert BS.style_for("mumbai_pune", -800000.0).palette == 0  # the grid is always the city look
    assert BS.style_for("konkan_kerala", 0.0).palette == 1
    assert BS.style_for("konkan_kerala", kerala_y + 1.0).palette == 1
    assert BS.style_for("konkan_kerala", kerala_y - 1.0).palette == 2


def test_pid_layout():
    for crowd in range(4):
        for h in (0, 5, 63):
            p = bc.pid_of(h, crowd)
            assert 0 <= p < 64 and p >> 4 == crowd and p & 15 == h & 15
            for rel in range(len(BT.RELIGIONS)):
                w = bc.pid_of(h, crowd, rel)
                assert 0 <= w < 64 and w >> 4 == crowd and (w & 15) >> 1 == rel


def test_wall_colour_gets_own_rings():
    acc = bg.Acc()
    bg.add_building(acc, SQ, 0.0, 0.0, 5.0, 12.0, (90, 80, 70), 21, rnd, None, 300.0, None, 3,
                    roof_rgb=(10, 20, 30), wall_rgb=(200, 150, 100))
    pos, idx = np.asarray(acc.pos), np.asarray(acc.idx).reshape(-1, 3)
    walls = [t for t in idx if np.ptp(pos[t, 1]) > 1.0 and pos[t, 1].min() < 5.01]  # facade, not the roof boxes
    roofs = [t for t in idx if np.ptp(pos[t, 1]) < 1e-6 and pos[t, 1].min() > 16.0]
    assert walls and roofs
    assert all(tuple(acc.c0[v][:3]) == (200, 150, 100) and acc.c0[v][3] & 3 == bg.ROOF_TAGGED for t in walls for v in t)
    assert all(tuple(acc.c0[v][:3]) == (10, 20, 30) and acc.c0[v][3] & 3 == bg.ROOF_TAGGED for t in roofs for v in t)
    only_roof = bg.Acc()
    bg.add_building(only_roof, SQ, 0.0, 0.0, 5.0, 12.0, (90, 80, 70), 21, rnd, None, 300.0, None, 3,
                    roof_rgb=(10, 20, 30))
    p2, i2 = np.asarray(only_roof.pos), np.asarray(only_roof.idx).reshape(-1, 3)
    w2 = [t for t in i2 if np.ptp(p2[t, 1]) > 1.0 and p2[t, 1].min() < 5.01]
    assert all(only_roof.c0[v][3] & 3 == 0 for t in w2 for v in t)  # a tagged roof never colours the walls


def test_crowding_levels():
    def sq(x):
        return np.array([[x, 0], [x + 10, 0], [x + 10, 10], [x, 10]], float)
    lv = bx.crowding([sq(0), sq(11), sq(23.5), sq(60)])  # gaps 1, 2.5 and 26.5 m
    assert list(lv) == [3, 3, 2, 0]
    assert list(bx.crowding([sq(0)])) == [0]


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
    for name in ("unclassified", "house", "informal", "apartment", "industrial", "warehouse", "worship", "farm", "shed"):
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
