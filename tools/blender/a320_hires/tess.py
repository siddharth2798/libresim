"""Crack-free adaptive curved tessellation of a triangle mesh (numpy only, runs inside Blender).

Every edge gets ONE midpoint, shared by all faces on it, so refinement cannot open cracks:
  soft edge     midpoint of the cubic whose end tangents lie in the smooth vertex normals' planes (PN style)
  feature edge  (crease, border, non-manifold, material line) midpoint of the Catmull-Rom curve through the
                neighbouring points of the same feature line; a turn over TURN degrees stays a corner
An edge is split while its midpoint is off the chord by more than `tol`, or its end normals turn more than `ang`.
UVs are interpolated per face corner, so texture seams survive.
"""
import numpy as np

TURN = 50.0
LINE = 24.0


def unit(v):
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-20)


class Mesh:
    """P points, F faces (point ids), A per-corner attributes (nf,3,k), M face material, hard = crease edge keys."""

    def __init__(self, P, F, A, M):
        self.P, self.F, self.A, self.M = P, F, A, M
        self.hard = None
        self.line = None


def weld(P, F, A, M, tol=0.0008):
    k = np.round(P / tol).astype(np.int64)
    _, first, inv = np.unique(k, axis=0, return_index=True, return_inverse=True)
    F = inv.ravel()[F]
    P = P[first]
    ok = (F[:, 0] != F[:, 1]) & (F[:, 1] != F[:, 2]) & (F[:, 2] != F[:, 0])
    area = np.linalg.norm(np.cross(P[F[:, 1]] - P[F[:, 0]], P[F[:, 2]] - P[F[:, 0]]), axis=1)
    ok &= area > 1e-9
    F, A, M = F[ok], A[ok], M[ok]
    # exact duplicates with the same winding (the source has some doubled parts)
    r = np.argmin(F, axis=1)
    c = np.stack([F[np.arange(len(F)), (r + i) % 3] for i in range(3)], 1)
    _, first = np.unique(c, axis=0, return_index=True)
    first.sort()
    return Mesh(P, F[first], A[first], M[first])


def halfedges(F):
    a = F.ravel()
    b = np.roll(F, -1, axis=1).ravel()
    return a, b, np.minimum(a, b).astype(np.int64) << 32 | np.maximum(a, b)


def face_normals(m):
    p = m.P[m.F]
    return unit(np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0]))


