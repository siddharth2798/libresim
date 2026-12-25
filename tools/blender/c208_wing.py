"""c208 exterior: strut-braced wing (3 deg dihedral, one straight taper, moulded tips, root fillets), Fowler flaps,
ailerons, struts. Lamps, vortex generators, pitots and the other small parts: c208_wing_parts.py.

build(mats) -> (objects, pivots). Pivots follow convert_c172p: pivot_flap_L/R, pivot_aileron_L/R with +X along +y
(+angle = trailing edge down). The Fowler flap hinge is a virtual point FOWLER_D below the flap nose, so a turn moves the
flap aft as it goes down (30 deg: about 0.28 m aft).
"""
import math

import numpy as np
from mathutils import Vector
from mathutils.geometry import tessellate_polygon

import c208_atlas as A
import c208_foil as F
import c208_lib as L
import c208_shape as S
import c208_wing_parts

FOWLER_D = 0.55
N_LE = 20         # points per surface ahead of the cut
GAP = 0.004       # chord gap between the wing and a control surface


def tip_k(y):
    """Share of the local chord left at span y: 1 on the wing, falling round the moulded tip to a point at the trailing edge."""
    f = min(max((abs(y) - S.WING_TIP_Y) / (S.WING_SPAN_HALF - S.WING_TIP_Y), 0.0), 1.0)
    return max((1.0 - f ** 2.3) ** 0.55, 0.05)


def pt(y, xc, zc):
    """Wing point, drawn in toward the trailing edge on the tip."""
    k = tip_k(y)
    return S.wing_point(y, 1.0 - (1.0 - xc) * k, zc * k)


def section_loop(y, xu, xl):
    """Section cut at xu (upper skin) and xl (lower skin): upper cut -> leading edge -> lower cut -> cove under the upper
    skin and back. Returns points and a tag per edge: 1 upper, 0 lower, 2 hidden."""
    bu, bl = F.front(N_LE, 0.45), F.front(N_LE, 0.45)
    bu = np.concatenate([bu, np.linspace(0.45, xu, 9)[1:]])
    bl = np.concatenate([bl, np.linspace(0.45, xl, 8)[1:]])
    zu, zl = S.wing_z(y, bu), S.wing_z(y, bl, False)
    p = [(b, z) for b, z in zip(bu[::-1], zu[::-1])] + [(b, z) for b, z in zip(bl[1:], zl[1:])]
    tag = [1] * (len(bu) - 1) + [0] * (len(bl) - 1)
    if xu > xl + 1e-6:                                    # the flap's cove
        c = np.linspace(xl, xu, 6)
        z = S.wing_z(y, c) - np.interp(c, (xl, xu), (0.012, 0.0025))
        p += list(zip(c, z))
        tag += [2] * 7
    else:
        tag += [2]
    return [pt(y, *q) for q in p], tag


def uv_of(p, tag):
    return A.spare_uv(p[0], p[1]) if tag == 2 else A.wing_uv(p[0], p[1], tag == 1)


def loft(md, loops, tags, mat, caps=(False, False)):
    """Faces between closed loops at growing y (outward for counter-clockwise loops seen from -y), with flat ends."""
    ids = [[md.vert(p) for p in lp] for lp in loops]
    n = len(loops[0])
    for i in range(len(loops) - 1):
        for j in range(n):
            q = [(i, j), (i + 1, j), (i + 1, (j + 1) % n), (i, (j + 1) % n)]
            md.face([ids[a][b] for a, b in q], [uv_of(loops[a][b], tags[j]) for a, b in q], mat)
    for i, on, facing in ((0, caps[0], -1), (len(loops) - 1, caps[1], 1)):
        if not on:
            continue
        lp = loops[i]
        for t in tessellate_polygon([[Vector((p[0], p[2], 0)) for p in lp]]):
            a, b, c = (np.array(lp[k]) for k in t)
            good = np.cross(b - a, c - a)[1] * facing > 0
            t = t if good else t[::-1]
            md.face([ids[i][k] for k in t], [uv_of(lp[k], 2) for k in t], mat)


def stations(a, b, step=0.24):
    fine = [y for y in np.arange(S.FILLET[0], S.FILLET[1] + 0.01, 0.065) if a < y < b]
    y = np.linspace(a, b, max(2, int(math.ceil((b - a) / step)) + 1))
    y = np.concatenate([[v for v in y if not (S.FILLET[0] < v < S.FILLET[1]) or v in (a, b)], fine])
    return np.unique(np.round(y, 4))


def ordered(ys, side):
    return [side * y for y in ys][::side]


def wing_half(md, side, mat):
    """Main wing panel of one side, control surfaces cut out, with the moulded tip."""
    sh = 1 - S.FLAP_SHROUD
    spans = [(0.0, S.FLAP_Y[0], 1.0, 1.0), (*S.FLAP_Y, sh, 1 - S.FLAP_CF), (S.FLAP_Y[1], S.AIL_Y[0], 1.0, 1.0),
             (*S.AIL_Y, 1 - S.AIL_CF, 1 - S.AIL_CF), (S.AIL_Y[1], S.WING_SPAN_HALF, 1.0, 1.0)]
    for k, (a, b, xu, xl) in enumerate(spans):
        ys = stations(a, b)
        if k == 4:
            ys = a + (b - a) * np.sin(np.linspace(0, math.pi / 2, 18))
        cap = (k > 0, k < 4) if side > 0 else (k < 4, k > 0)
        lt = [section_loop(y, xu, xl) for y in ordered(ys, side)]
        loft(md, [q[0] for q in lt], lt[0][1], mat, (cap[0], cap[1] or (k == 4 and side > 0)))


