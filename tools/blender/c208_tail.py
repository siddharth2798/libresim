"""c208 exterior: horizontal tail with elevators and trim tabs, fin with rudder, dorsal fillet, two ventral fins.

build(mats) -> (objects, pivots). Pivot axes as convert_c172p: elevators and tabs +X toward -y (+angle = trailing edge
up), rudder +X up its hinge (+angle = trailing edge right).
"""
import math

import numpy as np

import c208_atlas as A
import c208_lib as L
import c208_shape as S

N = 14


def foil(tc, x0=0.0, x1=1.0):
    """Symmetric section points: x/c from x0 to x1 (cosine spaced) and half thickness z/c."""
    b = x0 + (x1 - x0) * 0.5 * (1 - np.cos(np.linspace(0, math.pi, N)))
    yt = 5 * tc * (0.2969 * np.sqrt(b) - 0.126 * b - 0.3516 * b ** 2 + 0.2843 * b ** 3 - 0.1036 * b ** 4)
    return b, yt


def stab_pt(y, xc, zc):
    f = min(abs(y) / S.STAB_HALF, 1.0)
    le = S.STAB_ROOT[0] + f * (S.STAB_TIP[0] - S.STAB_ROOT[0])
    c = S.STAB_ROOT[1] + f * (S.STAB_TIP[1] - S.STAB_ROOT[1])
    return (le + xc * c, y, S.STAB_Z + zc * c)


def fin_pt(z, xc, yc):
    (x0, z0, c0), (x1, z1, c1) = S.FIN["root"], S.FIN["tip"]
    f = (z - z0) / (z1 - z0)
    le, c = x0 + f * (x1 - x0), c0 + f * (c1 - c0)
    return (le + xc * c, yc * c, z)


def surface(md, stations, pt, tc, x0, x1, mat, uvf, flip=False, thin=None, cap_ends=False):
    """Loft of a symmetric section between chord fractions x0..x1 (closed at x1 by a web, open at x0 if x0 > 0)."""
    loops = []
    for s in stations:
        k = 1.0 if thin is None else thin(s)
        b, yt = foil(tc * k, x0, x1)
        up = [pt(s, b[i], yt[i]) for i in range(N - 1, -1, -1)]
        lo = [pt(s, b[i], -yt[i]) for i in range(1 if x0 == 0 else 0, N)]
        loops.append(up + lo)
    n = len(loops[0])
    ids = [[md.vert(p) for p in lp] for lp in loops]
    nu = N
    for i in range(len(stations) - 1):
        for j in range(n):
            j2 = (j + 1) % n
            top = j < nu - 1
            q = [(i, j), (i + 1, j), (i + 1, j2), (i, j2)]
            f = [ids[a][b] for a, b in q]
            u = [uvf(loops[a][b], top) for a, b in q]
            md.face(f[::-1] if flip else f, u[::-1] if flip else u, mat)
    if cap_ends:
        for i, sgn in ((0, -1), (len(stations) - 1, 1)):
            c = md.vert(np.mean(np.array(loops[i]), 0))
            for j in range(n):
                tri = [ids[i][j], ids[i][(j + 1) % n], c]
                md.face(tri[::-1] if (sgn > 0) != flip else tri, [uvf(loops[i][0], False)] * 3, mat)


def stab(md, side, mat, x0, x1, y0, y1, tip=False):
    ys = list(np.linspace(y0, y1, max(2, int((y1 - y0) / 0.2) + 1)))
    if tip:
        ys += [S.STAB_HALF + 0.08 * math.sin(v * math.pi / 2) for v in np.linspace(0.25, 1, 4)]
    ys = [side * y for y in ys][::(1 if side > 0 else -1)]

    def thin(y):
        f = min(max(abs(y) - S.STAB_HALF, 0.0) / 0.08, 1.0)
        return max((1 - f * f) ** 0.35, 0.03)

    def uvf(p, top):
        return A.stab_uv(p[0], p[1], top)
    surface(md, ys, stab_pt, 0.12, x0, x1, mat, uvf, thin=thin, cap_ends=x0 > 0 or x1 < 1)


def fin(md, mat, x0, x1, z0, z1, tip=False):
    zs = list(np.linspace(z0, z1, max(2, int((z1 - z0) / 0.2) + 1)))
    if tip:
        zs += [S.FIN["tip"][1] + (S.FIN_TOP_Z - S.FIN["tip"][1]) * math.sin(v * math.pi / 2) for v in np.linspace(0.25, 1, 4)]

    def thin(z):
        f = min(max(z - S.FIN["tip"][1], 0.0) / (S.FIN_TOP_Z - S.FIN["tip"][1]), 1.0)
        return max((1 - f * f) ** 0.35, 0.03)

    def uvf(p, right):
        return A.fin_uv(p[0], p[2], 1 if right else -1)
    surface(md, zs, fin_pt, 0.13, x0, x1, mat, uvf, flip=True, thin=thin, cap_ends=x0 > 0 or x1 < 1)


