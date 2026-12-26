"""Self-check for researched landmarks (docs/BUILDINGS-PLAN.md B5): the reference file parses and keeps researched and
estimated values apart, every mesh piece is non-degenerate and faces the right way (walls and domes out, stands and
roofs up), nothing rises above the published height, features stay over their footprint, and the footprint holding a
landmark's point is the one built as it.
No data/ files needed. Run: python3 tools/test_building_landmarks.py
"""
import json
import math
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).parent))
from building import geom as bg  # noqa: E402
from building import landmarks as BL  # noqa: E402
from building import landmark_mesh as lm  # noqa: E402
from building import tags as BT  # noqa: E402

RECT = np.array([[0, 0], [80, 0], [80, 40], [0, 40]], float)
OVAL = np.array([[100 * math.cos(a), 70 * math.sin(a)] for a in np.linspace(0, 2 * math.pi, 24, endpoint=False)])


def rnd(k):
    return (math.sin(k * 37.719) * 43758.5453) % 1.0


def tris(acc, start=0):
    p = np.asarray(acc.pos, float)
    ix = np.asarray(acc.idx, int).reshape(-1, 3)
    return p, ix[(ix >= start).all(1)]


def normals(p, ix):
    """Front normals in render axes (Acc.ccw stores triangles clockwise = Godot front)."""
    a, b, c = p[ix[:, 0]], p[ix[:, 1]], p[ix[:, 2]]
    return -np.cross(b - a, c - a)


def world(p):
    """Render axes -> world (x east, y north, z up)."""
    return np.stack([p[:, 0], -p[:, 2], p[:, 1]], 1)


def check_closed_outward(acc, cx, cy, start=0):
    """Every triangle non-degenerate; side faces point away from the vertical axis at (cx, cy), caps up."""
    p, ix = tris(acc, start)
    n = normals(p, ix)
    area = np.linalg.norm(n, axis=1) * 0.5
    assert (area > 1e-6).all(), "degenerate triangle"
    w = world(p)
    cen = w[ix].mean(1)
    nw = np.stack([n[:, 0], -n[:, 2], n[:, 1]], 1)
    radial = cen[:, :2] - np.array([cx, cy])
    side = np.abs(nw[:, 2]) < 0.7 * np.linalg.norm(nw, axis=1)
    out = (nw[side, :2] * radial[side]).sum(1)
    assert (out > -1e-6).all(), f"{(out <= -1e-6).sum()} side faces point inwards"
    caps_ok = (nw[~side, 2] > 0) | ((nw[~side, :2] * radial[~side]).sum(1) > 1e-6)  # up, or an outward overhang
    assert caps_ok.all(), "a cap faces down and inwards"


def emit():
    acc = bg.Acc()
    return acc, lm.Emit(acc, 0.0, 0.0, 5, 3000 << 6)


def test_pieces_face_out_and_stay_under_their_top():
    for name, call, top in (
            ("dome", lambda em: lm.dome(em, 10, 20, 30.0, 12.0, 60.0, (200, 200, 200), drum=8.0), 60.0),
            ("minaret", lambda em: lm.minaret(em, 10, 20, 5.0, 40.0, 3.0, (240, 240, 240)), 45.0),
            ("spire", lambda em: lm.spire(em, 10, 20, 5.0, 60.0, 8.0, (200, 180, 150), (90, 80, 70), ax=0.4), 65.0),
            ("shikhara", lambda em: lm.shikhara(em, 10, 20, 5.0, 30.0, 10.0, (230, 220, 200)), 35.0),
            ("gopuram", lambda em: lm.gopuram(em, 10, 20, 5.0, 40.0, 16.0, (200, 160, 120), ax=0.2), 45.0)):
        acc, em = emit()
        col = call(em)
        try:
            check_closed_outward(acc, 10, 20)
        except AssertionError as e:
            raise AssertionError(f"{name}: {e}") from None
        h = max(p[1] for p in acc.pos)
        assert abs(h - top) < 1e-6, (name, h, top)
        assert col and all(z1 >= h - 1e-6 for _, _, z1 in col), name
        assert all(c1[2] == lm.BAND_STRUCT for c1 in acc.c1), name  # plain painted, no windows