def control(md, y0, y1, cf, shroud, mat, side):
    """A flap or aileron: round nose, the wing's own contour behind, the part under the shroud a little thinner."""
    x0 = 1.0 - cf + GAP
    b = np.concatenate([F.front(9, 0.22), np.linspace(0.22, 1.0, 12)[1:]])
    x = x0 + b * (1 - x0)

    def loop(y):
        zu, zl = S.wing_z(y, x), S.wing_z(y, x, False)
        zu = zu - np.where(x < 1 - shroud, 0.0075, 0.0) * np.clip((1 - shroud + 0.004 - x) / 0.03, 0, 1)
        f = np.sqrt(np.clip(1 - (1 - np.clip(b / 0.20, 0, 1)) ** 2, 0, 1))
        m, h = 0.5 * (zu + zl), 0.5 * (zu - zl) * f
        return [pt(y, *q) for q in list(zip(x[::-1], (m + h)[::-1])) + list(zip(x[1:], (m - h)[1:]))]
    tags = [1 if xx > 1 - shroud + 1e-6 else 2 for xx in x[::-1][1:]] + [0] * (len(x) - 1) + [2]
    loft(md, [loop(y) for y in ordered(stations(y0, y1), side)], tags, mat, (True, True))
    return [pt(side * y, 1.0 - cf, 0.0) for y in (y0, y1)]


def strut(md, side, mat):
    """Streamlined strut, chord 0.235 x 0.07, flared into its fairings at the fuselage and under the wing."""
    y = S.STRUT_WING_Y
    end = np.array(S.wing_point(side * y, 0.30, float(S.wing_z(y, 0.30, False)) + 0.02))
    a = np.array(S.STRUT_FUSE) * (1, side, 1)
    d = end - a
    q = F.front(11, 1.0)
    h = F.thickness(q, 0.30)
    sec = np.array(list(zip(q[::-1], h[::-1])) + list(zip(q[1:-1], -h[1:-1])))
    nrm = np.cross(d, (1.0, 0, 0)) * side
    nrm /= np.linalg.norm(nrm)
    fs = np.array([0.0, 0.03, 0.06, 0.10, 0.15, 0.30, 0.45, 0.60, 0.75, 0.86, 0.91, 0.95, 0.98, 1.0])
    rows = []
    for f in fs:
        g = 1 + 0.75 * max(1 - f / 0.12, 0) ** 2 + 0.9 * max(1 - (1 - f) / 0.12, 0) ** 2
        rows.append([a + d * f + np.array(((s - 0.4) * 0.235 * g, 0, 0)) + nrm * t * 0.235 * g for s, t in sec])
    r, n = A.STRUT_RECT[side], len(sec)
    ids = [[md.vert(p) for p in row] for row in rows]
    for i in range(len(rows) - 1):
        for j in range(n):
            c = [(i, j), (i, j + 1), (i + 1, j + 1), (i + 1, j)]
            c = c if side > 0 else c[::-1]
            md.face([ids[u][v % n] for u, v in c], [A.uv(r, A.FUSE, fs[u], v / n) for u, v in c], mat)


def build(mats):
    obs, piv = [], {}
    md, ms = L.MeshData(), L.MeshData()
    for side in (-1, 1):
        wing_half(md, side, 0)
        strut(ms, side, 0)
    obs.append(L.make_object("wing", md, [mats["wing"]], 35.0))
    obs.append(L.make_object("wing_struts", ms, [mats["fuse"]], 50.0))
    obs += c208_wing_parts.build(mats)
    for side, sn in ((-1, "L"), (1, "R")):
        for kind, (y0, y1), cf, sh in (("flap", S.FLAP_Y, S.FLAP_CF, S.FLAP_SHROUD), ("aileron", S.AIL_Y, S.AIL_CF, 1.0)):
            md = L.MeshData()
            nose = control(md, y0 + GAP, y1 - GAP, cf, sh, 0, side)
            if kind == "aileron":
                c208_wing_parts.wicks(md, side, 1)
            name = "%s_%s" % (kind, sn)
            ob = L.make_object(name, md, [mats["wing"], mats["black"]], 35.0)
            obs.append(ob)
            p0, p1 = (np.array(v) for v in (nose if side > 0 else nose[::-1]))
            off = np.array((0.0, 0.0, -FOWLER_D) if kind == "flap" else (0.05, 0, 0))
            p0, p1 = p0 + off, p1 + off
            e = L.empty("pivot_" + name, tuple(p0), tuple(p1))
            L.reparent([ob], e)
            piv[name] = {"p1": [round(float(v), 4) for v in p0], "p2": [round(float(v), 4) for v in p1]}
    return obs, piv