def twins(m, fn):
    """twin[h] = opposite half-edge on the same sheet, or -1. Edges with 4+ faces are paired by smallest fold."""
    a, b, key = halfedges(m.F)
    order = np.argsort(key, kind="stable")
    ks = key[order]
    start = np.flatnonzero(np.r_[True, ks[1:] != ks[:-1]])
    cnt = np.diff(np.r_[start, len(ks)])
    twin = np.full(len(key), -1, np.int64)
    s2 = start[cnt == 2]
    h0, h1 = order[s2], order[s2 + 1]
    good = a[h0] == b[h1]
    twin[h0[good]], twin[h1[good]] = h1[good], h0[good]
    for s, c in zip(start[cnt > 2], cnt[cnt > 2]):
        hs = order[s:s + c]
        fwd, bwd = [h for h in hs if a[h] < b[h]], [h for h in hs if a[h] > b[h]]
        pairs = sorted(((-float(fn[x // 3] @ fn[y // 3]), x, y) for x in fwd for y in bwd))
        used = set()
        for d, x, y in pairs:
            if x in used or y in used or -d < 0.2:
                continue
            twin[x], twin[y] = y, x
            used |= {x, y}
    return key, twin


def classify(m, crease_deg, matline=True):
    """Crease and feature-line edges of the source mesh, as sorted key arrays (children inherit them)."""
    fn = face_normals(m)
    key, twin = twins(m, fn)
    f = np.arange(len(key)) // 3
    t = twin >= 0
    cosf = np.ones(len(key))
    cosf[t] = np.einsum("ij,ij->i", fn[f[t]], fn[twin[t] // 3])
    hard = ~t | (cosf < np.cos(np.radians(crease_deg)))
    line = hard | (cosf < np.cos(np.radians(LINE)))  # a soft ridge is still followed as a line (wheel rims stay round)
    if matline:
        line[t] |= m.M[f[t]] != m.M[twin[t] // 3]
    m.hard, m.line = np.unique(key[hard]), np.unique(key[line])


def isin_sorted(keys, table):
    if len(table) == 0:
        return np.zeros(len(keys), bool)
    i = np.minimum(np.searchsorted(table, keys), len(table) - 1)
    return table[i] == keys


def corner_normals(m, key=None, twin=None, fn=None):
    """Angle-weighted smooth normal per corner; corners of one point are joined across edges that are not hard."""
    if fn is None:
        fn = face_normals(m)
        key, twin = twins(m, fn)
    n = len(m.F) * 3
    p = m.P[m.F]
    e1, e2 = unit(np.roll(p, -1, 1) - p), unit(np.roll(p, 1, 1) - p)
    w = np.arccos(np.clip(np.einsum("ijk,ijk->ij", e1, e2), -1, 1)).ravel()
    soft = np.flatnonzero((twin >= 0) & ~isin_sorted(key, m.hard))
    # half-edge h starts at corner h; its twin ends there, so the twin's end corner is the same point
    nxt = lambda h: h - h % 3 + (h + 1) % 3
    a = soft
    b = nxt(twin[soft])
    lab = np.arange(n)
    while True:
        lo = np.minimum(lab[a], lab[b])
        new = lab.copy()
        np.minimum.at(new, a, lo)
        np.minimum.at(new, b, lo)
        new = new[new]
        if (new == lab).all():
            break
        lab = new
    acc = np.zeros((n, 3))
    np.add.at(acc, lab, np.repeat(fn, 3, 0) * w[:, None])
    return unit(acc[lab]).reshape(-1, 3, 3)


def line_tangents(m):
    """For each feature edge key: unit tangent at its low and high point (low -> high direction)."""
    K = m.line
    lo, hi = K >> 32, K & 0xFFFFFFFF
    ends = np.r_[lo, hi]
    other = np.r_[hi, lo]
    o = np.argsort(ends, kind="stable")
    es, ot = ends[o], other[o]
    s = np.searchsorted(es, ends)
    c = np.searchsorted(es, ends, side="right") - s
    d = m.P[other] - m.P[ends]
    L = np.linalg.norm(d, axis=1, keepdims=True)
    tan = d / np.maximum(L, 1e-12)
    # the neighbour that continues the line straightest (at a junction of several lines too)
    nbr = np.full(len(ends), -1, np.int64)
    best = np.full(len(ends), -2.0)
    for k in range(int(c.max())):
        i = np.minimum(s + k, len(ot) - 1)
        q = ot[i]
        ok = (k < c) & (q != other)
        al = np.where(ok, np.einsum("ij,ij->i", tan, unit(m.P[ends] - m.P[q])), -2.0)
        up = al > best
        best[up], nbr[up] = al[up], q[up]
    two = nbr >= 0
    nb = nbr[two]
    back = m.P[ends[two]] - m.P[nb]
    Lb = np.linalg.norm(back, axis=1, keepdims=True)
    ub = back / np.maximum(Lb, 1e-12)
    t0 = tan[two]
    keep = np.einsum("ij,ij->i", t0, ub) > np.cos(np.radians(TURN))
    # circle tangent for even spacing; next to a much longer edge the short one takes all the bend (a fillet)
    l0, l1 = L[two], Lb
    circ = unit(t0 * l1 + ub * l0)
    fil = np.where(l0 > l1, t0, ub)
    r = np.maximum(l0, l1) / np.maximum(np.minimum(l0, l1), 1e-12)
    t = unit(circ + (fil - circ) * np.clip((r - 1.5) / 1.0, 0, 1))
    tt = tan.copy()
    tt[two] = np.where(keep[:, None], t, t0)
    k = len(K)
    return tt[:k], -tt[k:]


def midpoints(m, clamp_rel, cap):
    fn = face_normals(m)
    key, twin = twins(m, fn)
    N = corner_normals(m, key, twin, fn)
    a, b, _ = halfedges(m.F)
    na = N.reshape(-1, 3)
    nb = np.roll(N, -1, 1).reshape(-1, 3)
    uk, inv = np.unique(key, return_inverse=True)
    lo, hi = uk >> 32, uk & 0xFFFFFFFF
    e = m.P[b] - m.P[a]
    L = np.linalg.norm(e, axis=1, keepdims=True)
    u = e / np.maximum(L, 1e-12)
    ta = unit(u - np.einsum("ij,ij->i", u, na)[:, None] * na)
    tb = unit(u - np.einsum("ij,ij->i", u, nb)[:, None] * nb)
    # limiter: bend at each end, combined by harmonic mean so a flat end keeps the edge flat
    da, db = ta - u, u - tb
    la, lb = np.linalg.norm(da, axis=1), np.linalg.norm(db, axis=1)
    same = np.einsum("ij,ij->i", da, db) > 0
    h = np.where(same, 2 * la * lb / np.maximum(la + lb, 1e-12), 0)
    direc = unit(da + db)
    off = direc * (h[:, None] * L / 4)
    acc = np.zeros((len(uk), 3))
    cnt = np.zeros(len(uk))
    np.add.at(acc, inv, off)
    np.add.at(cnt, inv, 1)
    off = acc / cnt[:, None]
    turn = np.degrees(np.arccos(np.clip(np.einsum("ij,ij->i", na, nb), -1, 1)))
    tk = np.zeros(len(uk))
    np.maximum.at(tk, inv, turn)
    LL = np.linalg.norm(m.P[hi] - m.P[lo], axis=1)
    if len(m.line):
        t0, t1 = line_tangents(m)
        i = np.searchsorted(uk, m.line)
        off[i] = (t0 - t1) * LL[i][:, None] / 8
        ang = np.degrees(np.arccos(np.clip(np.einsum("ij,ij->i", t0, t1), -1, 1)))
        tk[i] = np.maximum(ang, 0)
    s = np.linalg.norm(off, axis=1)
    lim = np.minimum(clamp_rel * LL, cap((m.P[lo] + m.P[hi]) / 2, LL))
    off *= np.minimum(1, lim / np.maximum(s, 1e-12))[:, None]
    return uk, lo, hi, off, np.minimum(s, lim), tk, LL, inv


def refine(m, tol=0.001, ang=9.0, lmin=0.02, levels=5, clamp_rel=0.10, cap=lambda p, L: 0.045, max_tris=10 ** 9):
    for _ in range(levels):
        uk, lo, hi, off, s, turn, L, inv = midpoints(m, clamp_rel, cap)
        split = ((s > tol) | ((turn > ang) & (s > tol * 0.25))) & (L > lmin)
        if not split.any() or len(m.F) > max_tris:
            break
        mid = np.full(len(uk), -1, np.int64)
        idx = np.flatnonzero(split)
        mid[idx] = len(m.P) + np.arange(len(idx))
        P = np.vstack([m.P, (m.P[lo[idx]] + m.P[hi[idx]]) / 2 + off[idx]])
        m = _apply(m, uk, mid, inv, P)
    return m


def _apply(m, uk, mid, inv, P):
    F, A, M = split_faces(P, m.F, m.A, m.M, mid[inv].reshape(-1, 3))

    def child(K):
        q = mid[np.searchsorted(uk, K)]
        old = K[q < 0]
        q, k = q[q >= 0], K[q >= 0]
        return np.unique(np.r_[old, (k >> 32) << 32 | q, (k & 0xFFFFFFFF) << 32 | q])
    out = Mesh(P, F, A, M)
    out.hard, out.line = child(m.hard), child(m.line)
    return out


def split_faces(P, F, A, M, E):
    """Split every face by its marked edges (E = midpoint id of edge i->i+1, or -1)."""
    n = (E >= 0).sum(1)
    AM = (A + np.roll(A, -1, 1)) / 2
    outF, outA, outM = [F[n == 0]], [A[n == 0]], [M[n == 0]]

    def emit(sel, tris):
        # tris: list of 3 (kind, index) with kind 0 = corner, 1 = edge midpoint
        for t in tris:
            f = np.stack([(F if k == 0 else E)[sel, i] for k, i in t], 1)
            at = np.stack([(A if k == 0 else AM)[sel, i] for k, i in t], 1)
            outF.append(f), outA.append(at), outM.append(M[sel])
    emit(np.flatnonzero(n == 3), [((0, 0), (1, 0), (1, 2)), ((0, 1), (1, 1), (1, 0)), ((0, 2), (1, 2), (1, 1)), ((1, 0), (1, 1), (1, 2))])
    for i in range(3):
        j, k = (i + 1) % 3, (i + 2) % 3
        s = np.flatnonzero((n == 1) & (E[:, i] >= 0))
        emit(s, [((0, i), (1, i), (0, k)), ((1, i), (0, j), (0, k))])
        # edges i and j marked, k not: corner j is cut off, the quad takes its shorter diagonal
        s = np.flatnonzero((n == 2) & (E[:, k] < 0))
        d0 = np.linalg.norm(P[F[s, i]] - P[E[s, j]], axis=1)
        d1 = np.linalg.norm(P[F[s, k]] - P[E[s, i]], axis=1)
        emit(s, [((1, i), (0, j), (1, j))])
        emit(s[d0 <= d1], [((0, i), (1, i), (1, j)), ((0, i), (1, j), (0, k))])
        emit(s[d0 > d1], [((0, i), (1, i), (0, k)), ((1, i), (1, j), (0, k))])
    return np.vstack(outF), np.vstack(outA), np.concatenate(outM)
