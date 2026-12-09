"""c208 exterior: high strut-braced wing (3 deg dihedral, taper outboard), Fowler flaps, ailerons, tips, struts,
landing / taxi lenses in the leading edges, stall-warning vane, root air inlets, fuel vents and the pitot.

build(mats) -> (objects, pivots). Pivots follow convert_c172p: pivot_flap_L/R, pivot_aileron_L/R with +X along +y
(+angle = trailing edge down). The Fowler flap hinge is a virtual point FOWLER_D below the flap nose, so a turn moves the
flap aft as it goes down (30 deg: about 0.28 m aft).
"""
import math

import numpy as np

import c208_atlas as A
import c208_lib as L
import c208_shape as S
from c208_fuselage import tube

N = 20          # points per airfoil surface
FOWLER_D = 0.55


def _half(tc, xmax, camber=0.02):
    """Upper and lower (x/c, z/c) from the LE to x/c = xmax (cosine spaced)."""
    b = xmax * 0.5 * (1 - np.cos(np.linspace(0, math.pi, N)))
    yt = 5 * tc * (0.2969 * np.sqrt(b) - 0.126 * b - 0.3516 * b ** 2 + 0.2843 * b ** 3 - 0.1036 * b ** 4)
    p = 0.3
    yc = np.where(b < p, camber / p ** 2 * (2 * p * b - b ** 2), camber / (1 - p) ** 2 * (1 - 2 * p + 2 * p * b - b ** 2))
    return b, yc + yt, yc - yt


def section_loop(y, xmax, tscale=1.0, x0=0.0):
    """Closed loop upper TE -> LE -> lower TE in model coordinates; returns points and the LE index."""
    b, up, lo = _half(S.wing_tc(y) * tscale, xmax)
    b = x0 + b * (xmax - x0) / max(xmax, 1e-6) if x0 > 0 else b
    pts = [S.wing_point(y, b[k], up[k]) for k in range(N - 1, -1, -1)]
    pts += [S.wing_point(y, b[k], lo[k]) for k in range(1, N)]
    return pts, N - 1


def loft(md, ys, xmax, mat, tscale=None, close_te=True, uvf=A.wing_uv):
    """Wing segment through stations ys (increasing y); tscale(y) thins the tip cap."""
    loops = [section_loop(y, xmax, 1.0 if tscale is None else tscale(y))[0] for y in ys]
    ids = [[md.vert(p) for p in lp] for lp in loops]
    n = len(loops[0])
    for i in range(len(ys) - 1):
        for j in range(n - 1):
            top = j < N - 1
            q = [(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)]
            md.face([ids[a][b] for a, b in q], [uvf(loops[a][b][0], loops[a][b][1], top) for a, b in q], mat)
        if close_te:
            q = [(i, n - 1), (i + 1, n - 1), (i + 1, 0), (i, 0)]
            md.face([ids[a][b] for a, b in q], [uvf(loops[a][b][0], loops[a][b][1], False) for a, b in q], mat)
    return ids


def end_cap(md, y, xmax, mat, facing):
    """Close a truncated segment end (facing = -1 toward -y, +1 toward +y)."""
    lp, _ = section_loop(y, xmax)
    ids = [md.vert(p) for p in lp]
    c = md.vert(np.mean(np.array(lp), 0))
    for j in range(len(ids)):
        tri = [ids[j], ids[(j + 1) % len(ids)], c]  # the loop runs counter-clockwise in (x, z): faces -y
        md.face(tri[::-1] if facing > 0 else tri, [A.wing_uv(lp[0][0], y, False)] * 3, mat)


def stations(a, b, step=0.22):
    n = max(2, int(math.ceil(abs(b - a) / step)) + 1)
    return list(np.linspace(a, b, n))