def dorsal(md, mat):
    a = (9.35, 2.56)
    b = (fin_pt(2.42, 0, 0)[0] + 0.15, 2.42)
    c = (fin_pt(3.05, 0, 0)[0] + 0.05, 3.05)
    vs = {}
    for k, (x, z), t in (("a", a, 0.012), ("b", b, 0.07), ("c", c, 0.03)):
        for s in (-1, 1):
            vs[(k, s)] = md.vert((x, s * t, z))
    def uv(k, s):
        x, z = {"a": a, "b": b, "c": c}[k]
        return A.fin_uv(x, z, s)
    md.face([vs[("c", 1)], vs[("b", 1)], vs[("a", 1)]], [uv("c", 1), uv("b", 1), uv("a", 1)], mat)
    md.face([vs[("a", -1)], vs[("b", -1)], vs[("c", -1)]], [uv("a", -1), uv("b", -1), uv("c", -1)], mat)
    md.face([vs[("c", -1)], vs[("c", 1)], vs[("a", 1)], vs[("a", -1)]], [uv("c", -1), uv("c", 1), uv("a", 1), uv("a", -1)], mat)


def ventral(md, mat):
    """Two ventral fins under the tail cone, canted out 35 degrees."""
    for s in (-1, 1):
        root = [(11.05, 0.18, 1.98), (12.35, 0.10, 2.19)]
        tip_d = np.array((0.0, s * math.sin(math.radians(35)), -math.cos(math.radians(35))))
        p_root0, p_root1 = (np.array((x, s * y, z)) for x, y, z in root)
        p_tip0 = np.array((11.75, s * 0.18, 1.98)) + tip_d * 0.30
        p_tip1 = np.array((12.42, s * 0.10, 2.19)) + tip_d * 0.18
        quad = [p_root0, p_root1, p_tip1, p_tip0]
        th = np.array((0.0, math.cos(math.radians(35)), math.sin(math.radians(35)))) * np.array((1, s, 1)) * 0.012
        outer = [md.vert(p + th) for p in quad]
        inner = [md.vert(p - th) for p in quad]
        uo = [A.vent_uv(p[0], p[2], s) for p in quad]
        md.face(outer[::-1] if s < 0 else outer, uo[::-1] if s < 0 else uo, mat)
        md.face(inner if s < 0 else inner[::-1], uo if s < 0 else uo[::-1], mat)
        for i in range(4):
            j = (i + 1) % 4
            q = [outer[i], outer[j], inner[j], inner[i]]
            md.face(q[::-1] if s > 0 else q, [uo[i], uo[j], uo[j], uo[i]], mat)


def build(mats):
    obs, piv = [], {}
    hinge = 1.0 - S.ELEV_CF
    md = L.MeshData()
    for s in (-1, 1):
        stab(md, s, 0, 0.0, hinge, 0.0, S.STAB_HALF, tip=True)
    fin(md, 0, 0.0, 1.0 - S.RUDDER_CF, 2.28, S.FIN["tip"][1], tip=True)
    dorsal(md, 0)
    ventral(md, 0)
    obs.append(L.make_object("tail", md, [mats["tail"]], 35.0))
    for s, sn in ((-1, "L"), (1, "R")):
        md = L.MeshData()
        stab(md, s, 0, hinge + 0.01, 1.0, 0.14, S.STAB_HALF, tip=True)
        el = L.make_object("elevator_" + sn, md, [mats["tail"]], 35.0)
        a, b = stab_pt(s * 0.14, hinge + 0.03, 0.0), stab_pt(s * S.STAB_HALF, hinge + 0.03, 0.0)
        p1, p2 = (a, b) if s < 0 else (b, a)  # +X toward -y on both sides
        e = L.empty("pivot_elevator_" + sn, p1, p2)
        L.reparent([el], e)
        piv["elevator_" + sn] = {"p1": p1, "p2": p2}
        md = L.MeshData()
        stab(md, s, 0, 0.90, 1.0, 0.32, 1.22)
        tab = L.make_object("trim_tab_" + sn, md, [mats["tail"]], 35.0)
        ta, tb = stab_pt(s * 0.32, 0.905, 0.0), stab_pt(s * 1.22, 0.905, 0.0)
        p1, p2 = (ta, tb) if s < 0 else (tb, ta)
        et = L.empty("pivot_trim_" + sn, p1, p2, parent=e)
        L.reparent([tab], et)
        piv["trim_" + sn] = {"p1": p1, "p2": p2, "parent": "elevator_" + sn}
    md = L.MeshData()
    fin(md, 0, 1.0 - S.RUDDER_CF + 0.01, 1.0, S.RUDDER_Z0, S.FIN["tip"][1], tip=True)
    ru = L.make_object("rudder", md, [mats["tail"]], 35.0)
    r0, r1 = fin_pt(S.RUDDER_Z0, 1.0 - S.RUDDER_CF + 0.03, 0.0), fin_pt(S.FIN["tip"][1], 1.0 - S.RUDDER_CF + 0.03, 0.0)
    er = L.empty("pivot_rudder", r0, r1)
    L.reparent([ru], er)
    piv["rudder"] = {"p1": list(r0), "p2": list(r1)}
    for v in piv.values():
        v["p1"] = [round(float(c), 4) for c in v["p1"]]
        v["p2"] = [round(float(c), 4) for c in v["p2"]]
    return obs, piv