def test_dome_is_never_taller_than_a_hemisphere():
    # a high published top goes into the finial (a stupa pinnacle, a cross), not into an egg-shaped dome
    acc, em = emit()
    lm.dome(em, 0, 0, 30.0, 12.0, 60.0, (200, 200, 200), drum=8.0, finial_rgb=(214, 178, 72))
    dome_top = max(p[1] for p, c0 in zip(acc.pos, acc.c0) if tuple(c0[:3]) == (200, 200, 200))
    assert dome_top <= 30.0 + 8.0 + 6.0 + 1e-6, dome_top
    assert abs(max(p[1] for p in acc.pos) - 60.0) < 1e-6  # the finial still reaches the published top


def test_bowl_stands_face_up_and_walls_out():
    for roof in ("none", "partial", "full"):
        acc, em = emit()
        col = lm.bowl(em, OVAL, 2.0, 25.0, 40.0, (210, 210, 205), (150, 150, 150), roof)
        p, ix = tris(acc)
        n = normals(p, ix)
        nw = np.stack([n[:, 0], -n[:, 2], n[:, 1]], 1)
        assert (np.linalg.norm(nw, axis=1) > 1e-6).all()
        w = world(p)
        cen = w[ix].mean(1)
        seat = np.array([acc.c0[t[0]][:3] == (150, 150, 150) for t in ix])
        assert seat.any() and (nw[seat, 2] > 0).all(), "stands face down"
        # stands lean in: their normals point towards the pitch centre
        assert ((nw[seat, :2] * -cen[seat, :2]).sum(1) > 0).all()
        wall = ~seat & (np.abs(nw[:, 2]) < 1e-6)
        r = np.hypot(cen[:, 0], cen[:, 1])
        outer = wall & (r > 0.9 * 70)
        assert outer.any() and ((nw[outer, :2] * cen[outer, :2]).sum(1) > 0).all(), "outer wall faces in"
        pitch = wall & (r < 0.85 * 70)
        assert pitch.any() and ((nw[pitch, :2] * cen[pitch, :2]).sum(1) < 0).all(), "pitch wall faces out"
        if roof != "none":
            up = np.array([w[t, 2].min() > 2.0 + 25.0 for t in ix])
            assert (nw[up, 2] != 0).all()
        assert col[0][2] - 2.0 >= 25.0


def test_reference_parses_and_keeps_research_apart():
    ref = json.loads(BL.REF.read_text())
    marks = BL.load()
    assert len(marks) == len(ref["landmarks"]) >= 15
    for e, m in zip(ref["landmarks"], marks):
        assert e["sources"] and e["confidence"] in ("high", "medium", "low"), e["name"]
        assert "basis" in e["model"], e["name"]
        if e["height_m"] is not None:
            assert m.height == e["height_m"], e["name"]  # research wins over the model
        for f in m.features:
            for k in ("h", "top"):
                assert f.get(k, 0.0) <= m.height + 1e-6, (e["name"], f)
        alone = any(f["kind"] in BL.OPEN for f in m.features)  # a lighthouse, statue, fort or stadium has no walls of its own
        assert m.wall_h <= m.height and (alone or m.wall_h >= 2.0), e["name"]
    # every landmark is in a region tile range of the world (Kanyakumari to Bhuj)
    ys = [m.y for m in marks]
    assert min(ys) < -1100000 and max(ys) > 400000


def test_parse_refuses_bad_entries():
    fwd = lambda lon, lat: (0.0, 0.0)  # noqa: E731
    base = {"name": "x", "lat": 0, "lon": 0, "height_m": 30.0, "model": {"features": [{"kind": "pyramid"}]}}
    for bad in (base, {**base, "height_m": 900.0, "model": {}}):
        try:
            BL.parse(bad, fwd)
        except ValueError:
            pass
        else:
            raise AssertionError("accepted a bad landmark")


def landmark(**kw):
    d = dict(name="t", x=40.0, y=20.0, height=60.0, wall_h=20.0, walls=(200, 190, 170), roof=(120, 90, 70),
             domes=(230, 230, 230), features=[])
    d.update(kw)
    return BL.Landmark(**d)


def test_match_takes_the_largest_footprint_holding_the_point():
    small = np.array([[35, 15], [45, 15], [45, 25], [35, 25]], float)
    away = RECT + 500.0
    got = BL.match([landmark()], [small, away, RECT])
    assert list(got) == [2]
    assert BL.match([landmark(x=-50.0)], [RECT]) == {}
    # a footprint bigger than the landmark allows is not it (a station drawn with its train sheds)
    assert list(BL.match([landmark(max_area=1000.0)], [small, away, RECT])) == [0]
    assert BL.match([landmark(max_area=50.0)], [small, RECT]) == {}


