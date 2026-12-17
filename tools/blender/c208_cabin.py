"""c208 cockpit and cabin room: inner skin (inside the exterior skin, faces inward, holes at every window with trim
rings), floor, front and rear bulkheads, crew trim (armrests, door linings and handles, map pockets, sun visors, kick
panels); the seats come from c208_seats.py.

build(mats) -> objects.
"""
import math

import numpy as np

import c208_lib as L
import c208_panel as P
import c208_seats
import c208_shape as S
import c208_text as T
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


def crew_trim(md, TR, LE, MT):
    """Crew door linings: armrest, map pocket, door handle; sun visors under the roof; kick panels by the pedals."""
    for s in (-1, 1):
        def wall(x, z, off):
            t = S.theta_for_z(np.array(x), np.array(z))
            return float(S.fuse_point(np.array(x), t, 1.0, INSET + off)[1]) * s
        T.roundbox(md, (4.30, wall(4.30, 1.74, 0.04), 1.74), (0.62, 0.07, 0.055), 0.025, LE)      # armrest
        T.roundbox(md, (4.30, wall(4.30, 1.40, 0.02), 1.40), (0.56, 0.035, 0.16), 0.012, TR)      # map pocket
        T.roundbox(md, (4.30, wall(4.30, 1.58, 0.008), 1.58), (0.74, 0.016, 0.30), 0.008, TR)     # door lining
        h = np.array((3.93, wall(3.93, 1.82, 0.025), 1.82))
        T.roundbox(md, h, (0.10, 0.016, 0.022), 0.008, MT)                                         # door handle
        T.roundbox(md, h + (0.04, -s * 0.004, 0), (0.035, 0.02, 0.03), 0.008, MT)
        T.roundbox(md, (3.80, s * 0.40, 2.545), (0.17, 0.32, 0.008), 0.004, TR)                   # sun visor
        P.box(md, (3.72, s * 0.40, 2.556), (0.012, 0.30, 0.012), MT)
        T.roundbox(md, (3.30, wall(3.3, 1.25, 0.02), 1.25), (0.40, 0.03, 0.30), 0.01, TR)         # kick panel


def build(m):
    md = L.MeshData()
    shell(md, 0, 1)
    crew_trim(md, 1, 2, 3)
    obs = [L.make_object("cabin_shell", md, [m["wall"], m["trim"], m["seat"], m["metal"]], 40.0)]
    md = L.MeshData()
    floor(md, 0)
    obs.append(L.make_object("cabin_floor", md, [m["carpet"]], 40.0))
    return obs + c208_seats.build(m)
