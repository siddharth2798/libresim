"""Places where the C172's skins keep their source shape: joints between parts whose edges do not share points (each edge would
round its own way and open a gap), and skin round small plates, where long thin triangles meet."""
import numpy as np

import bio
import tess

PLATES = ((0.42, -0.52, 0.72, 0.16),)  # static port plate on the left cowl side: structural x, y, z, radius


def border(o):
    """Segments of an object's open edges, world space."""
    m = bio.read(o, 0.0004)
    P = bio.points_world(o, m.P)
    _, twin = tess.twins(m, tess.face_normals(m))
    a, b, _ = tess.halfedges(m.F)
    h = np.flatnonzero(twin < 0)
    return P[a[h]], P[b[h]]


def _dist(p, s, e):
    d = e - s
    t = np.clip(np.einsum("ij,ij->i", p - s, d) / np.maximum(np.einsum("ij,ij->i", d, d), 1e-12), 0, 1)
    return np.linalg.norm(s + d * t[:, None] - p, axis=1).min()


def cap(base, others, origin, reach=0.03):
    """Rounding limit: 0 within `reach` of the open edges of `others` and round the plates, `base` elsewhere."""
    S, E = [np.vstack(x) for x in zip(*(border(o) for o in others))] if others else (None, None)
    C = np.array([p[:3] for p in PLATES]) - origin
    R = np.array([p[3] for p in PLATES])

    def f(p, L):
        out = np.full(len(p), float(base))
        for i, x in enumerate(p):
            if (np.linalg.norm(C - x, axis=1) < R).any() or (S is not None and _dist(x, S, E) < reach):
                out[i] = 0.0
        return out
    return f