def test_whole_landmark_stays_over_its_footprint_and_under_its_height():
    m = landmark(features=[{"kind": "dome", "at": "centre", "d": 18.0, "drum": 6.0, "top": 50.0},
                           {"kind": "spire", "at": "corners", "h": 60.0, "w": 4.0},
                           {"kind": "minaret", "at": [0.9, 0.9], "h": 200.0, "w": 2.0}])
    acc = bg.Acc()
    col = BL.build_all(acc, m, RECT, 0.0, 0.0, 3.0, 9, 3, rnd)
    w = world(np.asarray(acc.pos, float))
    assert w[:, 2].max() <= 3.0 + 60.0 + 1e-6  # the minaret is clamped to the landmark height
    pad = 3.0
    assert w[:, 0].min() >= -pad and w[:, 0].max() <= 80 + pad and w[:, 1].min() >= -pad and w[:, 1].max() <= 40 + pad
    walls = [c1 for c1 in acc.c1 if c1[2] != lm.BAND_STRUCT]
    assert walls, "no walls"
    assert {tuple(acc.c0[i][:3]) for i, c1 in enumerate(acc.c1) if c1[2] != lm.BAND_STRUCT} >= {m.walls}
    assert len(col) == 1 + 1 + 4 + 1 and max(z1 for _, _, z1 in col) <= 3.0 + 60.0 + 1e-6
    stadium = landmark(features=[{"kind": "bowl", "stand_h": 25.0, "depth": 20.0, "roof": "partial"}])
    acc2 = bg.Acc()
    col2 = BL.build_all(acc2, stadium, RECT, 0.0, 0.0, 3.0, 9, 3, rnd)
    assert all(c1[2] == lm.BAND_STRUCT for c1 in acc2.c1)  # a bowl has no solid block of walls
    assert len(col2) == 1


FLAT = lambda x, y: np.full(np.shape(x), 3.0)  # noqa: E731


def test_new_pieces_face_out_and_reach_their_height():
    for h, make in ((30.0, lambda em: lm.lighthouse(em, 5.0, 5.0, 3.0, 30.0, 7.0, (240, 240, 235), (20, 20, 20), 3)),
                    (240.0, lambda em: lm.statue(em, 5.0, 5.0, 3.0, 240.0, 45.0, (120, 100, 80), (150, 140, 130), 58.0))):
        acc, em = emit()
        col = make(em)
        top = world(np.asarray(acc.pos, float))[:, 2].max()
        assert abs(top - (3.0 + h)) < 1e-3, (h, top)
        assert col and max(z1 for _, _, z1 in col) <= 3.0 + h + 1e-6
        p, ix = tris(acc)
        assert (np.linalg.norm(normals(p, ix), axis=1) > 1e-7).all(), "degenerate triangle"
    acc, em = emit()
    fr = BL.frame(RECT)
    lm.hip(em, *fr[:3], fr[3], fr[4], 9.0, 6.0, (120, 60, 40))
    p, ix = tris(acc)
    assert (world(normals(p, ix))[:, 2] > 0).all(), "a hipped roof faces the sky"
    assert abs(world(np.asarray(acc.pos, float))[:, 2].max() - 15.0) < 1e-3


def test_a_fort_follows_its_ground_and_stays_open_inside():
    acc, em = emit()
    slope = lambda x, y: np.asarray(x, float) * 0.1  # noqa: E731
    col = lm.fort(em, RECT, slope, 8.0, 3.0, 10.0, 9.0, (150, 130, 100))
    w = world(np.asarray(acc.pos, float))
    west, east = w[w[:, 0] < 5.0], w[w[:, 0] > 75.0]
    assert east[:, 2].max() - west[:, 2].max() > 5.0, "each wall stands on its own ground"
    assert len(col) == 2 * (4 + 2) + 4, "walls in 20 m pieces, four corner bastions"
    inside = (abs(w[:, 0] - 40) < 30) & (abs(w[:, 1] - 20) < 12)
    assert not inside.any(), "the middle of a fort is free"


