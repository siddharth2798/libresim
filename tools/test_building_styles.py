"""Self-check for the region style cards (docs/BUILDINGS-PLAN.md B5, tools/ref/building_styles.json): every data region
has a card, places get the look of their own region (tile centre against latitude, longitude and the Ghats line),
the look list twins the game's colours, and the card's roof weights, tower share
and height factors are what the pipeline uses (the code used to hard-code them).
No data/ files needed. Run: python3 tools/test_building_styles.py
"""
import dataclasses
import json
import math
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
FWD = c.transformer()
SQ = np.array([[0, 0], [12, 0], [12, 9], [0, 9]], float)


def rnd_of(seed):
    return lambda k: (math.sin(seed * 12.9898 + k * 37.719) * 43758.5453) % 1.0


def test_every_region_has_a_card():
    for r in c.REGISTRY.regions:
        assert any(r.id in w.get("regions", []) for w, _ in BS.cards()), f"{r.id} has no style card"
        for y in (0.0, -300000.0, -900000.0):
            assert 0 <= BS.style_for(r.id, y).palette < len(BS.table()["palettes"])


def at(lon, lat):
    """World metres of a place, by the pipeline's own projection."""
    return FWD(lon, lat)


def style_at(region, lon, lat):
    """The style of the level-0 tile holding a place (10_buildings.py asks for the tile's centre)."""
    x, y = at(lon, lat)
    mid = [(math.floor(v / c.TILE_SIZE) + 0.5) * c.TILE_SIZE for v in (x, y)]
    return BS.style_for(region, mid[1], mid[0]).id


# airports and towns (lon, lat) and the look they must get
PLACES = [("mumbai_pune", 72.868, 19.089, "mumbai"), ("mumbai_pune", 72.834, 19.098, "mumbai"),  # VABB, VAJJ
          ("mumbai_pune", 73.070, 18.990, "mumbai"), ("mumbai_pune", 73.919, 18.582, "pune"),  # Navi Mumbai, VAPO
          ("mumbai_pune", 73.380, 18.610, "pune"), ("leh", 77.546, 34.136, "ladakh"),  # Aamby Valley, Leh
          ("konkan_kerala", 74.289, 16.665, "deccan"), ("konkan_kerala", 74.618, 15.859, "deccan"),  # Kolhapur, Belagavi
          ("konkan_kerala", 75.610, 13.855, "deccan"), ("konkan_kerala", 74.890, 12.961, "konkan"),  # Shivamogga, Mangaluru
          ("konkan_kerala", 73.328, 17.013, "konkan"), ("konkan_kerala", 73.529, 16.001, "konkan"),  # Ratnagiri, Sindhudurg
          ("konkan_kerala", 73.860, 15.744, "goa"), ("konkan_kerala", 73.831, 15.380, "goa"),  # Mopa, Dabolim
          ("konkan_kerala", 73.827, 15.497, "goa"), ("konkan_kerala", 74.130, 14.813, "konkan"),  # Panaji, Karwar
          ("konkan_kerala", 75.547, 11.918, "kerala"), ("konkan_kerala", 75.955, 11.137, "kerala"),  # Kannur, Kozhikode
          ("konkan_kerala", 76.402, 10.152, "kerala"),  # Kochi
          ("gujarat", 72.742, 21.114, "gujarat"), ("gujarat", 73.226, 22.336, "gujarat"),  # Surat, Vadodara
          ("gujarat", 72.635, 23.077, "gujarat"), ("gujarat", 71.039, 22.379, "kathiawar"),  # Ahmedabad, Rajkot
          ("gujarat", 70.013, 22.465, "kathiawar"), ("gujarat", 69.656, 21.650, "kathiawar"),  # Jamnagar, Porbandar
          ("gujarat", 70.270, 21.317, "kathiawar"), ("gujarat", 68.970, 22.240, "kathiawar"),  # Keshod, Dwarka
          ("gujarat", 72.185, 21.752, "kathiawar"), ("gujarat", 70.922, 20.714, "diu"),  # Bhavnagar, Diu
          ("gujarat", 71.040, 20.820, "kathiawar"), ("gujarat", 70.370, 20.900, "kathiawar"),  # Una, Veraval
          ("gujarat", 72.810, 19.460, "mumbai_north"), ("gujarat", 72.730, 19.970, "daman_coast"),  # Virar, Dahanu
          ("gujarat", 72.843, 20.434, "daman_coast"), ("gujarat", 72.930, 20.610, "daman_coast"),  # Daman, Valsad
          ("gujarat", 70.100, 23.113, "kutch"), ("gujarat", 69.670, 23.288, "kutch"),  # Kandla, Bhuj
          ("kerala_south", 76.920, 8.482, "kerala"), ("kerala_south", 72.176, 10.824, "lakshadweep"),  # Trivandrum, Agatti
          ("karnataka_inland", 77.706, 13.199, "metrosouth"), ("karnataka_inland", 77.668, 12.950, "metrosouth"),  # VOBL, HAL
          ("karnataka_inland", 76.656, 12.232, "mysuru"), ("karnataka_inland", 76.655, 12.304, "mysuru"),  # VOMY, Mysuru
          ("karnataka_inland", 75.084, 15.362, "deccan_south"), ("karnataka_inland", 76.462, 15.335, "deccan_south"),  # VOHB, Hampi
          ("karnataka_inland", 76.957, 17.310, "slabstone"), ("karnataka_inland", 75.736, 16.830, "slabstone")]  # VOGB, Vijayapura


