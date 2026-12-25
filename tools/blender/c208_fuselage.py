"""c208 exterior: fuselage skin with window holes, frames and panes, door furniture, cargo pod. Nose: c208_cowl.py.

build(mats) -> list of objects. mats: fuse (atlas), glass, seal, tint, black, metal.
"""
import math

import numpy as np

import c208_atlas as A
import c208_lib as L
import c208_shape as S
import c208_windows as W

N_T = 44  # skin cells per half section


def stations():
    segs = [(S.FUSE_X0, 2.5, 0.06), (2.5, 4.4, 0.045), (4.4, 6.3, 0.095), (6.3, 9.2, 0.075), (9.2, 12.2, 0.12),
            (12.2, S.FUSE_X1, 0.05)]
    return np.concatenate([np.linspace(a, b, int(round((b - a) / d)) + 1)[:-1] for a, b, d in segs] + [[S.FUSE_X1]])


def skin_half(md, side, mat, holes):
    """One half of the skin (angle 0 top .. pi bottom), faces whose centre falls in a window left out; tail tip closed."""
    xs = stations()
    T = np.array([S.even_angles(x, N_T) for x in xs])
    X = np.repeat(xs[:, None], N_T + 1, 1)
    P = S.fuse_point(X, T, side)
    U = [[A.fuse_uv(x, t, side) for t in ts] for x, ts in zip(xs, T)]
    ids = [[md.vert(p) for p in row] for row in P]
    mid = 0.25 * (T[:-1, :-1] + T[1:, :-1] + T[1:, 1:] + T[:-1, 1:]) * side
    cen = np.stack([(0.5 * (X[:-1, :-1] + X[1:, :-1])).ravel(), mid.ravel()], 1)
    cut = np.zeros(len(cen), bool)
    for poly in holes:
        cut |= W.inside(poly, cen)
    cut = cut.reshape(mid.shape)
    for i in range(len(xs) - 1):
        for j in range(N_T):
            if cut[i, j]:
                continue
            c = [(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)]
            if side < 0:  # +x then +angle is counter-clockwise seen from the right: the left half turns
                c.reverse()
            md.face([ids[a][b] for a, b in c], [U[a][b] for a, b in c], mat)
    c = md.vert((xs[-1] + 0.02, 0.0, S.section(xs[-1])["zm"]))
    for j in range(N_T):
        t = [ids[-1][j], ids[-1][j + 1], c]
        md.face(t if side > 0 else t[::-1], [U[-1][j]] * 3, mat)


def windows(md, m_fuse, m_glass, m_seal, m_tint):
    for w in W.WINDOWS:
        line = W.outline(w, 0.0)
        if w["glass"]:
            W.pane(md, W.outline(w, 0.004), 0.0015, m_glass, rings=3)
            W.ring(md, line, W.outline(w, -0.025), 0.004, m_seal)
            W.ring(md, W.outline(w, 0.075), line, 0.003, m_fuse, A.fuse_param_uv)
        else:
            W.pane(md, line, 0.004, m_tint, rings=3)
            W.ring(md, W.outline(w, 0.012), line, 0.0035, m_seal)


def centre_strip(md, mat):
    """The metal strip between the two windscreen panes."""
    x = np.linspace(2.60, 3.31, 24)
    md.grid([W.skin(np.stack([np.full(3, xx), np.array((-0.018, 0.0, 0.018)) / W.WS_R], 1), 0.007) for xx in x], None, mat)


def tube(md, path, radius, mat, n=14, cap=None, squash=1.0):
    """A tube along a polyline (frames by parallel transport); cap = material of the end disc (open mouth)."""
    path = [np.array(p, float) for p in path]
    rings = []
    side = None
    for i, p in enumerate(path):
        d = path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]
        d /= np.linalg.norm(d)
        if side is None:
            up = np.array([0.0, 0.0, 1.0]) if abs(d[2]) < 0.9 else np.array([1.0, 0.0, 0.0])
            side = np.cross(d, up)
        side = side - side.dot(d) * d  # parallel transport of the frame along the path
        side /= np.linalg.norm(side)
        up2 = np.cross(side, d)
        rings.append([p + radius * (math.cos(a) * side + squash * math.sin(a) * up2)
                      for a in np.linspace(0, 2 * math.pi, n + 1)[:-1]])
    ids = [[md.vert(p) for p in r] for r in rings]
    for i in range(len(rings) - 1):
        for j in range(n):
            k = (j + 1) % n
            md.face([ids[i][j], ids[i + 1][j], ids[i + 1][k], ids[i][k]], None, mat)
    if cap is not None:
        c = md.vert(path[-1] - 0.02 * (path[-1] - path[-2]) / np.linalg.norm(path[-1] - path[-2]))
        for j in range(n):
            md.face([ids[-1][(j + 1) % n], ids[-1][j], c], None, cap)


def box(md, c, ex, ey, ez, mat):
    """A small block: centre and three half axes (right-handed)."""
    c, ax = np.asarray(c, float), [np.asarray(a, float) for a in (ex, ey, ez)]
    v = {k: md.vert(c + sum(s * a for s, a in zip(k, ax))) for k in np.ndindex(2, 2, 2) for k in [tuple(2 * q - 1 for q in k)]}
    for a in range(3):
        b, d = (a + 1) % 3, (a + 2) % 3
        for s in (-1, 1):
            q = []
            for u, w in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                k = [0, 0, 0]
                k[a], k[b], k[d] = s, u, w
                q.append(v[tuple(k)])
            md.face(q if s > 0 else q[::-1], None, mat)


