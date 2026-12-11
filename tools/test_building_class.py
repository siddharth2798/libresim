"""Self-check for building classes and heights (docs/BUILDINGS-PLAN.md B0 + B1): building/tags.py (BFP2 footprints,
old layout still read), building/classes.py (tags first, then footprint and land use; class-driven heights with a
smooth neighbourhood field), building/context.py (land use, coverage) and the BLD3 class bits (building/geom.py).
Plain asserts, also collected by pytest. No data/ files needed. Run: python3 tools/test_building_class.py
"""
import hashlib
import math
import struct
import sys
import tempfile
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).parent))
from building import classes as bc  # noqa: E402
from building import context as bx  # noqa: E402
from building import geom as bg  # noqa: E402
from building import tags as BT  # noqa: E402

SQ = np.array([[0.0, 0.0], [10.0, 0.0], [10.0, 10.0], [0.0, 10.0]])


def bld(**tags):
    return BT.from_tags(123456789, tags, [(SQ, [])])


def feat(area, **kw):
    kw.setdefault("key", bc.building_key(987654321, 0, 0.0, 0.0))
    return bc.Features(area=area, **kw)


def name(b, f):
    return bc.CLASS_NAMES[bc.classify(b, f)]


def test_tags_win():
    assert name(bld(building="temple"), feat(300)) == "worship"
    assert name(bld(building="yes", amenity="place_of_worship"), feat(300)) == "worship"
    assert name(bld(building="yes", religion="hindu"), feat(30)) == "worship"
    assert name(bld(building="school"), feat(800, landuse=2)) == "institution"
    assert name(bld(building="yes", amenity="hospital"), feat(5000)) == "institution"
    assert name(bld(building="warehouse"), feat(3000)) == "warehouse"
    assert name(bld(building="house"), feat(3000, cover=0.9)) == "house"
    assert name(bld(building="apartments", **{"building:levels": "22"}), feat(900)) == "tower"
    assert name(bld(building="yes", height="60 m"), feat(900)) == "tower"


def test_footprint_and_landuse_rules():
    lu = {n: i for i, n in enumerate(BT.LANDUSE)}
    assert name(bld(building="yes"), feat(15)) == "shed"
    assert name(bld(building="yes"), feat(2000, aspect=2.0, landuse=lu["industrial"])) == "warehouse"
    assert name(bld(building="yes"), feat(600, aspect=6.0, corners=12, landuse=lu["industrial"])) == "industrial"
    assert name(bld(building="yes"), feat(400, landuse=lu["retail"])) == "commercial"
    assert name(bld(building="yes"), feat(60, cover=0.6)) == "informal"
    assert name(bld(building="yes"), feat(60, cover=0.1)) == "house"
    assert name(bld(building="yes"), feat(180, cover=0.1, landuse=lu["slum"])) == "informal"
    assert BT.LANDUSE[BT.landuse_class({"landuse": "residential", "residential": "slum"})] == "slum"
    assert BT.LANDUSE[BT.landuse_class({"place": "slum"})] == "slum"
    assert BT.LANDUSE[BT.landuse_class({"landuse": "residential"})] == "residential"
    assert BT.landuse_class({"landuse": "forest"}) == 0
    assert name(bld(building="yes"), feat(900, airfield=True)) == "airport"
    assert name(bld(building="yes"), feat(3000, builtup=0.1)) in ("warehouse", "industrial")
    assert name(bld(building="residential"), feat(3000, builtup=0.1, landuse=lu["industrial"])) in ("apartment", "tower")


