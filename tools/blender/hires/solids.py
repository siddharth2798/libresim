"""Closed smooth solids as (P points, F triangles), numpy only: lathe, loft, tube, lens caps. Faces point outward.
Frame of the callers: x aft, y right, z up (m)."""
import numpy as np


def unit(v):
    v = np.asarray(v, float)
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-12)


def merge(parts):
    P, F, n = [], [], 0
    for p, f in parts:
        P.append(p), F.append(f + n)
        n += len(p)
    return np.vstack(P), np.vstack(F)


def volume(part):
    P, F = part
    return float(np.einsum("ij,ij->i", P[F[:, 0]], np.cross(P[F[:, 1]], P[F[:, 2]])).sum() / 6)


def outward(part):
    """Turn a closed solid so that its faces point out."""
    P, F = part
    c = P - P.mean(0)
    return (P, F if volume((c, F)) > 0 else F[:, ::-1])


def rings(R, closed=(True, True)):
    """Solid through rings R (n, k, 3) of k points each; closed = fan caps at the first and last ring."""
    R = np.asarray(R, float)
    n, k = R.shape[:2]
    P = R.reshape(-1, 3)
    i, j = np.meshgrid(np.arange(n - 1), np.arange(k), indexing="ij")
    a, b = i * k + j, i * k + (j + 1) % k
    c, d = a + k, b + k
    F = [np.stack([a, b, d], -1).reshape(-1, 3), np.stack([a, d, c], -1).reshape(-1, 3)]
    for e, flip in ((0, True), (n - 1, False)):
        if closed[0 if e == 0 else 1]:
            m = len(P)
            P = np.vstack([P, R[e].mean(0)])
            q, r = e * k + np.arange(k), e * k + (np.arange(k) + 1) % k
            t = np.stack([q, r, np.full(k, m)], -1)
            F.append(t[:, ::-1] if flip else t)
    return P, np.vstack(F)


def frame(axis):
    a = unit(axis)
    u = unit(np.cross(a, (0, 0, 1.0) if abs(a[2]) < 0.9 else (1.0, 0, 0)))
    return a, u, np.cross(a, u)


def lathe(centre, axis, profile, n=48, closed=(True, True)):
    """Revolve [(offset along axis, radius), ...] about axis through centre."""
    a, u, v = frame(axis)
    t = np.linspace(0, 2 * np.pi, n, endpoint=False)
    c = np.asarray(centre, float)
    R = [c + a * s + max(r, 1e-5) * (np.cos(t)[:, None] * u + np.sin(t)[:, None] * v) for s, r in profile]
    p = rings(R, closed)
    return outward(p) if all(closed) else p


def dome(centre, axis, r, h, n=32, m=9, base=0.0):
    """A lens cap: half ellipsoid of radius r and height h along axis, with a skirt of `base` behind it."""
    q = np.linspace(np.pi / 2, 0, m)
    prof = ([(-base, r)] if base else []) + [(h * np.cos(x), r * np.sin(x)) for x in q]
    prof[-1] = (h, 1e-4)
    return lathe(centre, axis, prof, n)


def spline(path, m):
    """Catmull-Rom through the points, m steps per span."""
    p = np.asarray(path, float)
    e = np.vstack([2 * p[0] - p[1], p, 2 * p[-1] - p[-2]])
    t = np.linspace(0, 1, m, endpoint=False)[:, None]
    out = [0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t ** 2 + (3 * b - a - 3 * c + d) * t ** 3)
           for a, b, c, d in zip(e[:-3], e[1:-2], e[2:-1], e[3:])]
    return np.vstack(out + [p[-1:]])


def tube(path, radius, n=16, squash=1.0, up=None, closed=(True, True)):
    """Tube along a polyline; radius = number or one per point; squash = height over width of the section."""
    p = np.asarray(path, float)
    r = np.broadcast_to(np.asarray(radius, float), (len(p),))
    d = unit(np.gradient(p, axis=0))
    s = unit(np.cross(d[0], up if up is not None else ((0, 0, 1.0) if abs(d[0][2]) < 0.9 else (1.0, 0, 0))))
    t = np.linspace(0, 2 * np.pi, n, endpoint=False)
    R = []
    for i in range(len(p)):
        s = unit(s - (s @ d[i]) * d[i])
        w = np.cross(s, d[i])
        R.append(p[i] + r[i] * (np.cos(t)[:, None] * s + squash * np.sin(t)[:, None] * w))
    q = rings(R, closed)
    return outward(q) if all(closed) else q


def foil(n, tc, le=1.0):
    """Closed symmetric section, chord 0..1 (LE at 0): (2n, 2), blunt trailing edge."""
    b = 0.5 * (1 - np.cos(np.linspace(0, np.pi, n + 1)))
    y = 5 * tc * (0.2969 * le * np.sqrt(b) - 0.126 * b - 0.3516 * b ** 2 + 0.2843 * b ** 3 - 0.1036 * b ** 4)
    y[-1] = max(y[-1], tc * 0.02)
    return np.vstack([np.stack([b, y], 1), np.stack([b, -y], 1)[::-1][:-1]])
