"""c208 cockpit and cabin room: inner skin (inside the exterior skin, faces inward, holes at every window with trim
rings), floor, front and rear bulkheads, crew seats and four rows of cabin seats.

build(mats) -> objects.
"""
import math

import numpy as np

import c208_lib as L
import c208_panel as P
import c208_shape as S
import c208_windows as W

X0, X1 = 3.00, 9.20      # room from the firewall side of the footwell to the aft bulkhead
INSET = 0.035
FLOOR_Z = 1.06


def shell(md, mat, mat_trim):
    xs = np.unique(np.round(np.concatenate([np.arange(X0, X1, 0.05), [X1]]), 4))
    ts = np.linspace(0.0, math.pi, 37)
    holes = [W.outline(w, 0.02) for w in W.WINDOWS]
    for side in (-1, 1):
        X, T = np.meshgrid(xs, ts, indexing="ij")
        Pt = S.fuse_point(X, T, side, INSET)
        ids = [[md.vert(Pt[i, j]) for j in range(len(ts))] for i in range(len(xs))]
        cen = np.stack([(0.5 * (X[:-1, :-1] + X[1:, 1:])).ravel(), (0.5 * (T[:-1, :-1] + T[1:, 1:]) * side).ravel()], 1)
        cut = np.zeros(len(cen), bool)
        for poly in holes:
            cut |= W.inside(poly, cen)
        cut = cut.reshape(len(xs) - 1, len(ts) - 1)
        for i in range(len(xs) - 1):
            for j in range(len(ts) - 1):
                if cut[i, j]:
                    continue
                q = [ids[i][j], ids[i + 1][j], ids[i + 1][j + 1], ids[i][j + 1]]
                md.face(q if side < 0 else q[::-1], None, mat)               # inward (the exterior's turned round)
        for k, x, facing in ((0, X0, 1), (len(xs) - 1, X1, -1)):              # bulkheads
            c = md.vert((x, 0.0, S.section(x)["zm"]))
            for j in range(len(ts) - 1):
                tri = [ids[k][j], ids[k][j + 1], c]
                md.face(tri[::-1] if (facing > 0) == (side > 0) else tri, None, mat_trim)
    for w in W.WINDOWS:
        W.ring(md, W.outline(w, -0.015), W.outline(w, 0.05), -0.004, mat_trim, inset=INSET)


def floor(md, mat):
    rows = []
    for x in np.arange(X0, X1 + 1e-6, 0.31):
        t = S.theta_for_z(np.array(x), np.array(FLOOR_Z + 0.02))
        w = float(S.fuse_point(np.array(x), t, 1.0, INSET)[1])
        rows.append([(x, -w, FLOOR_Z), (x, w, FLOOR_Z)])
    md.grid(rows, None, mat)


def seat(md, x_back, y, mat, mat_frame, w=0.46):
    """Cushion, reclined back and headrest; x_back = the back's foot."""
    P.box(md, (x_back - 0.23, y, 1.44), (0.46, w, 0.10), mat)
    rec = math.radians(12)
    ex, ez = (math.cos(rec), 0, math.sin(rec)), (-math.sin(rec), 0, math.cos(rec))
    P.box(md, (x_back + 0.06, y, 1.80), (0.10, w, 0.66), mat, ex=ex, ez=ez)
    P.box(md, (x_back + 0.14, y, 2.21), (0.09, w * 0.6, 0.17), mat, ex=ex, ez=ez)
    for dy in (-0.4 * w, 0.4 * w):
        P.box(md, (x_back - 0.2, y + dy, 1.22), (0.04, 0.03, 0.34), mat_frame)


def build(m):
    md = L.MeshData()
    shell(md, 0, 1)
    obs = [L.make_object("cabin_shell", md, [m["wall"], m["trim"]], 40.0)]
    md = L.MeshData()
    floor(md, 0)
    obs.append(L.make_object("cabin_floor", md, [m["carpet"]], 40.0))
    md = L.MeshData()
    for y in (-0.43, 0.43):
        seat(md, 4.50, y, 0, 1)
    for x in (5.55, 6.35, 7.15, 7.95):
        for y in (-0.42, 0.42):
            seat(md, x, y, 0, 1, w=0.44)
    obs.append(L.make_object("seats", md, [m["seat"], m["metal"]], 40.0))
    return obs