def wing_half(md, side, mat):
    """Main wing panel of one side (control surfaces cut out), with the rounded tip cap."""
    spans = [(0.0, S.FLAP_Y[0], 1.0), (S.FLAP_Y[0], S.FLAP_Y[1], 1 - S.FLAP_CF), (S.FLAP_Y[1], S.AIL_Y[0], 1.0),
             (S.AIL_Y[0], S.AIL_Y[1], 1 - S.AIL_CF), (S.AIL_Y[1], S.WING_TIP_Y, 1.0)]
    for a, b, xmax in spans:
        ys = stations(a, b)
        ys = [side * y for y in ys][::(1 if side > 0 else -1)]
        loft(md, ys, xmax, mat)
        if xmax < 1.0:
            end_cap(md, side * a, xmax, mat, -side)
            end_cap(md, side * b, xmax, mat, side)
    tip = [S.WING_TIP_Y + (S.WING_SPAN_HALF - S.WING_TIP_Y) * math.sin(v * math.pi / 2) for v in np.linspace(0, 1, 7)]
    ys = [side * y for y in tip][::(1 if side > 0 else -1)]

    def thin(y):
        f = min(max((abs(y) - S.WING_TIP_Y) / (S.WING_SPAN_HALF - S.WING_TIP_Y), 0.0), 1.0)
        return max((1.0 - f * f) ** 0.3, 0.02)
    loft(md, ys, 1.0, mat, tscale=thin)


def control(md, y0, y1, cf, mat, side):
    """A flap or aileron: its own small airfoil filling the cut-out (nose tucked under the wing's trailing skin)."""
    def loop(y):
        x0 = 1.0 - cf - 0.012
        b = 0.5 * (1 - np.cos(np.linspace(0, math.pi, N)))
        th = 0.92 * (np.interp(x0, *_xy(y))) / (1.0 - x0)
        _, fu, fl = _half(th, 1.0, camber=0.0)
        zc = np.interp(x0 + b * (1 - x0), *_camber())
        pts = [S.wing_point(y, x0 + b[k] * (1 - x0), zc[k] + fu[k] * (1 - x0)) for k in range(N - 1, -1, -1)]
        return pts + [S.wing_point(y, x0 + b[k] * (1 - x0), zc[k] + fl[k] * (1 - x0)) for k in range(1, N)]
    ys = stations(y0, y1, 0.25)
    ys = [side * y for y in ys][::(1 if side > 0 else -1)]
    loops = [loop(y) for y in ys]
    ids = [[md.vert(p) for p in lp] for lp in loops]
    n = len(loops[0])
    for i in range(len(ys) - 1):
        for j in range(n - 1):
            q = [(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)]
            md.face([ids[a][b] for a, b in q], [A.wing_uv(loops[a][b][0], loops[a][b][1], j < N - 1) for a, b in q], mat)
    for i, facing in ((0, -1), (len(ys) - 1, 1)):
        c = md.vert(np.mean(np.array(loops[i]), 0))
        for j in range(n):
            tri = [ids[i][j], ids[i][(j + 1) % n], c]
            md.face(tri[::-1] if facing > 0 else tri, [A.wing_uv(loops[i][0][0], loops[i][0][1], False)] * 3, mat)
    xn = 1.0 - cf
    return [S.wing_point(side * y, xn, 0.0) for y in (y0, y1)]


def _xy(y):
    """Airfoil total thickness (z/c) as a function of x/c, for np.interp."""
    b, up, lo = _half(S.wing_tc(y), 1.0)
    return b, up - lo


def _camber():
    b, up, lo = _half(0.0, 1.0)
    return b, up


def strut(md, side, mat):
    """Streamlined strut from the fuselage to the wing underside (about 30 % chord at STRUT_WING_Y)."""
    fx, fy, fz = S.STRUT_FUSE
    y = S.STRUT_WING_Y
    b, up, lo = _half(S.wing_tc(y), 1.0)
    wx, wy, wz = S.wing_point(y, 0.30, float(np.interp(0.30, b, lo)))
    ends = [np.array((fx, side * fy, fz)), np.array((wx, side * wy, wz + 0.02))]
    a = np.linspace(0, 2 * math.pi, 13)[:-1]
    sec = [(0.085 * math.cos(t) * (1.0 if math.cos(t) < 0 else 1.15), 0.026 * math.sin(t) * (1 - 0.5 * max(math.cos(t), 0))) for t in a]
    d = ends[1] - ends[0]
    n_up = np.cross(d, (1, 0, 0))
    n_up /= np.linalg.norm(n_up)
    rows = []
    for k, f in enumerate(np.linspace(0, 1, 6)):
        p = ends[0] + d * f
        rows.append([p + np.array((sx, 0, 0)) + n_up * sz for sx, sz in sec])
    r = A.STRUT_RECT[side]
    ids = [[md.vert(p) for p in row] for row in rows]
    for i in range(len(rows) - 1):
        for j in range(len(a)):
            k = (j + 1) % len(a)
            q = [ids[i][j], ids[i][k], ids[i + 1][k], ids[i + 1][j]]
            uv = [A.uv(r, A.FUSE, i / 5, j / 12), A.uv(r, A.FUSE, i / 5, (j + 1) / 12),
                  A.uv(r, A.FUSE, (i + 1) / 5, (j + 1) / 12), A.uv(r, A.FUSE, (i + 1) / 5, j / 12)]
            md.face(q, uv, mat)