def test_a_landmark_with_its_own_outline_needs_no_building():
    e = {"name": "Fort", "lat": 21.0, "lon": 72.0, "ring": [[72.0, 21.0], [72.0, 21.001], [72.001, 21.001], [72.001, 21.0]],
         "model": {"height_m": 9.0, "features": [{"kind": "fort", "wall_h": 8.0, "bastion_d": 8.0, "bastion_h": 9.0}]}}
    fort = BL.parse(e, lambda lon, lat: ((lon - 72.0) * 100000.0, (lat - 21.0) * 110000.0))
    assert fort.ring is not None and len(fort.ring) == 4
    r = fort.ring
    assert np.dot(r[:, 0], np.roll(r[:, 1], -1)) > np.dot(r[:, 1], np.roll(r[:, 0], -1)), "counter-clockwise"
    acc, marks = bg.Acc(), {}
    col = BL.build_standalone(acc, [fort, landmark()], marks, FLAT, 0.0, 0.0, 3)
    assert list(marks.values()) == [fort] and col, "the fort is built, the one without an outline is not"
    assert BL.build_standalone(bg.Acc(), [fort], {0: fort}, FLAT, 0.0, 0.0, 3) == [], "not twice when a footprint took it"


def test_a_jetty_is_a_flat_deck_on_piles_along_its_line():
    """A deck 7 m wide along a bent line, 3 m above the sea whatever the ground is, its piles under it."""
    e = {"name": "Jetty", "lat": 10.0, "lon": 72.0, "line": [[72.0, 10.0], [72.001, 10.0], [72.001, 10.0005]], "width_m": 7.0,
         "model": {"height_m": 3.0, "features": [{"kind": "jetty"}]}}
    j = BL.parse(e, lambda lon, lat: ((lon - 72.0) * 100000.0, (lat - 10.0) * 110000.0))
    r = j.ring
    area = 0.5 * (np.dot(r[:, 0], np.roll(r[:, 1], -1)) - np.dot(r[:, 1], np.roll(r[:, 0], -1)))
    assert 0.9 < area / (7.0 * 155.0) < 1.1, area
    acc = bg.Acc()
    col = BL.build_standalone(acc, [j], {}, lambda x, y: np.asarray(x, float) * 0.0 + 1.4, 0.0, 0.0, 3)
    w = world(np.asarray(acc.pos, float))
    assert abs(w[:, 2].max() - 3.0) < 1e-3 and w[:, 2].min() < 0.0, "deck at its height above the sea, piles below it"
    assert len(col) == 1 and abs(col[0][1] - 2.4) < 1e-6 and abs(col[0][2] - 3.0) < 1e-6, "only the deck is solid"
    from shapely.geometry import Point, Polygon
    deck, piles = Polygon(r).buffer(0.01), w[w[:, 2] < 0.0]
    assert len(piles) >= 4 * 15 and all(deck.contains(Point(x, y)) for x, y, _ in piles)
    p, ix = tris(acc)
    n, flat = world(normals(p, ix)), np.ptp(w[ix][:, :, 2], axis=1) < 1e-6
    top = flat & (w[ix][:, :, 2].mean(1) > 2.9)
    assert (n[top, 2] > 0).all() and top.any(), "the deck faces the sky"


def test_filled_in_pieces_leave_a_landmarks_own_outline():
    from types import SimpleNamespace as NS
    ring = np.array([[0, 0], [100, 0], [100, 60], [0, 60]], float)
    piece = lambda i, x: NS(b=NS(id=i), c=np.array([x, 30.0]))  # noqa: E731
    items = [piece(5, 50.0), piece(BT.FILL_ID + 1, 50.0), piece(BT.FILL_ID + 2, 150.0)]
    bowl = NS(ring=ring, features=[{"kind": "bowl"}])
    assert BL.clear(items, [bowl]) == [items[0], items[2]], "OSM's building and the one outside stay"
    assert BL.clear(items, [NS(ring=ring, features=[{"kind": "fort"}])]) == items, "a fort keeps its houses"
    assert BL.clear(items, [NS(ring=None, features=[])]) == items


def main():
    tests = [(n, f) for n, f in globals().items() if n.startswith("test_") and callable(f)]
    for name, fn in tests:
        fn()
        print("ok", name)
    print(f"all {len(tests)} passed")


if __name__ == "__main__":
    main()
