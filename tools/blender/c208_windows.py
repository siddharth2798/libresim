"""c208 windows: outlines on the fuselage skin, holes, frames and panes (exterior and interior share them).

A window is a convex "core" polygon in metres with a corner radius; its outline is the core grown by the radius
(Minkowski sum with a disc), so growing or shrinking the outline keeps the same point count. Side windows are drawn in
(x, z) on one side; the windshield in (x, a) with a = signed skin angle * WS_R (an arc length over the top).
Everything is turned into (x, signed angle) on the skin (c208_shape.fuse_point), where holes are tested and decals built.
"""
import math

import numpy as np

import c208_shape as S

WS_R = 0.80   # metres per radian over the windshield (approximate skin radius there)
ARC_N = 8     # points per rounded corner
EDGE_STEP = 0.06  # longest straight piece of an outline (m)
# name, space, side (+1 right / -1 left / 0 both), core polygon (convex, counter-clockwise in its 2D space), radius, glass
_CABIN = ((167, 183), (191, 211), (223, 243), (258, 278), (284, 304), (309, 329), (334, 354))  # fuselage stations W1..W7
_R, _Z0, _Z1 = 0.065, 1.985, 2.305     # corner radius and height of the cabin windows


def _at_cabin(core):
    """The windscreen and door windows are drawn in the cockpit scripts' x."""
    return [(x + S.CABIN_DX, v) for x, v in core]


WINDOWS = [
    {"name": "windshield", "space": "top", "side": 0, "r": 0.10, "glass": True,
     "core": _at_cabin([(3.10, -0.72), (3.62, -0.58), (3.62, 0.58), (3.10, 0.72)])},
]
for _s in (-1, 1):
    _n = "L" if _s < 0 else "R"
    WINDOWS.append({"name": "door_" + _n, "space": "side", "side": _s, "r": 0.07, "glass": True,
                    "core": _at_cabin([(3.86, 1.93), (4.49, 1.93), (4.49, 2.40), (3.98, 2.40)])})
    for _i, (_a, _b) in enumerate(_CABIN):
        _xa, _xb = S.fs(_a) + _R, S.fs(_b) - _R
        _low = [(_xa, _Z0 + _R), (_xb, _Z0 + _R + (0.05 if _i == 6 else 0.0))]  # the last one's lower edge slants
        WINDOWS.append({"name": "cabin_%s%d" % (_n, _i + 1), "space": "side", "side": _s, "r": _R, "glass": False,
                        "core": _low + [(_xb, _Z1 - _R), (_xa, _Z1 - _R)]})


def rounded(core, r):
    """Outline = convex core polygon grown by r (r may be > 0 only); ARC_N points per corner, and each straight edge cut
    into pieces of at most EDGE_STEP (the count comes from the core, so every grow of one window has the same points).
    Without the cuts the windshield's 1.45 m top edge was one chord under the curved roof: a flat bar across the view
    with a slot of sky above it (glass and cabin trim both)."""
    c = np.asarray(core, float)
    n = len(c)
    out = []
    for i in range(n):
        p0, p1, p2 = c[i - 1], c[i], c[(i + 1) % n]
        e0, e1 = p1 - p0, p2 - p1
        n0 = np.array([e0[1], -e0[0]]) / np.linalg.norm(e0)  # outward normal for a counter-clockwise polygon
        n1 = np.array([e1[1], -e1[0]]) / np.linalg.norm(e1)
        a0, a1 = math.atan2(n0[1], n0[0]), math.atan2(n1[1], n1[0])
        while a1 < a0:
            a1 += 2 * math.pi
        for a in np.linspace(a0, a1, ARC_N):
            out.append(p1 + r * np.array([math.cos(a), math.sin(a)]))
        k = max(1, math.ceil(float(np.linalg.norm(e1)) / EDGE_STEP))
        for j in range(1, k):                                   # the straight edge to the next corner, offset by r
            out.append(p1 + e1 * (j / k) + r * n1)
    return np.array(out)


