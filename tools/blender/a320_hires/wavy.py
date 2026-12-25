"""Slight waviness of the fuselage skin between frames, in the vertex normals only (the clearcoat reflects with them).

Skin panels of a riveted fuselage are never quite flat: each bay between two frames bulges a few tenths of a millimetre.
Frames lie midway between the cabin windows (0.533 m pitch beyond them). Positions stay as they are.
"""
import numpy as np

import fairing
import parts
import tess
from patch import Patch

PITCH = .533
BULGE = .0003      # mean height of the bulge between frames, m; each bay differs by +-35 %
CELL = .92         # around the body the bulge varies over about five stringer bays (a single 0.18 m bay is too fine for vertices)
FINE = .25         # faces shorter than this along the body carry the bulge as they are
AXIS_Z = .10
X0, X1 = -14.9, 14.0


def frames():
    x = np.array(parts.WIN_X)
    m = (x[1:] + x[:-1]) / 2
    a = np.arange(m[0] - PITCH, X0 - 1, -PITCH)[::-1]
    return np.r_[a, m, np.arange(m[-1] + PITCH, X1 + 1, PITCH)]


def step(v, a, b):
    t = np.clip((v - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def weight(P, n):
    """1 on the plain barrel, 0 on the nose, tail cone, fairing, window surrounds and everything that stands off the skin."""
    r = P - np.array([0, 0, AXIS_Z])
    r[:, 0] = 0
    d = np.linalg.norm(r, axis=1)
    w = step(P[:, 0], X0, X0 + 1.2) * (1 - step(P[:, 0], X1 - 1.5, X1)) * (d < 2.45) * step((n * r).sum(1) / np.maximum(d, 1e-9), .93, .97)
    w[fairing.inside(P, .10)] = 0
    for x in parts.WIN_X:
        e = np.hypot((P[:, 0] - x) / (parts.WIN_W / 2), (P[:, 2] - parts.WIN_Z) / (parts.WIN_H / 2))
        w *= np.where(np.abs(P[:, 1]) > 1.5, step(e, 1.25, 1.75), 1)
    return w


def slope(P):
    """Height gradient (along x, around the body) of the bulges at P."""
    f = frames()
    b = np.clip(np.searchsorted(f, P[:, 0]) - 1, 0, len(f) - 2)
    L = f[b + 1] - f[b]
    u = np.clip((P[:, 0] - f[b]) / L, 0, 1)
    rng = np.random.default_rng(320)
    amp, ph = BULGE * rng.uniform(.65, 1.35, len(f)), rng.uniform(0, 2 * np.pi, (len(f), 2))
    s = np.arctan2(P[:, 1], P[:, 2] - AXIS_Z) * 1.975
    k = 2 * np.pi / (2 * np.pi * 1.975 / round(2 * np.pi * 1.975 / CELL))     # whole waves round the body
    g = 1 + .35 * np.sin(k * s + ph[b, 0]) + .2 * np.sin(2 * k * s + ph[b, 1])
    dg = .35 * k * np.cos(k * s + ph[b, 0]) + .4 * k * np.cos(2 * k * s + ph[b, 1])
    h = (1 - np.cos(2 * np.pi * u)) / 2
    return amp[b] * g * np.pi / L * np.sin(2 * np.pi * u), amp[b] * h * dg


def slice_bays(m, N):
    """Cut the barrel's faces at the thirds of every bay: flat at the frame, then sloping up, then down."""
    f = frames()
    c = m.P[m.F]
    mid = c.mean(1)
    r = mid - np.array([0, 0, AXIS_Z])
    r[:, 0] = 0
    d = np.linalg.norm(r, axis=1)
    out = np.einsum("ij,ij->i", tess.face_normals(m), r) / np.maximum(d, 1e-9)
    near = (m.M == 0) & (d > 1.2) & (d < 2.3) & (out > .85) & (c[:, :, 0].max(1) > X0) & (c[:, :, 0].min(1) < X1)
    near[near] = ~fairing.inside(mid[near])
    p = Patch(m, N, near)
    p.bm.faces.ensure_lookup_table()
    span = lambda q: (min(v.co.x for v in q.verts), max(v.co.x for v in q.verts))
    ext = {i: span(q) for i, q in enumerate(p.bm.faces) if p.near[i]}
    todo = sorted(((*e, i) for i, e in ext.items() if e[1] - e[0] > FINE), reverse=True)
    faces, live = list(p.bm.faces), []
    xs = np.concatenate([a + (b - a) * np.arange(3) / 3 for a, b in zip(f, f[1:])])
    for x in xs[(xs > X0) & (xs < X1)]:
        while todo and todo[-1][0] < x - 1e-4:
            _, hi, i = todo.pop()
            live.append((hi, faces[i]))
        live = [t for t in live if t[0] > x + 1e-4]
        cut = p.split([q for _, q in live], (x, 0, 0), (1, 0, 0))
        live = [(span(q)[1], q) for q in cut]
    return p.finish("BAYS")


def apply(m, N):
    """Adds the points the bulges need and tilts the corner normals; returns (mesh, normals)."""
    m, N = slice_bays(m, N)
    P, n = m.P[m.F].reshape(-1, 3), N.reshape(-1, 3)
    w = weight(P, n) * np.repeat(m.M == 0, 3)
    i = np.flatnonzero(w > 0)
    sx, st = slope(P[i])
    r = P[i] - np.array([0, 0, AXIS_Z])
    t = tess.unit(np.stack([np.zeros(len(i)), r[:, 2], -r[:, 1]], 1))                # direction of growing angle
    n[i] = tess.unit(n[i] - (sx * w[i])[:, None] * np.array([1.0, 0, 0]) - (st * w[i])[:, None] * t)
    print("WAVY tilt max mrad", round(float(np.hypot(sx, st).max() * 1000), 2), "corners", len(i))
    return m, n.reshape(-1, 3, 3)
