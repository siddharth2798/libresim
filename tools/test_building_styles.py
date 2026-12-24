"""Self-check for the region style cards (docs/BUILDINGS-PLAN.md B5, tools/ref/building_styles.json): every data region
has a card, the first matching card wins, the palette list twins the shader, and the card's roof weights, tower share
and height factors are what the pipeline uses (the code used to hard-code them).
No data/ files needed. Run: python3 tools/test_building_styles.py
"""
import dataclasses
import math
import re
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).parent))
from building import classes as bc  # noqa: E402
from building import roofs as br  # noqa: E402
from building import styles as BS  # noqa: E402
from building import tags as BT  # noqa: E402
import common as c  # noqa: E402

ROOT = Path(__file__).parent.parent
SQ = np.array([[0, 0], [12, 0], [12, 9], [0, 9]], float)


def rnd_of(seed):
    return lambda k: (math.sin(seed * 12.9898 + k * 37.719) * 43758.5453) % 1.0


def test_every_region_has_a_card():
    for r in c.REGISTRY.regions:
        assert any(r.id in w.get("regions", []) for w, _ in BS.cards()), f"{r.id} has no style card"
        for y in (0.0, -300000.0, -900000.0):
            assert 0 <= BS.style_for(r.id, y).palette < len(BS.table()["palettes"])


def test_first_match_and_latitude():
    kerala_y = (12.79 - 18.75) * BS.M_PER_DEG_LAT
    assert BS.style_for("mumbai_pune", 0.0).id == "city"
    assert BS.style_for("konkan_kerala", kerala_y + 5.0).id == "konkan"
    assert BS.style_for("konkan_kerala", kerala_y - 5.0).id == "kerala"
    assert BS.style_for("unknown_region", 0.0).id == BS.cards()[-1][1].id  # fallback: the last card


def test_palettes_twin_the_shader():
    inc = (ROOT / "game" / "world" / "building_palette.gdshaderinc").read_text()
    for i, name in enumerate(BS.table()["palettes"]):
        m = re.search(rf"REGION_{name.upper()}\s*=\s*([0-9.]+)", inc)
        if i == 0:
            assert m is None or float(m.group(1)) == 0.0  # palette 0 is the shader's default (no constant needed)
        else:
            assert m and float(m.group(1)) == i, name
    assert bc.LOOK_REGIONS == BS.table()["palettes"]


def test_bad_cards_are_refused():
    d = {"id": "x", "palette": "mars", "roof": {"pitch_prob": 0.5, "house_forms": [["gabled", 1.0]],
                                             "house_tile_share": 0.5, "informal_slab_share": 0.5}, "tower_share": 0.0}
    for bad, msg in ((d, "palette"), ({**d, "palette": "city", "roof": {**d["roof"], "house_forms": [["gabled", 0.4]]}},
                                      "sum to 1")):
        try:
            BS._card(bad, BS.table()["palettes"])
        except ValueError as e:
            assert msg in str(e)
        else:
            raise AssertionError("accepted a bad card")


def test_roof_weights_come_from_the_card():
    city = BS.by_id("city")
    gable_only = dataclasses.replace(city, house_forms=(("gabled", 1.0),), house_tile_share=0.0)
    forms = {br.choose("house", None, SQ, 108, 1.0, rnd_of(s), gable_only).form for s in range(80)}
    assert forms == {"gabled"}
    kinds = {br.choose("house", None, SQ, 108, 1.0, rnd_of(s), gable_only).kind for s in range(80)}
    assert kinds == {br.KIND_CEMENT}
    all_slab = dataclasses.replace(city, informal_slab_share=1.0)
    assert all(br.choose("informal", None, SQ, 108, 1.0, rnd_of(s), all_slab) is None for s in range(40))
    # the default (no card) is the city card, which keeps the B2 mix
    a = [br.choose("house", None, SQ, 108, 1.0, rnd_of(s)) for s in range(60)]
    b = [br.choose("house", None, SQ, 108, 1.0, rnd_of(s), city) for s in range(60)]
    assert a == b and {r.form for r in a} >= {"hipped", "gabled"}


def test_tower_share_and_height_scale_come_from_the_card():
    city = BS.by_id("city")
    f = dict(area=1200.0, aspect=1.4, corners=4, builtup=0.95, cover=0.2, grid=True)
    b = BT.Bld()
    keys = range(4000)
    def towers(style):
        n = 0
        for k in keys:
            feat = bc.Features(cx=float(k * 97 % 5000), cy=float(k * 131 % 5000), key=k, style=style, **f)
            n += bc.classify_name(b, feat) == "tower"
        return n
    assert towers(city) > 0
    assert towers(dataclasses.replace(city, tower_share=0.0)) == 0
    tall = dataclasses.replace(city, height_scale=(("apartment", 1.5),))
    feat = bc.Features(area=400.0, key=7, style=city)
    h1 = bc.height(bc.CLS["apartment"], b, feat)
    h2 = bc.height(bc.CLS["apartment"], b, dataclasses.replace(feat, style=tall))
    assert abs(h2 - 1.5 * h1) < 1e-9
    assert bc.height(bc.CLS["house"], b, dataclasses.replace(feat, style=tall)) == bc.height(bc.CLS["house"], b, feat)


def test_leh_height_limit_holds_untagged_heights_only():
    """V13: the bye-law limits of the ladakh card (15 m, commercial 18 m) cap class-rule heights, never a tag."""
    leh = BS.by_id("ladakh")
    apartment, commercial = bc.CLS["apartment"], bc.CLS["commercial"]
    def heights(style, cls, b=BT.Bld()):
        return [bc.height(cls, b, bc.Features(area=1200.0, key=k, cx=k * 97.0, cy=k * 131.0, style=style)) for k in range(400)]
    free = dataclasses.replace(leh, height_max=())
    assert max(heights(free, apartment)) > 30.0, "without the limit the class rule builds 10 floors and more"
    assert max(heights(leh, apartment)) == 15.0 and max(heights(leh, commercial)) == 18.0
    assert min(heights(leh, apartment)) == min(heights(free, apartment)), "lower ones are not touched"
    assert set(heights(leh, apartment, BT.Bld(height=27.0))) == {27.0}, "an OSM height is real"
    assert BS.table()["styles"][1]["height_max_source"], "the limit names its source"
    assert max(heights(BS.by_id("city"), apartment)) > 30.0, "Mumbai has no such limit"


def main():
    tests = [(n, f) for n, f in globals().items() if n.startswith("test_") and callable(f)]
    for name, fn in tests:
        fn()
        print("ok", name)
    print(f"all {len(tests)} passed")


if __name__ == "__main__":
    main()