def _ccw(core):
    c = np.asarray(core, float)
    area = 0.5 * np.sum(c[:, 0] * np.roll(c[:, 1], -1) - np.roll(c[:, 0], -1) * c[:, 1])
    return c if area > 0 else c[::-1]


def outline(win, grow=0.0):
    """Window outline in (x, signed angle) on the skin, grown by `grow` metres (negative shrinks, down to -r)."""
    p = rounded(_ccw([(x - S.DX, v) for x, v in win["core"]]), max(win["r"] + grow, 0.004))
    if win["space"] == "top":
        return _ccw(np.stack([p[:, 0], p[:, 1] / WS_R], 1))
    t = S.theta_for_z(p[:, 0], p[:, 1])
    return _ccw(np.stack([p[:, 0], win["side"] * t], 1))  # counter-clockwise in (x, signed angle) = faces point out


def inside(poly, pts):
    """Even-odd test of points (n, 2) against a polygon (m, 2)."""
    x, y = pts[:, 0][:, None], pts[:, 1][:, None]
    x0, y0 = poly[:, 0][None, :], poly[:, 1][None, :]
    x1, y1 = np.roll(poly[:, 0], -1)[None, :], np.roll(poly[:, 1], -1)[None, :]
    cross = ((y0 > y) != (y1 > y)) & (x < (x1 - x0) * (y - y0) / np.where(y1 == y0, 1e-12, y1 - y0) + x0)
    return np.count_nonzero(cross, axis=1) % 2 == 1


def skin(xt, off=0.0, inset=0.0):
    """3D points of (x, signed angle) params, pushed `off` metres out along the skin normal (inset: inner skin)."""
    x, st = xt[..., 0], xt[..., 1]
    side = np.where(st < 0, -1.0, 1.0)
    t = np.abs(st)
    p = S.fuse_point(x, t, side, inset)
    if off == 0.0:
        return p
    e = 1e-3
    px = S.fuse_point(x + e, t, side, inset) - p
    pt = S.fuse_point(x, t + e, side, inset) - p
    nrm = np.cross(px, pt) * side[..., None]
    nrm /= np.linalg.norm(nrm, axis=-1, keepdims=True)
    return p + off * nrm


def _face(md, ids, params, mat, uv_of, flip):
    u = uv_of(np.array(params)) if uv_of else [(0.0, 0.0)] * len(ids)
    if flip:
        ids, u = ids[::-1], list(u)[::-1]
    md.face(ids, u, mat)


def ring(md, a, b, off, mat, uv_of=None, inset=0.0, flip=False):
    """Quad ring between two outlines a, b (same count) on the skin; uv_of(corner params (k, 2)) -> k UVs per face."""
    ia = [md.vert(p) for p in skin(a, off, inset)]
    ib = [md.vert(p) for p in skin(b, off, inset)]
    n = len(a)
    for i in range(n):
        j = (i + 1) % n
        _face(md, [ia[i], ia[j], ib[j], ib[i]], [a[i], a[j], b[j], b[i]], mat, uv_of, flip)


def pane(md, poly, off, mat, rings=4, uv_of=None, inset=0.0, flip=False):
    """Fill a star-shaped outline with rings toward its centroid, on the skin pushed out by `off`."""
    c = poly.mean(axis=0)
    loops = [c + (poly - c) * (1.0 - k / rings) for k in range(rings)]
    for k in range(rings - 1):
        ring(md, loops[k], loops[k + 1], off, mat, uv_of, inset, flip)
    inner = loops[-1]
    ic = md.vert(skin(c[None, :], off, inset)[0])
    ii = [md.vert(p) for p in skin(inner, off, inset)]
    for i in range(len(ii)):
        j = (i + 1) % len(ii)
        _face(md, [ii[i], ii[j], ic], [inner[i], inner[j], c], mat, uv_of, flip)
