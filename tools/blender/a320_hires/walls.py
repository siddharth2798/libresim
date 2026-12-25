"""Thin walls: how close the next skin is, so that rounding one skin never pushes it through the other, and the check for it."""
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

W = np.array([(1/3, 1/3, 1/3), (.5, .5, 0), (0, .5, .5), (.5, 0, .5), (.7, .15, .15), (.15, .7, .15), (.15, .15, .7), (.9, .05, .05), (.05, .9, .05), (.05, .05, .9)])
REACH = 0.15


def _tree(m):
    return BVHTree.FromPolygons(m.P.tolist(), m.F.tolist())


def _samples(m, w=W):
    T = m.P[m.F]
    n = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0])
    ln = np.linalg.norm(n, axis=1)
    ok = ln > 2e-6
    q = np.einsum("kc,fcx->fkx", w, T[ok])
    nn = np.repeat((n[ok] / ln[ok][:, None])[:, None], len(w), 1)
    return q.reshape(-1, 3), nn.reshape(-1, 3)


def cap(m, base, share=0.35):
    """base(p, L), limited so that a point never leaves the source skin by more than `share` of the gap to the next skin.
    Coincident twins (under 0.3 mm apart) round alike and are skipped."""
    tree = _tree(m)

    def f(p, L):
        out = np.array(base(p, L) * np.ones(len(p)), float)
        for i, x in enumerate(p):
            c, n, _, d = tree.find_nearest(Vector(x))
            g = REACH
            for v in (n, -n):
                h = tree.ray_cast(c + v * 3e-4, v, REACH)
                if h[0] is not None:
                    g = min(g, h[3] + 3e-4)
            if g < REACH:
                out[i] = min(out[i], max(g * share - d, 0.0))
        return out
    return f


def show_through(m, q):
    """Points just outside skins of m that faced out: how many now meet a back face of q first."""
    a, b = _tree(m), _tree(q)
    s, n = _samples(m, W[[0, 4, 5, 6]])
    bad, at = 0, None
    for p, d in zip(s, n):
        v, o = Vector(-d), Vector(p + d * 0.03)
        h = a.ray_cast(o, v, 0.1)
        if h[0] is None or h[1].dot(v) > -0.2 or abs(h[3] - 0.03) > 2e-4:
            continue
        k = b.ray_cast(o, v, 0.1)
        if k[0] is not None and k[1].dot(v) > 0.1:
            r = b.ray_cast(k[0] + v * 1e-5, v, 0.1)   # how far the inner skin stands proud of the outer one
            if r[0] is not None and r[3] > 5e-4 and r[1].dot(v) < 0:
                bad, at = bad + 1, p.round(2).tolist() + [round(r[3] * 1000, 1)]
    return bad, len(s), at
