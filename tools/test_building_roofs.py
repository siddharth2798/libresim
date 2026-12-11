"""Self-check for roof forms (docs/BUILDINGS-PLAN.md B2): building/roofs.py (choice) and building/roof_mesh.py
(meshes) through building_geom.add_building. On fuzzed footprints every form gives non-degenerate triangles,
outward walls, up-facing roof slopes (plus their undersides), a rise that matches the mesh top (.col) and a
bounded vertex count; bad input falls back to the flat roof. No data/ files needed.
Run: python3 tools/test_building_roofs.py (also collected by pytest).
"""
import math
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).parent))
from building import geom as bg  # noqa: E402
from building import roofs as br  # noqa: E402
from building import tags as BT  # noqa: E402

BASE, H = 10.0, 6.0
MAX_EXTRA = {"gabled": 6, "hipped": 6, "half-hipped": 6, "pyramidal": 5, "skillion": 4, "round": 14}


def rnd_of(seed):
    return lambda k: (math.sin(seed * 12.9898 + k * 37.719) * 43758.5453) % 1.0


def quad(rng):
    w, d = rng.uniform(3, 40), rng.uniform(3, 25)
    a = rng.uniform(0, math.pi)
    skew = rng.uniform(-0.25, 0.25) * d
    pts = np.array([[0, 0], [w, 0], [w + skew, d], [skew, d]], float) - [w / 2, d / 2]
    rot = np.array([[math.cos(a), -math.sin(a)], [math.sin(a), math.cos(a)]])
    return pts @ rot.T + rng.uniform(-3000, 3000, 2)


def build(ring, roof, seed=1, area=None, term=None):
    acc = bg.Acc()
    if area is None:
        d1, d2 = ring[2] - ring[0], ring[3] - ring[1]
        area = abs(0.5 * (d1[0] * d2[1] - d1[1] * d2[0]))
    rise = bg.add_building(acc, ring, 0.0, 0.0, BASE, H, (120, 110, 100), 9, rnd_of(seed), roof, area, term, 1)
    return acc, rise


def tris(acc):
    p = np.asarray(acc.pos, float)
    enu = np.stack([p[:, 0], -p[:, 2], p[:, 1]], 1)  # east, north, up
    ix = np.asarray(acc.idx).reshape(-1, 3)
    a, b, c = enu[ix[:, 0]], enu[ix[:, 1]], enu[ix[:, 2]]
    n = -np.cross(b - a, c - a)  # Godot front face is clockwise in the stored order
    return ix, (a + b + c) / 3, n


def check(ring, roof, seed):
    acc, rise = build(ring, roof, seed)
    ix, cen, n = tris(acc)
    area = np.linalg.norm(n, axis=1) / 2
    assert area.min() > 1e-4, (roof, area.min())
    nn = n / np.linalg.norm(n, axis=1)[:, None]
    keys = {tuple(sorted(t)) for t in ix.tolist()}
    twin = {}
    for t in ix.tolist():
        twin[tuple(sorted(t))] = twin.get(tuple(sorted(t)), 0) + 1
    c = ring.mean(0)
    for t, ce, v in zip(ix.tolist(), cen, nn):
        two_sided = twin[tuple(sorted(t))] == 2
        if abs(v[2]) < 0.3 and not two_sided:  # a wall: faces away from the footprint centre
            assert np.dot(v[:2], ce[:2] - c) > -1e-6, (roof, "inward wall")
    roof_up = [v[2] for t, v in zip(ix.tolist(), nn) if v[2] >= 0.3]
    assert roof_up, roof
    top = max(p[1] for p in acc.pos)
    assert abs(top - (BASE + H + rise)) < 1e-4, (roof, top, rise)
    assert 0.0 < rise <= 12.0
    assert len(keys) > 0
    return len(acc.pos) - 8, rise


def test_every_form_on_fuzzed_quads():
    rng = np.random.default_rng(5)
    for form in br.QUAD_FORMS:
        for kind in (br.KIND_TILE, br.KIND_METAL, br.KIND_CEMENT):
            for s in range(40):
                ring = quad(rng)
                assert br.quad_ok(ring)
                extra, rise = check(ring, br.Roof(form, kind), s + 1)
                if form in MAX_EXTRA:
                    assert extra <= MAX_EXTRA[form], (form, extra)
                if form != "sawtooth" and kind == br.KIND_TILE:
                    assert rise <= 4.5