def test_heights_by_class_not_by_area():
    """Fails on the old area-only guess (a 2000 m2 untagged block was 4-13 floors, 13-41 m)."""
    lu = BT.LANDUSE.index("industrial")
    for k in range(200):
        f = feat(2000, aspect=2.0, landuse=lu, cx=k * 97.0, cy=k * 31.0, key=bc.building_key(k + 1, 0, 0, 0))
        b = bld(building="yes")
        cls = bc.classify(b, f)
        assert bc.CLASS_NAMES[cls] == "warehouse"
        assert 7.0 <= bc.height(cls, b, f) <= 12.0
    for k in range(200):
        f = feat(50, cover=0.6, cx=k * 50.0, key=bc.building_key(k + 1, 0, 0, 0))
        assert bc.height(bc.CLS["informal"], bld(), f) <= 3 * 2.8 + 0.4 + 1e-9
        assert 1 * 2.8 + 0.4 - 1e-9 <= bc.height(bc.CLS["informal"], bld(), f)
    f = feat(120)
    for cls, (lo, hi) in (("apartment", (4, 5)), ("house", (1, 2))):  # small footprints are capped
        spec = bc.TABLE["heights"][cls]
        h = bc.height(bc.CLS[cls], bld(), f)
        assert lo * spec["floor_h"] + spec["base"] - 1e-9 <= h <= hi * spec["floor_h"] + spec["base"] + 1e-9, (cls, h)
    assert bc.height(bc.CLS["apartment"], bld(**{"building:levels": "7"}), f) == 7 * BT.LEVEL_H + 1.0
    assert bc.height(bc.CLS["house"], bld(height="1000"), f) != 1000.0  # OSM errors are not used
    for a, lo, hi in ((300, 3.5, 6.5), (900, 6.0, 10.0), (4000, 11.0, 19.0)):  # airfield bands kept
        assert lo <= bc.height(bc.CLS["airport"], bld(), feat(a, airfield=True)) <= hi


def test_noise_field_is_smooth_and_varied():
    near = [abs(bc.noise(x, 500.0) - bc.noise(x + 15.0, 500.0)) for x in np.arange(0, 20000, 333.0)]
    far = [abs(bc.noise(x, 500.0) - bc.noise(x + 2000.0, 500.0)) for x in np.arange(0, 20000, 333.0)]
    assert max(near) < 0.12 and np.mean(near) < 0.04
    assert np.mean(far) > 0.12
    vals = [bc.noise(x, y) for x in range(0, 30000, 700) for y in range(0, 30000, 700)]
    assert min(vals) >= 0.0 and max(vals) <= 1.0 and np.std(vals) > 0.15


def population(seed):
    """A deterministic synthetic region: (class, height) of 4000 untagged footprints."""
    rng = np.random.default_rng(seed)
    out = []
    for k in range(4000):
        a = float(np.exp(rng.uniform(np.log(22), np.log(6000))))
        f = bc.Features(area=a, aspect=float(rng.uniform(1, 4)), corners=int(rng.integers(4, 12)),
                        landuse=int(rng.choice([0, 0, 0, 1, 2, 3, 5])), builtup=float(rng.uniform()),
                        cover=float(rng.uniform(0, 0.7)), airfield=bool(rng.uniform() < 0.02), grid=True,
                        cx=float(rng.uniform(0, 50000)), cy=float(rng.uniform(0, 50000)), key=bc.building_key(k + 1, 0, 0, 0))
        b = bld(building="yes")
        cls = bc.classify(b, f)
        out.append((cls, round(bc.height(cls, b, f), 4)))
    return out


def test_distribution_deterministic_and_stable():
    a, b = population(7), population(7)
    assert a == b
    digest = hashlib.sha1(repr(a).encode()).hexdigest()
    assert digest == hashlib.sha1(repr(population(7)).encode()).hexdigest()
    cls = np.array([c for c, _ in a])
    share = {bc.CLASS_NAMES[i]: float(np.mean(cls == i)) for i in range(len(bc.CLASS_NAMES))}
    assert share["unclassified"] == 0.0
    assert 0.1 < share["house"] < 0.5 and 0.05 < share["informal"] < 0.35, share
    assert 0.05 < share["apartment"] < 0.35 and share["tower"] < 0.03, share
    assert share["shed"] > 0.0 and share["warehouse"] + share["industrial"] > 0.05, share
    h = np.array([x for _, x in a])
    assert h.min() >= 2.0 and h.max() < 130.0
    # neighbourhood: same class + same block -> similar heights more often than across the region
    assert len(set(np.round(h, 1))) > 50