def on_skin(x, z, side, off):
    """Point on the skin at (x, z) pushed out by off, and the outward normal."""
    t = float(S.theta_for_z(np.array(x), np.array(z))) * side
    p, q = (W.skin(np.array([[x, t]]), o)[0] for o in (off, off + 0.01))
    return p, (q - p) / 0.01


def door_parts(md, m_metal, m_black):
    """Handles and hinges of the crew, cargo (left) and passenger (right) doors."""
    def bar(x, z, side, half, off, mat, up=False):
        p, n = on_skin(x, z, side, off)
        a = np.array((1.0, 0, 0)) - n * n[0]
        a /= np.linalg.norm(a)
        b = np.cross(n, a)
        a, b = (b, -a) if up else (a, b)
        box(md, p, a * half[0], b * half[1], n * half[2], mat)
    for s in (-1, 1):
        bar(4.10, 1.80, s, (0.075, 0.032, 0.002), 0.002, m_black)
        bar(4.10, 1.80, s, (0.060, 0.010, 0.006), 0.010, m_metal)
        for z in (1.38, 1.78):
            bar(3.36, z, s, (0.045, 0.010, 0.008), 0.004, m_metal, up=True)
    for x, z, s in ((S.fs(328), 1.83, -1), (S.fs(290), 1.40, -1), (S.fs(327), 1.90, 1), (S.fs(327), 1.62, 1)):
        bar(x, z, s, (0.080, 0.028, 0.002), 0.002, m_black)
        bar(x, z, s, (0.065, 0.009, 0.006), 0.010, m_metal)
    for x in np.linspace(S.fs(285), S.fs(329), 5):
        bar(x, 2.40, -1, (0.05, 0.007, 0.006), 0.004, m_metal)


POD = np.array([  # x, half width, bottom z: blunt nose, straight to about FS 257, long rise to the end
    [S.POD["x0"], 0.02, 0.98], [2.67, 0.24, 0.89], [2.75, 0.40, 0.81], [2.92, 0.54, 0.735], [3.25, 0.63, 0.705], [3.90, 0.65, S.POD["z_bot"]],
    [6.40, 0.65, S.POD["z_bot"]], [7.10, 0.635, 0.735], [7.80, 0.58, 0.85], [8.53, 0.47, 1.02], [9.10, 0.29, 1.20],
    [S.POD["x1"], 0.05, 1.38]])


def pod_section(x):
    w, zb = (S._pchip(POD[:, 0], POD[:, k], x) for k in (1, 2))
    zt = np.maximum(S.section(x)["zb"] + 0.09, zb + 0.02)     # up into the belly's round corner
    return w, zb, zt - 0.45 * (zt - zb), zt


def pod_point(x, t, side):
    w, zb, zm, zt = pod_section(x)
    st, ct = np.abs(np.sin(t)), np.cos(t)
    z = np.where(ct >= 0, zm + (zt - zm) * np.abs(ct) ** (2 / 6.0), zm - (zm - zb) * np.abs(ct) ** (2 / 3.4))
    return np.stack([np.broadcast_to(x, np.shape(t)), side * w * st ** (2 / 3.0), z], -1)


def cargo_pod(md, m_fuse, m_metal):
    f = 0.5 * (1 - np.cos(np.linspace(0, math.pi, 13)))
    xs = np.concatenate([POD[0, 0] + 0.9 * (1 - np.cos(np.linspace(0, math.pi / 2, 14)))[:-1], np.linspace(3.54, 6.6, 9)[:-1],
                         np.linspace(6.6, 9.2, 18)[:-1], np.linspace(9.2, POD[-1, 0], 5)])
    ts = np.concatenate([f * math.pi / 2, math.pi / 2 + f[1:] * math.pi / 2])
    for side in (-1, 1):
        r = A.POD_RECT[side]
        pts = [[pod_point(x, t, side) for t in ts] for x in xs]
        uvs = [[A.uv(r, A.FUSE, *A.pod_st(x, t, side)) for t in ts] for x in xs]
        md.grid(pts, uvs, m_fuse, flip=side < 0)
    for a, b, _, _ in POD_DOORS:                                     # two latches on each door, all on the left
        for x in (a + 0.18 * (b - a), b - 0.18 * (b - a)):
            p = pod_point(np.array(x), np.array(1.38), -1)
            box(md, p + (0, -0.004, 0), (0.022, 0, 0), (0, 0.006, 0), (0, 0, 0.022), m_metal)


POD_DOORS = [(S.fs(a), S.fs(b), h0, h1) for a, b, h0, h1 in   # opening heights front and rear (m)
             ((121, 149, 0.37, 0.37), (156, 188, 0.39, 0.39), (225, 252, 0.37, 0.37), (261, 292, 0.34, 0.216))]


def build(mats):
    md = L.MeshData()
    holes = [W.outline(w, 0.02) for w in W.WINDOWS if w["glass"]]
    for side in (-1, 1):
        skin_half(md, side, 0, holes)
    windows(md, 0, 1, 2, 3)
    centre_strip(md, 5)
    door_parts(md, 5, 4)
    obs = [L.make_object("fuselage", md, [mats[k] for k in ("fuse", "glass", "seal", "tint", "black", "metal")], 40.0)]
    md = L.MeshData()
    cargo_pod(md, 0, 1)
    obs.append(L.make_object("cargo_pod", md, [mats["fuse"], mats["metal"]], 40.0))
    return obs
