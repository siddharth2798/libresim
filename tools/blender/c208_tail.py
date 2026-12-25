"""c208 exterior: horizontal tail with elevators and trim tabs, fin with rudder, dorsal fin, vortex generators, static wicks. Both the elevators and the rudder carry balance horns
that reach the leading edge outboard / at the top.

build(mats) -> (objects, pivots). Pivot axes as convert_c172p: elevators and tabs +X toward -y (+angle = trailing edge
up), rudder +X up its hinge (+angle = trailing edge right).
"""
import math

import numpy as np

import c208_atlas as A
import c208_lib as L
import c208_shape as S
from c208_solids import add
from c208_wing_parts import plate, wick

N = 22
TIP = 0.08         # tip caps (m)
GAP = 0.008        # chord gap at the hinge line
TAB_X = 0.885      # trim tab hinge
STAB_TC, FIN_TC = 0.12, 0.13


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
    """Loft of a symmetric section between chord fractions x0..x1 (numbers or functions of the station): closed at x1 by a
    web; a cut at x0 > 0 gets a round nose."""
    loops = []
    for s in stations:
        a, e = (v(s) if callable(v) else v for v in (x0, x1))
        b, yt = foil(tc * (1.0 if thin is None else thin(s)), a, e)
        if a > 0:
            yt = yt * np.sqrt(np.clip(1 - (1 - np.clip((b - a) / 0.05, 0, 1)) ** 2, 0, 1))
        k = 1.0 if thin is None else thin(s, True)
        b = 1.0 - (1.0 - b) * k
        up = [pt(s, b[i], yt[i]) for i in range(N - 1, -1, -1)]
        loops.append(up + [pt(s, b[i], -yt[i]) for i in range(1, N)])
    n = len(loops[0])
    ids = [[md.vert(p) for p in lp] for lp in loops]
    for i in range(len(stations) - 1):
        for j in range(n):
            j2 = (j + 1) % n
            q = [(i, j), (i + 1, j), (i + 1, j2), (i, j2)]
            q = q[::-1] if flip else q
            md.face([ids[a][b] for a, b in q], [uvf(loops[a][b], j < N - 1) for a, b in q], mat)
    if cap_ends:
        for i, sgn in ((0, -1), (len(stations) - 1, 1)):
            c = md.vert(np.mean(np.array(loops[i]), 0))
            for j in range(n):
                tri = [ids[i][j], ids[i][(j + 1) % n], c]
                md.face(tri[::-1] if (sgn > 0) != flip else tri, [uvf(loops[i][0], False)] * 3, mat)


def rounded(end, cap):
    """thin(s): thickness left on a rounded tip cap; thin(s, True): chord left (the leading edge curves back)."""
    def thin(s, chord=False):
        f = min(max(abs(s) - end, 0.0) / cap, 1.0)
        return max((1 - f * f) ** 0.5, 0.03) if not chord else 1.0 - 0.22 * f ** 2.5
    return thin


def spans(a, b, end=None, cap=0.0, step=0.22):
    v = np.linspace(a, b, max(2, int((b - a) / step) + 1))
    return list(v) + ([] if end is None else [end + cap * math.sin(q * math.pi / 2) for q in np.linspace(0, 1, 8)[1:]])


def stab(md, side, mat, x0, x1, y0, y1, tip=False):
    ys = spans(y0, y1, S.STAB_HALF if tip else None, TIP)
    surface(md, [side * y for y in ys][::side], stab_pt, STAB_TC, x0, x1, mat, lambda p, top: A.stab_uv(p[0], p[1], top, side),
            thin=rounded(S.STAB_HALF, TIP), cap_ends=True)


def rudder_cf(z):
    z0, z1 = S.FIN["root"][1], S.FIN["tip"][1]
    return S.RUDDER_CF[0] + (z - z0) / (z1 - z0) * (S.RUDDER_CF[1] - S.RUDDER_CF[0])


def fin(md, mat, x0, x1, z0, z1, tip=False):
    end = S.FIN["tip"][1]
    zs = spans(z0, z1, end if tip else None, S.FIN_TOP_Z - end)
    surface(md, zs, fin_pt, FIN_TC, x0, x1, mat, lambda p, right: A.fin_uv(p[0], p[2], 1 if right else -1), flip=True,
            thin=rounded(end, S.FIN_TOP_Z - end), cap_ends=True)


def dorsal(md, mat):
    """The long low dorsal fin: it rises in a curve from the roof to the fin's leading edge and flares into the skin."""
    x0, z1 = S.DORSAL_X, 2.98
    x1 = fin_pt(z1, 0.02, 0.0)[0]
    u = np.linspace(0, 1, 22)
    for side in (-1, 1):
        rows, uvs = [], []
        for f in u:
            x = x0 + f * (x1 - x0)
            base = float(S.section(x)["zt"])
            h = 0.012 + (z1 - base - 0.012) * f ** 1.9
            v = np.linspace(0, 1, 9)
            half = 0.010 + 0.042 * f
            y = half * np.sqrt(np.clip(1 - v ** 6, 0, 1)) + 0.05 * min(f * 5, 1) * (1 - v) ** 4
            z = base - 0.02 + (h + 0.02) * v
            rows.append([(x, side * a, b) for a, b in zip(y, z)])
            uvs.append([A.fin_uv(x, b, side) for b in z])
        md.grid(rows, uvs, mat, flip=side > 0)


