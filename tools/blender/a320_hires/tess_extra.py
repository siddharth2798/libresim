"""Two later passes on a refined mesh (tess.py): normals turned to the lit side, and even splitting of long edges."""
import numpy as np

import tess


def face_forward(m, N, least=0.08):
    """Turn corner normals that point away from their own face (slivers at joints) just back to its lit side."""
    fn = np.repeat(tess.face_normals(m)[:, None], 3, 1)
    d = np.einsum("ijk,ijk->ij", N, fn)
    bad = d < least
    N[bad] = tess.unit(N[bad] + fn[bad] * (least + 0.04 - d[bad])[:, None])
    return N


def subdivide(m, where, lmax):
    """Split edges longer than lmax flat, where where(midpoints) is true: gives a later warp points to bend.
    A triangle with a marked edge also gives up its longest one (Rivara), or slivers would be cut for ever."""
    while True:
        _, _, key = tess.halfedges(m.F)
        uk, inv = np.unique(key, return_inverse=True)
        lo, hi = uk >> 32, uk & 0xFFFFFFFF
        c = (m.P[lo] + m.P[hi]) / 2
        L = np.linalg.norm(m.P[hi] - m.P[lo], axis=1)
        mark = where(c) & (L > lmax)
        if not mark.any():
            return m
        tri = inv.reshape(-1, 3)
        longest = tri[np.arange(len(tri)), L[tri].argmax(1)]
        n = 0
        while n != mark.sum():
            n = mark.sum()
            mark[longest[mark[tri].any(1)]] = True
        idx = np.flatnonzero(mark)
        mid = np.full(len(uk), -1, np.int64)
        mid[idx] = len(m.P) + np.arange(len(idx))
        m = tess._apply(m, uk, mid, inv, np.vstack([m.P, c[idx]]))