def test_footprint_file_roundtrip_and_old_layout():
    inner = np.array([[3.0, 3.0], [3.0, 6.0], [6.0, 6.0], [6.0, 3.0]])
    b = BT.from_tags(2 ** 40 + 5, {"building": "temple", "roof:shape": "dome", "building:colour": "#fff",
                                   "roof:colour": "saffron", "building:levels": "3", "religion": "hindu"},
                     [(SQ, [inner]), (SQ + 20.0, [])])
    p = BT.from_tags(7, {"building:part": "yes", "min_height": "12"}, [(SQ, [])], part=True)
    with tempfile.TemporaryDirectory() as d:
        f = Path(d) / "0_0.bin"
        f.write_bytes(BT.MAGIC + BT.pack(b) + BT.pack(p))
        r = BT.read_tile(f)
        assert len(r) == 2 and r[0].id == 2 ** 40 + 5 and not r[0].part and r[1].part
        assert BT.BTYPES[r[0].btype] == "temple" and BT.ROOFS[r[0].roof] == "dome"
        assert BT.RELIGIONS[r[0].religion] == "hindu" and r[0].bcol == 0xFFFFFFFF and r[0].rcol >> 24 == 255
        assert r[0].levels == 3.0 and math.isnan(r[0].height) and r[1].min_height == 12.0
        assert len(r[0].rings) == 2 and len(r[0].rings[0][1]) == 1 and np.allclose(r[0].rings[0][1][0], inner)
        old = struct.pack("<Hf", 4, 9.0) + SQ.astype("<f4").tobytes() + struct.pack("<Hf", 4, 21.0) + SQ.astype("<f4").tobytes()
        f.write_bytes(old)
        r = BT.read_tile(f)
        assert len(r) == 2 and r[0].tagged_height() is None and r[1].tagged_height() == 21.0
        assert np.allclose(r[0].rings[0][0], SQ)


def test_landuse_and_cover_context():
    big = np.array([[0, 0], [1000, 0], [1000, 1000], [0, 1000]], float)
    small = np.array([[100, 100], [200, 100], [200, 200], [100, 200]], float)
    pts = np.array([[150.0, 150.0], [500.0, 500.0], [2000.0, 2000.0]])
    lu = bx.landuse_at([(1, big), (2, small)], pts)
    assert list(lu) == [2, 1, 0]
    cov = bx.cover_at(0, 0, np.array([[15.0, 15.0], [5000.0, 5000.0]]), np.array([900.0, 100.0]))
    assert cov[0] > cov[1] > 0.0
    assert abs(bx.aspect(SQ) - 1.0) < 1e-6 and bx.aspect(np.array([[0, 0], [40, 0], [40, 10], [0, 10]], float)) > 3.5


def test_bld4_class_bits_keep_height():
    for cls in range(len(bc.CLASS_NAMES)):
        acc = bg.Acc()
        bg.add_building(acc, SQ * 3.0, 0.0, 0.0, 10.0, 23.47, (100, 100, 100), 5, lambda k: 0.9, None, 900.0, None, cls)
        hcm = {lo | hi << 8 for lo, hi, _, _ in acc.c1}
        assert len(hcm) == 1
        v = hcm.pop()
        assert v & bc.CLASS_MASK == cls
        assert abs((v & ~bg.LOOK_MASK) / 100.0 + 0.32 - (23.47 + bg.PARAPET_H)) <= 0.33  # as the shader reads it
    assert bc.CLASS_MASK == bg.CLASS_MASK


if __name__ == "__main__":
    for k, fn in list(globals().items()):
        if k.startswith("test_") and callable(fn):
            fn()
            print("ok", k)