def vortex_generators(md, mat):
    """18 on each half, on the upper side just ahead of the elevator."""
    for s in (-1, 1):
        for k, y in enumerate(np.linspace(0.32, 2.84, 18)):
            xc = 1 - S.ELEV_CF - 0.07
            _, t = foil(STAB_TC, xc, xc + 0.01)
            plate(md, np.array(stab_pt(s * y, xc, t[0])), np.array((0.05, 0, 1.0)), 0.035, 0.014, mat, yaw=0.3 * (-1) ** k)


def elevator(md, s, mat, m_black):
    """Elevator with the horn at its tip and the notch the trim tab sits in."""
    nose, t0, t1 = 1.0 - S.ELEV_CF + GAP, *S.TAB_Y
    for a, b, end in ((0.14, t0 - 0.004, 1.0), (t0 - 0.004, t1 + 0.004, TAB_X - 0.006), (t1 + 0.004, S.STAB_HORN_Y, 1.0)):
        stab(md, s, mat, nose, end, a, b)
    stab(md, s, mat, 0.0, 1.0, S.STAB_HORN_Y + 0.002, S.STAB_HALF, tip=True)
    for y in (1.905, 2.36, 2.745, 3.04):
        add(md, wick(np.array(stab_pt(s * y, 0.995, 0.0)), (1, 0, 0)), m_black)


def build(mats):
    obs, piv = [], {}
    hinge = 1.0 - S.ELEV_CF
    md = L.MeshData()
    for s in (-1, 1):
        stab(md, s, 0, 0.0, hinge, 0.0, S.STAB_HORN_Y - 0.004)
    fin(md, 0, 0.0, lambda z: 1.0 - rudder_cf(z), 2.36, S.FIN_HORN_Z - 0.006)
    dorsal(md, 0)
    vortex_generators(md, 1)
    obs.append(L.make_object("tail", md, [mats["tail"], mats["black"]], 35.0))
    for s, sn in ((-1, "L"), (1, "R")):
        md = L.MeshData()
        elevator(md, s, 0, 1)
        el = L.make_object("elevator_" + sn, md, [mats["tail"], mats["black"]], 35.0)
        a, b = stab_pt(s * 0.14, hinge + 0.03, 0.0), stab_pt(s * S.STAB_HALF, hinge + 0.03, 0.0)
        p1, p2 = (a, b) if s < 0 else (b, a)  # +X toward -y on both sides
        e = L.empty("pivot_elevator_" + sn, p1, p2)
        L.reparent([el], e)
        piv["elevator_" + sn] = {"p1": p1, "p2": p2}
        md = L.MeshData()
        stab(md, s, 0, TAB_X, 1.0, *S.TAB_Y)
        tab = L.make_object("trim_tab_" + sn, md, [mats["tail"]], 35.0)
        ta, tb = (stab_pt(s * y, TAB_X + 0.01, 0.0) for y in S.TAB_Y)
        p1, p2 = (ta, tb) if s < 0 else (tb, ta)
        et = L.empty("pivot_trim_" + sn, p1, p2, parent=e)
        L.reparent([tab], et)
        piv["trim_" + sn] = {"p1": p1, "p2": p2, "parent": "elevator_" + sn}
    md = L.MeshData()
    fin(md, 0, lambda z: 1.0 - rudder_cf(z) + GAP, 1.0, S.RUDDER_Z0, S.FIN_HORN_Z)
    fin(md, 0, 0.0, 1.0, S.FIN_HORN_Z + 0.002, S.FIN["tip"][1], tip=True)
    for z in (2.60, 2.80, 4.02, 4.30, 4.55):
        add(md, wick(np.array(fin_pt(z, 0.995, 0.0)), (1, 0, 0)), 1)
    ru = L.make_object("rudder", md, [mats["tail"], mats["black"]], 35.0)
    r0, r1 = (fin_pt(z, 1.0 - rudder_cf(z) + 0.03, 0.0) for z in (S.RUDDER_Z0, S.FIN_HORN_Z))
    er = L.empty("pivot_rudder", r0, r1)
    L.reparent([ru], er)
    piv["rudder"] = {"p1": list(r0), "p2": list(r1)}
    for v in piv.values():
        v["p1"] = [round(float(c), 4) for c in v["p1"]]
        v["p2"] = [round(float(c), 4) for c in v["p2"]]
    return obs, piv
