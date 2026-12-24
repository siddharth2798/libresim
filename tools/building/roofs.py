"""Roof forms for 10_buildings.py (docs/BUILDINGS-PLAN.md B2): which roof a building gets, and the pitched
roof meshes built on its wall top (building_geom.add_building calls building_roof_mesh.build_quad / dome).

choose(cls, b, ring, area, pitch_prob, rnd) -> Roof(form, kind) or None (flat roof, as before):
  the OSM roof:shape tag first (when the footprint can carry it), else class rules (houses pitched by the
  region's share, informal housing and sheds with sheet roofs, warehouses barrel or gable, big industrial
  saw-tooth, places of worship dome or spire), else flat.
Forms: gabled, hipped (half-hipped is a hip with short hip ends), pyramidal, skillion, round (barrel),
sawtooth on a convex, near-rectangular 4-corner footprint (quad_ok); dome on any footprint with room for it
(added on top of the flat roof). Pitched eaves overhang the walls by 0.3-0.6 m; slopes are two-sided so the
eave underside is closed. Kinds (shader roof material, BLD3 band byte = kind x KIND_STEP on roof vertices):
0 clay tile, 1 metal sheet, 2 cement sheet, 3 dome / spire finish.
Every builder returns the rise above the wall top, which 10_buildings.py adds to the .col top.
"""
import math
from dataclasses import dataclass

import numpy as np

from building import styles as BS
from building import tags as BT

KIND_TILE, KIND_METAL, KIND_CEMENT, KIND_DOME = 0, 1, 2, 3
KIND_STEP = 40  # band byte = kind * KIND_STEP (0, 40, 80, 120; flat-roof parapet bands use 0..200 on rtype 0 only)
QUAD_FORMS = ("gabled", "hipped", "half-hipped", "pyramidal", "skillion", "round", "sawtooth")
MIN_EDGE, MAX_SIDE = 2.0, 60.0


@dataclass
class Roof:
    form: str
    kind: int


def quad_ok(ring):
    """A convex, near-rectangular 4-corner footprint (edges 2-60 m, corners 60-120 deg)?"""
    if len(ring) != 4:
        return False
    e = np.roll(ring, -1, 0) - ring
    L = np.hypot(e[:, 0], e[:, 1])
    if L.min() < MIN_EDGE or L.max() > MAX_SIDE:
        return False
    cross = e[:, 0] * np.roll(e, -1, 0)[:, 1] - e[:, 1] * np.roll(e, -1, 0)[:, 0]
    if not (cross > 0).all():  # CCW and convex
        return False
    cosang = -(e * np.roll(e, -1, 0)).sum(1) / (L * np.roll(L, -1))
    return bool(np.all(np.abs(cosang) < 0.5))


def _weighted(r, table):
    acc = 0.0
    for form, w in table:
        acc += w
        if r < acc:
            return form
    return table[-1][0]


def choose(cls_name, b, ring, area, pitch_prob, rnd, style=None):
    """Roof for one building, or None for the flat roof (parapet, tanks) it had before B2. pitch_prob and the
    roof forms and materials of houses and informal housing come from the region's style card (building/styles.py;
    Mumbai's when None)."""
    st = style or BS.by_id("mumbai")
    quad = quad_ok(ring)
    tag = BT.ROOFS[b.roof] if b is not None else ""
    r = rnd(30)
    if tag == "dome" or tag == "onion":
        return Roof("dome", KIND_DOME) if area >= 30.0 else None
    if tag in QUAD_FORMS and quad:
        return Roof(tag, KIND_TILE if cls_name in ("house", "farm", "worship") else KIND_METAL)
    if tag == "flat":
        return None
    if tag in ("cone", "gambrel", "mansard", "saltbox") and quad:
        return Roof("hipped" if tag != "cone" else "pyramidal", KIND_TILE)
    if cls_name == "worship":
        rel = BT.RELIGIONS[b.religion] if b is not None else ""
        if rel in ("muslim",) and area >= 30.0:
            return Roof("dome", KIND_DOME)
        if quad and area < 400.0:
            return Roof("pyramidal" if rel != "christian" else "gabled", KIND_DOME if rel == "hindu" else KIND_TILE)
        return None
    if not quad:
        return None
    if cls_name in ("house", "unclassified") and area < 300.0:
        if r >= pitch_prob:
            return None
        sq = _aspect(ring) < 1.25  # a pyramid only on a near-square footprint, else a hip
        form = _weighted(rnd(31), [("hipped" if f == "pyramidal" and not sq else f, w) for f, w in st.forms])
        return Roof(form, _material(st, rnd(32)))
    if cls_name == "informal":
        if r >= st.pitch_prob:
            return None  # RCC slab with a tank
        return Roof(_weighted(rnd(31), st.forms), _material(st, rnd(32)))
    if cls_name in ("shed", "farm"):
        return Roof(_weighted(rnd(31), [("skillion", 0.45), ("gabled", 0.55)]),
                    KIND_TILE if cls_name == "farm" and rnd(32) < 0.4 else KIND_METAL)
    if cls_name == "warehouse":
        return Roof("round" if r < 0.35 else "gabled", KIND_METAL if rnd(32) < 0.7 else KIND_CEMENT)
    if cls_name == "industrial":
        if area >= 1200.0 and r < 0.5:
            return Roof("sawtooth", KIND_CEMENT if rnd(32) < 0.5 else KIND_METAL)
        return Roof("gabled", KIND_METAL) if r < 0.85 else None
    return None


def _material(st, r):
    """Clay tile, metal sheet or cement sheet by the style card's shares."""
    return KIND_TILE if r < st.tile_share else KIND_METAL if r < st.tile_share + st.metal_share else KIND_CEMENT


def _aspect(q):
    a, b = np.hypot(*(q[1] - q[0])), np.hypot(*(q[2] - q[1]))
    return max(a, b) / max(min(a, b), 1e-6)


def long_first(q):
    """The quad rolled so that edge 0-1 is the longer pair."""
    if np.hypot(*(q[1] - q[2])) > np.hypot(*(q[0] - q[1])):
        return np.roll(q, -1, axis=0), 1
    return q, 0


def outset(q, d):
    """Each corner moved out along the bisector so every edge shifts out by d (convex CCW quad)."""
    out = np.empty_like(q)
    for i in range(4):
        a, p, c = q[i - 1], q[i], q[(i + 1) % 4]
        n1 = _out_normal(a, p)
        n2 = _out_normal(p, c)
        m = n1 + n2
        out[i] = p + m * (d / max(np.dot(m, n1), 0.2))
    return out


def _out_normal(a, b):
    e = b - a
    n = np.array([e[1], -e[0]])  # right of a CCW edge = outside
    return n / max(np.hypot(*n), 1e-9)


def pitch(kind, form, rnd):
    """Rise per metre of half-span: clay tile steep, sheets shallow."""
    if form == "skillion":
        return 0.12 + 0.08 * rnd(33)
    if kind == KIND_TILE:
        return 0.42 + 0.25 * rnd(33)
    if kind == KIND_DOME:
        return 1.1 + 0.6 * rnd(33)
    return 0.2 + 0.12 * rnd(33)
