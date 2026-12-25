"""Long thin triangles of a lofted skin (wing panels metres long, a few centimetres wide) recut into short, even cells.

Rounding (tess.py) bends an edge by its end normals times its length, so on a 4 m edge a normal that is 0.2 degrees off makes a
ripple of some millimetres. Here every long edge gets evenly spaced points, the two triangles of a strip are merged, and the
strip is filled across. The surface itself does not move."""
import numpy as np

import tess


def _nxt(h):
    return h - h % 3 + (h + 1) % 3


def _pairs(m, long, length):
    """{triangle: (its half-edge, the partner's half-edge)}: the two triangles of a strip, joined over their flattest long edge."""
    fn = tess.face_normals(m)
    _, twin = tess.twins(m, fn)
    A = m.A.reshape(len(twin), -1)
    n_long = long.reshape(-1, 3).sum(1)
    h = np.flatnonzero(long & (twin > np.arange(len(twin))))
    t = twin[h]
    cos = np.einsum("ij,ij->i", fn[h // 3], fn[t // 3])
    ok = (n_long[h // 3] == 2) & (n_long[t // 3] == 2) & (m.M[h // 3] == m.M[t // 3]) & (cos > 0.94)
    ok &= (np.abs(A[h] - A[_nxt(t)]).max(1) < 1e-4) & (np.abs(A[_nxt(h)] - A[t]).max(1) < 1e-4)  # no texture seam between them
    S = length.reshape(-1, 3).argmin(1) + 3 * np.arange(len(m.F))
    mid = (m.P[m.F.ravel()[S]] + m.P[m.F.ravel()[_nxt(S)]]) / 2  # middle of each triangle's short side
    ok &= np.linalg.norm(mid[h // 3] - mid[t // 3], axis=1) > 0.5 * length[h]  # short sides at opposite ends: a strip, not a fan
    out = {}
    for k in np.argsort(-cos):
        f, g = h[k] // 3, t[k] // 3
        if ok[k] and f not in out and g not in out:
            out[f], out[g] = (h[k], t[k]), (t[k], h[k])
    return out


def _zip(P, A, B):
    """Triangles between two chains of (point, corner data) that share their first and last item, shortest diagonals first."""
    out, i, j = [], 0, 0
    gap = lambda p, q: np.sum((P[p[0]] - P[q[0]]) ** 2)
    while i < len(A) - 1 or j < len(B) - 1:
        if j == len(B) - 1 or (i < len(A) - 1 and gap(A[i + 1], B[j]) <= gap(A[i], B[j + 1])):
            tri, i = (A[i], A[i + 1], B[j]), i + 1
        else:
            tri, j = (A[i], B[j + 1], B[j]), j + 1
        if len({q[0] for q in tri}) == 3:
            out.append(tri)
    return out


def recut(m, axis, step=0.25, least=0.5):
    a, b, key = tess.halfedges(m.F)
    d = m.P[b] - m.P[a]
    length = np.linalg.norm(d, axis=1)
    long = (length > least) & (np.abs(d[:, axis]) > 0.9 * length)
    pair = _pairs(m, long, length)
    loops = []
    for f in range(len(m.F)):
        if f not in pair:
            loops.append((f, [3 * f, 3 * f + 1, 3 * f + 2]))
        elif pair[f][0] < pair[f][1]:
            h, t = pair[f]
            loops.append((f, [_nxt(h), _nxt(_nxt(h)), _nxt(t), _nxt(_nxt(t))]))
    # opposite sides of a strip get the same number of points, and so on across the whole wing
    up = {}

    def root(k):
        while up.setdefault(k, k) != k:
            k = up[k]
        return k
    for _, hs in loops:
        ks = [key[h] for h in hs if long[h]]
        for k in ks[1:]:
            up[root(k)] = root(ks[0])
    size = {}
    for h in np.flatnonzero(long):
        size[root(key[h])] = max(size.get(root(key[h]), 0), length[h])
    P, new = list(m.P), {}
    attr = m.A.reshape(len(key), -1)

    def side(h):
        """Points of a half-edge without its last one."""
        first = [(int(a[h]), attr[h])]
        if not long[h]:
            return first
        n = int(np.ceil(size[root(key[h])] / step))
        lo, hi = sorted((int(a[h]), int(b[h])))
        if key[h] not in new:
            new[key[h]] = list(range(len(P), len(P) + n - 1))
            P.extend(m.P[lo] + (m.P[hi] - m.P[lo]) * i / n for i in range(1, n))
        ids = new[key[h]] if a[h] == lo else new[key[h]][::-1]
        return first + [(q, attr[h] + (attr[_nxt(h)] - attr[h]) * (i + 1) / n) for i, q in enumerate(ids)]
    F, A, M = [], [], []
    for f, hs in loops:
        ring = [q for h in hs for q in side(h)]
        if len(ring) == 3:
            tris = [ring]
        else:
            y = [P[q[0]][axis] for q in ring]
            ring = ring[int(np.argmin(y)):] + ring[:int(np.argmin(y))]
            top = int(np.argmax([P[q[0]][axis] for q in ring]))
            tris = _zip(P, ring[:top + 1], [ring[0]] + ring[:top - 1:-1])
        for t in tris:
            F.append([q[0] for q in t]), A.append([q[1] for q in t]), M.append(m.M[f])
    return tess.Mesh(np.array(P), np.array(F), np.array(A).reshape(len(F), 3, -1), np.array(M))
