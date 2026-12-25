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

X0, X1 = 3.00, 9.54      # room from the firewall side of the footwell to the aft bulkhead
INSET = 0.035
FLOOR_Z = 1.06


def shell(md, mat, mat_trim, mat_bulk):
    """mat_bulk: the front bulkhead (the dark footwell behind the panel and pedals)."""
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
                md.face(tri[::-1] if (facing > 0) == (side > 0) else tri, None, mat_bulk if facing > 0 else mat_trim)
    for w in W.WINDOWS:
        W.ring(md, W.outline(w, -0.015), W.outline(w, 0.05), -0.004, mat_trim, inset=INSET)


def floor(md, mat):
    rows = []
    for x in np.arange(X0, X1 + 1e-6, 0.31):
        t = S.theta_for_z(np.array(x), np.array(FLOOR_Z + 0.02))
        w = float(S.fuse_point(np.array(x), t, 1.0, INSET)[1])
        z = max(FLOOR_Z, float(S.section(x)["zb"]) + INSET + 0.02)  # the floor climbs with the belly at the back
        rows.append([(x, -w, z), (x, w, z)])
    md.grid(rows, None, mat)


def crew_trim(md, TR, LE, MT):
    """Crew door linings: armrest, map pocket, door handle; sun visors flat on the headliner; kick panels by the
    pedals (cream trim, black leather and vinyl)."""
    for s in (-1, 1):
        def wall(x, z, off):
            t = S.theta_for_z(np.array(x), np.array(z))
            return float(S.fuse_point(np.array(x), t, 1.0, INSET + off)[1]) * s
        T.roundbox(md, (4.30, wall(4.30, 1.74, 0.04), 1.74), (0.62, 0.07, 0.055), 0.025, LE)      # armrest
        T.roundbox(md, (4.30, wall(4.30, 1.40, 0.02), 1.40), (0.56, 0.035, 0.16), 0.012, LE)      # map pocket
        T.roundbox(md, (4.30, wall(4.30, 1.58, 0.008), 1.58), (0.74, 0.016, 0.30), 0.008, TR)     # door lining
        h = np.array((3.93, wall(3.93, 1.82, 0.025), 1.82))
        T.roundbox(md, h, (0.10, 0.016, 0.022), 0.008, MT)                                         # door handle
        T.roundbox(md, h + (0.04, -s * 0.004, 0), (0.035, 0.02, 0.03), 0.008, MT)
        visor(md, s, TR, MT)
        T.roundbox(md, (3.30, wall(3.3, 1.25, 0.02), 1.25), (0.40, 0.03, 0.30), 0.01, LE)         # kick panel


def _roof(x, y, off):
    t = S.theta_for_y(np.array(x), np.array(abs(y)))
    p = S.fuse_point(np.array(x), t, 1.0, INSET + off)
    return np.array((x, np.sign(y) * float(p[1]), float(p[2])))


def visor(md, s, TR, MT):
    """A large sun visor folded flat against the headliner beside the overhead console, hinged at its front edge."""
    x0, x1, y0, y1 = 3.76, 3.98, 0.445, 0.75
    c = _roof((x0 + x1) / 2, s * (y0 + y1) / 2, 0.012)
    ex = _roof(x1, s * (y0 + y1) / 2, 0.012) - _roof(x0, s * (y0 + y1) / 2, 0.012)
    ey = _roof((x0 + x1) / 2, s * y1, 0.012) - _roof((x0 + x1) / 2, s * y0, 0.012)
    ex, ey = ex / np.linalg.norm(ex), ey / np.linalg.norm(ey)
    ey = ey - ex * float(ex @ ey)
    ey /= np.linalg.norm(ey)
    T.roundbox(md, c, (x1 - x0, y1 - y0, 0.012), 0.005, TR, ex=ex, ey=ey, ez=np.cross(ex, ey))
    a, b = _roof(x0 - 0.008, s * (y0 + 0.01), 0.008), _roof(x0 - 0.008, s * (y1 - 0.01), 0.008)
    P.box(md, (a + b) / 2, (0.01, float(np.linalg.norm(b - a)), 0.01), MT, ex=(1, 0, 0), ey=(b - a) / np.linalg.norm(b - a),
          ez=np.cross((1, 0, 0), (b - a) / np.linalg.norm(b - a)))


def build(m):
    md = L.MeshData()
    shell(md, 0, 1, 2)
    crew_trim(md, 1, 2, 3)
    obs = [L.make_object("cabin_shell", md, [m["wall"], m["trim"], m["seat"], m["metal"]], 40.0)]
    md = L.MeshData()
    floor(md, 0)
    obs.append(L.make_object("cabin_floor", md, [m["carpet"]], 40.0))
    return obs + c208_seats.build(m)