def test_places_get_their_own_look():
    got = {(lon, lat): style_at(r, lon, lat) for r, lon, lat, _ in PLACES}
    wrong = [(lon, lat, want, got[lon, lat]) for _, lon, lat, want in PLACES if got[lon, lat] != want]
    assert not wrong, wrong
    assert BS.style_for("unknown_region", 0.0).id == BS.cards()[-1][1].id  # fallback: the last card


def test_the_islands_have_no_tower_blocks():
    """Agatti's untagged big footprints took Kerala's apartment heights: 28 to 37 m blocks on an island of one- and
    two-storey houses. They get at most three storeys now, and most of them one or two."""
    card = BS.by_id("lakshadweep")
    got = {}
    for name in ("apartment", "commercial", "institution", "unclassified", "house", "informal"):
        hs = [bc.height(bc.CLS[name], BT.Bld(), bc.Features(area=a, cx=x * 97.0, cy=x * 41.0, key=x * 7919, grid=False, style=card))
              for a in (100, 250, 500, 1500) for x in range(200)]
        got[name] = (sorted(hs)[len(hs) // 2], max(hs))
    assert all(mid <= 7.5 and top <= 11.5 for mid, top in got.values()), got


def test_lon_of_matches_the_projection():
    for _, lon, lat, _ in PLACES[:3] + PLACES[6:]:
        x, y = at(lon, lat)
        assert abs(BS.lon_of(x, y) - lon) < 0.02, (lon, lat, BS.lon_of(x, y))


def test_line_is_interpolated_and_held_at_its_ends():
    pts = BS.table()["lines"]["ghats"]
    assert all(a[1] > b[1] for a, b in zip(pts, pts[1:])), "north to south"
    assert BS.line_lon("ghats", 30.0) == pts[0][0] and BS.line_lon("ghats", 5.0) == pts[-1][0]
    mid = (pts[3][1] + pts[4][1]) / 2
    assert abs(BS.line_lon("ghats", mid) - (pts[3][0] + pts[4][0]) / 2) < 1e-9


def test_looks_twin_the_game():
    t = BS.table()
    looks = json.loads((ROOT / "game/world/building_looks.json").read_text())["looks"]
    assert [k["id"] for k in looks] == t["palettes"] == bc.LOOKS
    assert len(t["legacy_regions"]) == len(looks) and set(t["legacy_regions"]) <= {0, 1, 2}
    assert len({s.palette for _, s in BS.cards()}) == len(looks), "every look is used"
    for k in looks:
        for row in ("walls", "informal_walls", "flat", "informal_flat", "tile", "sheet"):
            if row in k or not row.startswith("informal_"):
                assert 1 <= len(k[row]) <= 5 and abs(sum(q[0] for q in k[row]) - 1.0) < 1e-6, (k["id"], row)
                assert all(0.0 <= v <= 1.0 for q in k[row] for v in q[1:]), (k["id"], row)
    assert len({json.dumps(k["walls"]) for k in looks}) == len(looks), "two regions share their walls"


def test_bad_cards_are_refused():
    d = {"id": "x", "palette": "mars", "roof": {"pitch_prob": 0.5, "forms": [["gabled", 1.0]],
                                             "tile_share": 0.5, "metal_share": 0.2}, "tower_share": 0.0}
    for bad, msg in ((d, "palette"), ({**d, "palette": "goa", "roof": {**d["roof"], "forms": [["gabled", 0.4]]}},
                                      "sum to 1"), ({**d, "palette": "goa", "roof": {**d["roof"], "metal_share": 0.6}},
                                                    "exceed 1")):
        try:
            BS._card(bad, BS.table()["palettes"])
        except ValueError as e:
            assert msg in str(e)
        else:
            raise AssertionError("accepted a bad card")


def test_roof_weights_come_from_the_card():
    city = BS.by_id("mumbai")
    gable_only = dataclasses.replace(city, forms=(("gabled", 1.0),), tile_share=0.0, metal_share=0.0)
    forms = {br.choose("house", None, SQ, 108, 1.0, rnd_of(s), gable_only).form for s in range(80)}
    assert forms == {"gabled"}
    kinds = {br.choose("house", None, SQ, 108, 1.0, rnd_of(s), gable_only).kind for s in range(80)}
    assert kinds == {br.KIND_CEMENT}
    all_slab = dataclasses.replace(city, pitch_prob=0.0)
    assert all(br.choose("informal", None, SQ, 108, 1.0, rnd_of(s), all_slab) is None for s in range(40))
    # informal housing takes the card's materials too: Mumbai's is mostly metal sheet
    inf = [br.choose("informal", None, SQ, 108, 1.0, rnd_of(s), city) for s in range(400)]
    metal = sum(r is not None and r.kind == br.KIND_METAL for r in inf) / max(sum(r is not None for r in inf), 1)
    assert 0.6 < metal < 0.85, metal
    # the default (no card) is Mumbai's
    a = [br.choose("house", None, SQ, 108, 1.0, rnd_of(s)) for s in range(60)]
    b = [br.choose("house", None, SQ, 108, 1.0, rnd_of(s), city) for s in range(60)]
    assert a == b and {r.form for r in a} == {"skillion", "gabled"}


def test_tower_share_and_height_scale_come_from_the_card():
    city = BS.by_id("mumbai")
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
    assert next(s for s in BS.table()["styles"] if s["id"] == "ladakh")["height_max_source"], "the limit names its source"
    assert max(heights(BS.by_id("mumbai"), apartment)) > 30.0, "Mumbai has no such limit"


def main():
    tests = [(n, f) for n, f in globals().items() if n.startswith("test_") and callable(f)]
    for name, fn in tests:
        fn()
        print("ok", name)
    print(f"all {len(tests)} passed")


if __name__ == "__main__":
    main()
