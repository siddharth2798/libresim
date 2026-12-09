"""c208 exterior: fuselage skin and long PT6 cowl (window holes, frames, panes), chin inlet, exhaust stacks, cargo pod.

build(mats) -> list of objects. mats: fuse (atlas), glass, seal, tint, exhaust, black.
"""
import math

import numpy as np

import c208_atlas as A
import c208_lib as L
import c208_shape as S
import c208_windows as W

N_T = 32  # angle segments per half


def stations():
    segs = [(S.FUSE_X0, 1.6, 0.045), (1.6, 3.0, 0.07), (3.0, 8.4, 0.06), (8.4, S.FUSE_X1, 0.09)]
    xs = [np.arange(a, b, d) for a, b, d in segs]
    return np.unique(np.round(np.concatenate(xs + [[S.FUSE_X1]]), 4))


def _hole_polys():
    return [W.outline(w, 0.025) for w in W.WINDOWS if w["glass"]]


def skin_half(md, side, mat, holes, inset=0.0, flip=False, uv=True):
    """One half of the skin (angle 0 top .. pi bottom), faces whose centre falls in a hole left out."""
    xs = stations()
    ts = np.linspace(0.0, math.pi, N_T + 1)
    X, T = np.meshgrid(xs, ts, indexing="ij")
    P = S.fuse_point(X, T, side, inset)
    ids = [[md.vert(P[i, j]) for j in range(len(ts))] for i in range(len(xs))]
    cx = 0.25 * (X[:-1, :-1] + X[1:, :-1] + X[1:, 1:] + X[:-1, 1:])
    ct = 0.25 * (T[:-1, :-1] + T[1:, :-1] + T[1:, 1:] + T[:-1, 1:]) * side
    cen = np.stack([cx.ravel(), ct.ravel()], 1)
    cut = np.zeros(len(cen), bool)
    for poly in holes:
        cut |= W.inside(poly, cen)
    cut = cut.reshape(cx.shape)
    for i in range(len(xs) - 1):
        for j in range(len(ts) - 1):
            if cut[i, j]:
                continue
            q = [ids[i][j], ids[i + 1][j], ids[i + 1][j + 1], ids[i][j + 1]]
            u = [A.fuse_uv(X[a, b], T[a, b], side) for a, b in ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1))] if uv else None
            if (side < 0) != flip:  # +x then +angle is counter-clockwise seen from the right: the left half turns
                q.reverse()
                u = None if u is None else u[::-1]
            md.face(q, u, mat)
    # end caps: nose disc (behind the spinner) and the tail cone tip
    for k, x in ((0, xs[0]), (len(xs) - 1, xs[-1])):
        c = md.vert(S.fuse_point(np.array(x), np.array(math.pi / 2), 0.0, inset) * np.array([1, 0, 1]))
        uc = A.fuse_uv(x, math.pi / 2, side)
        for j in range(len(ts) - 1):
            tri = [ids[k][j], ids[k][j + 1], c]
            u = [A.fuse_uv(x, ts[j], side), A.fuse_uv(x, ts[j + 1], side), uc]
            if (k == 0) == ((side < 0) != flip):
                tri.reverse()
                u = u[::-1]
            md.face(tri, u, mat)


def windows(md, m_fuse, m_glass, m_seal, m_tint):
    for w in W.WINDOWS:
        line = W.outline(w, 0.0)
        if w["glass"]:
            W.pane(md, W.outline(w, 0.004), 0.0015, m_glass, rings=3)
            W.ring(md, line, W.outline(w, -0.025), 0.004, m_seal)
            W.ring(md, W.outline(w, 0.085), line, 0.003, m_fuse, A.fuse_param_uv)
        else:
            W.pane(md, line, 0.004, m_tint, rings=3)
            W.ring(md, W.outline(w, 0.012), line, 0.0035, m_seal)