def le_patch(md, side, y0, y1, mat, x_lo, x_up, grow=1.04):
    """A patch over the leading edge from x/c = x_lo on the lower skin round to x_up on the upper, a little proud."""
    rows = []
    for y in np.linspace(y0, y1, 5):
        b, up, lo = _half(S.wing_tc(y) * grow, max(x_lo, x_up))
        lower = [S.wing_point(side * y, b[k], lo[k]) for k in range(N - 1, 0, -1) if b[k] <= x_lo + 1e-9]
        upper = [S.wing_point(side * y, b[k], up[k]) for k in range(N) if b[k] <= x_up + 1e-9]
        rows.append(lower + upper)
    md.grid(rows if side > 0 else rows[::-1], None, mat, flip=True)


def lens(md, side, y0, y1, mat):
    """A clear lamp lens set in the leading edge (landing / taxi lights)."""
    le_patch(md, side, y0, y1, mat, 0.045, 0.012)


def small_parts(md, m_metal, m_black):
    """Stall-warning vane (left LE), pitot (under the left wing), fuel vents, root air inlets."""
    x, y, z = S.wing_point(-3.0, -0.005, -0.012)
    tube(md, [(x + 0.01, y, z), (x - 0.04, y, z - 0.005)], 0.012, m_metal, n=6, squash=0.3)
    px, py, pz = S.wing_point(-5.6, 0.22, -0.07)
    tube(md, [(px, py, pz + 0.02), (px, py, pz - 0.16), (px - 0.02, py, pz - 0.19), (px - 0.30, py, pz - 0.19)], 0.011, m_metal, n=8, cap=m_black)
    for s in (-1, 1):
        vx, vy, vz = S.wing_point(s * 1.45, 0.45, -0.07)
        tube(md, [(vx, vy, vz + 0.02), (vx, vy, vz - 0.07), (vx - 0.05, vy, vz - 0.09)], 0.009, m_metal, n=6, cap=m_black)


def inlets(md, mat):
    """Dark cabin-air inlets in the wing root leading edges."""
    for s in (-1, 1):
        le_patch(md, s, 1.00, 1.40, mat, 0.03, 0.0, grow=1.03)


def build(mats):
    obs, piv = [], {}
    md = L.MeshData()
    for side in (-1, 1):
        wing_half(md, side, 0)
    obs.append(L.make_object("wing", md, [mats["wing"]], 30.0))
    md = L.MeshData()
    for side in (-1, 1):
        strut(md, side, 0)
    obs.append(L.make_object("wing_struts", md, [mats["fuse"]], 50.0))
    md = L.MeshData()
    for side in (-1, 1):
        lens(md, side, 4.75, 5.15, 0)
    obs.append(L.make_object("wing_lamp_lenses", md, [mats["lens"]], 50.0))
    md = L.MeshData()
    small_parts(md, 0, 1)
    inlets(md, 1)
    obs.append(L.make_object("wing_details", md, [mats["metal"], mats["black"]], 50.0))
    for side, sn in ((-1, "L"), (1, "R")):
        for kind, (y0, y1), cf in (("flap", S.FLAP_Y, S.FLAP_CF), ("aileron", S.AIL_Y, S.AIL_CF)):
            md = L.MeshData()
            nose = control(md, y0, y1, cf, 0, side)
            ob = L.make_object("%s_%s" % (kind, sn), md, [mats["wing"]], 30.0)
            obs.append(ob)
            p0, p1 = (np.array(nose[1]), np.array(nose[0])) if side < 0 else (np.array(nose[0]), np.array(nose[1]))
            if kind == "flap":
                down = np.array((0.0, 0.0, -FOWLER_D))
                p0, p1 = p0 + down, p1 + down
            else:
                p0, p1 = p0 + np.array((0.03, 0, 0)), p1 + np.array((0.03, 0, 0))
            name = "%s_%s" % (kind, sn)
            e = L.empty("pivot_" + name, tuple(p0), tuple(p1))
            L.reparent([ob], e)
            piv[name] = {"p1": [round(float(v), 4) for v in p0], "p2": [round(float(v), 4) for v in p1]}
    return obs, piv