def test_roof_vertices_carry_the_material_and_roof_type():
    rng = np.random.default_rng(2)
    ring = quad(rng)
    acc, _ = build(ring, br.Roof("gabled", br.KIND_METAL))
    roof_v = [i for i, p in enumerate(acc.pos) if p[1] > BASE + H + 1e-6]
    assert roof_v and all(acc.c1[i][2] == br.KIND_METAL * br.KIND_STEP for i in roof_v)
    assert all(acc.c0[i][3] & 3 == 1 for i in range(len(acc.pos)))  # roof type 1 = pitched


def test_dome_sits_on_the_flat_roof():
    sq = np.array([[0, 0], [20, 0], [20, 20], [0, 20]], float)
    acc, rise = build(sq, br.Roof("dome", br.KIND_DOME), area=400.0)
    assert 5.0 < rise < 12.0
    top = max(p[1] for p in acc.pos)
    assert abs(top - (BASE + H + rise)) < 1e-4
    dome_v = [i for i, p in enumerate(acc.pos) if p[1] > BASE + H + bg.PARAPET_H + 1e-3]
    assert all(acc.c0[i][3] & 3 == 1 and acc.c1[i][2] == br.KIND_DOME * br.KIND_STEP for i in dome_v)
    tiny = np.array([[0, 0], [2, 0], [2, 2], [0, 2]], float)
    assert build(tiny, br.Roof("dome", br.KIND_DOME), area=4.0)[1] == 0.0


def test_bad_input_falls_back_to_the_flat_roof():
    concave = np.array([[0, 0], [10, 0], [2, 2], [0, 10]], float)
    thin = np.array([[0, 0], [10, 0], [10, 1], [0, 1]], float)
    five = np.array([[0, 0], [10, 0], [12, 5], [10, 10], [0, 10]], float)
    rhomb = np.array([[0, 0], [10, 0], [19, 6], [9, 6]], float)  # 34 deg corners
    for ring in (concave, thin, five, rhomb):
        assert not br.quad_ok(ring)
        acc, rise = build(ring, br.Roof("gabled", br.KIND_TILE), area=50.0)
        assert rise == 0.0 and all(c[3] & 3 == 0 for c in acc.c0)
    sq = np.array([[0, 0], [8, 0], [8, 8], [0, 8]], float)
    acc, rise = build(sq, br.Roof("hipped", br.KIND_TILE), area=64.0, term=((200, 200, 200), 0.5, 0.5))
    assert rise == 0.0  # terminals keep their own look


def test_choice_tags_classes_and_regions():
    sq = np.array([[0, 0], [12, 0], [12, 9], [0, 9]], float)
    big = np.array([[0, 0], [60, 0], [60, 40], [0, 40]], float)
    odd = np.array([[0, 0], [10, 0], [12, 5], [10, 10], [0, 10]], float)

    def b(**tags):
        return BT.from_tags(1, tags, [(sq, [])])

    assert br.choose("apartment", b(**{"roof:shape": "gabled"}), sq, 108, 0.3, rnd_of(1)).form == "gabled"
    assert br.choose("house", b(**{"roof:shape": "flat"}), sq, 108, 1.0, rnd_of(1)) is None
    assert br.choose("worship", b(religion="muslim"), odd, 300, 0.3, rnd_of(1)).form == "dome"
    assert br.choose("worship", b(religion="hindu"), sq, 108, 0.3, rnd_of(1)).form == "pyramidal"
    assert br.choose("apartment", b(), sq, 108, 1.0, rnd_of(1)) is None
    assert br.choose("house", b(), odd, 108, 1.0, rnd_of(1)) is None  # not a quad
    forms = {br.choose("warehouse", b(), big, 2400, 0.3, rnd_of(s)).form for s in range(60)}
    assert forms == {"round", "gabled"}
    assert {br.choose("industrial", b(), big, 2400, 0.3, rnd_of(s)) is not None and
            br.choose("industrial", b(), big, 2400, 0.3, rnd_of(s)).form for s in range(60)} >= {"sawtooth", "gabled"}
    for p, lo, hi in ((0.75, 0.6, 0.9), (0.3, 0.15, 0.45)):  # region share of pitched house roofs
        n = sum(br.choose("house", b(), sq, 108, p, rnd_of(s)) is not None for s in range(400))
        assert lo < n / 400 < hi, (p, n)
    a = [br.choose("house", b(), sq, 108, 0.75, rnd_of(s)) for s in range(50)]
    assert a == [br.choose("house", b(), sq, 108, 0.75, rnd_of(s)) for s in range(50)]  # deterministic


if __name__ == "__main__":
    for k, fn in list(globals().items()):
        if k.startswith("test_") and callable(fn):
            fn()
            print("ok", k)