def chin_inlet(md, m_black, m_fuse):
    """The engine air inlet under the spinner: a dark mouth with a lip, facing forward."""
    x, zc, hw, hh = 0.70, 1.475, 0.17, 0.075
    a = np.linspace(0, 2 * math.pi, 25)[:-1]
    ids = [md.vert((x, hw * math.cos(t), zc + hh * math.sin(t))) for t in a]
    c = md.vert((x + 0.004, 0.0, zc))
    for i in range(len(ids)):
        md.face([ids[(i + 1) % len(ids)], ids[i], c], None, m_black)  # the dark mouth, facing forward
    ii = [md.vert((x - 0.006, hw * 1.04 * math.cos(t), zc + hh * 1.06 * math.sin(t))) for t in a]
    io = [md.vert((x + 0.06, hw * 1.32 * math.cos(t), zc + hh * 1.5 * math.sin(t))) for t in a]
    for i in range(len(a)):
        j = (i + 1) % len(a)
        md.face([ii[j], io[j], io[i], ii[i]], None, m_black)  # lip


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


def exhausts(md, m_ex, m_black):
    """The two PT6 stacks just behind the propeller, curving out, aft and a little up (side +-1)."""
    for s in (-1, 1):
        path = [(1.22, s * 0.36, 1.80), (1.27, s * 0.47, 1.82), (1.34, s * 0.56, 1.86), (1.45, s * 0.63, 1.90), (1.58, s * 0.67, 1.94)]
        tube(md, path, 0.085, m_ex, cap=m_black, squash=0.85)


def pod_section(x):
    tab = np.array([[2.80, 0.05, 0.04], [3.00, 0.40, 0.30], [3.30, 0.56, 0.42], [3.80, 0.62, 0.47],
                    [7.40, 0.62, 0.47], [8.10, 0.52, 0.37], [8.55, 0.30, 0.16], [8.72, 0.08, 0.04]])
    w = S._pchip(tab[:, 0], tab[:, 1], x)
    d = S._pchip(tab[:, 0], tab[:, 2], x)
    zt = S.section(x)["zb"] + 0.03
    return w, zt - d, zt - 0.42 * d, zt


def pod_point(x, t, side):
    w, zb, zm, zt = pod_section(x)
    st, ct = np.sin(t), np.cos(t)
    z = np.where(ct >= 0, zm + (zt - zm) * np.abs(ct) ** (2 / 2.2), zm - (zm - zb) * np.abs(ct) ** (2 / 3.4))
    return np.stack([np.broadcast_to(x, np.shape(t)), side * w * np.abs(st) ** (2 / 3.0), z], -1)


def cargo_pod(md, mat):
    xs = np.concatenate([np.linspace(2.80, 3.40, 10), np.linspace(3.5, 7.4, 14), np.linspace(7.55, 8.72, 10)])
    ts = np.linspace(0.0, math.pi, 21)
    for side in (-1, 1):
        r = A.POD_RECT[side]
        pts = [[pod_point(x, t, side) for t in ts] for x in xs]
        uvs = [[A.uv(r, A.FUSE, *A.pod_st(x, t, side)) for t in ts] for x in xs]
        ids = md.grid(pts, uvs, mat, flip=side < 0)
        for k, x in ((0, xs[0]), (len(xs) - 1, xs[-1])):
            _, _, zm, _ = pod_section(x)
            c = md.vert((x, 0.0, zm))
            for j in range(len(ts) - 1):
                tri = [ids[k][j], ids[k][j + 1], c]
                if (k == 0) == (side < 0):
                    tri.reverse()
                md.face(tri, None, mat)


def build(mats):
    md = L.MeshData()
    holes = _hole_polys()
    for side in (-1, 1):
        skin_half(md, side, 0, holes)
    windows(md, 0, 1, 2, 3)
    chin_inlet(md, 4, 0)
    obs = [L.make_object("fuselage", md, [mats["fuse"], mats["glass"], mats["seal"], mats["tint"], mats["black"]], 40.0)]
    md = L.MeshData()
    cargo_pod(md, 0)
    obs.append(L.make_object("cargo_pod", md, [mats["fuse"]], 40.0))
    md = L.MeshData()
    exhausts(md, 0, 1)
    obs.append(L.make_object("exhaust_stacks", md, [mats["exhaust"], mats["black"]], 50.0))
    return obs
