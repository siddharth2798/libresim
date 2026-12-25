"""C172 skins: neighbouring parts are welded and tessellated as ONE sheet (tools/blender/hires/tess.py), then handed back to
their nodes. So a wing panel meets the next one without a crack or a shading step, whatever node it belongs to."""
import numpy as np

import bio
import strips
import tess
import tess_extra
import walls

BODY = ("fuselage", "leftdoor", "rightdoor", "baggagedoorexterior")
WING = ("wing_left", "wing_right", "wing_center", "wing_leading_edge_center", "wing_leading_edge_left", "wing_leading_edge_right",
        "wing_1Ledge", "wing_1Redge")
SLOT = 1000  # M = SLOT * object index + material index


def join(objs, tol=0.0008):
    """One mesh (world space) of several objects; M tells the object of each face."""
    P, F, A, M, base = [], [], [], [], 0
    for i, o in enumerate(objs):
        m = bio.read(o)
        P.append(bio.points_world(o, m.P)), F.append(m.F + base), A.append(m.A), M.append(m.M + SLOT * i)
        base += len(m.P)
    return tess.weld(np.vstack(P), np.vstack(F), np.vstack(A), np.concatenate(M), tol)


def split(objs, m, N):
    """Give every object its own faces back."""
    for i, o in enumerate(objs):
        f = np.flatnonzero(m.M // SLOT == i)
        used, inv = np.unique(m.F[f], return_inverse=True)
        part = tess.Mesh(bio.points_local(o, m.P[used]), inv.reshape(-1, 3), m.A[f], m.M[f] % SLOT)
        R = bio.world(o)[:3, :3]
        bio.write(o, part, tess.unit(N[f] @ R), [u.name for u in o.data.uv_layers])


def refine(objs, crease=40, tol=0.0005, ang=6.0, lmin=0.012, levels=5, cap=0.03, limit=True, span=None):
    """cap: largest move of a point (m), a number or f(points, edge lengths); span: axis along which long strips are recut."""
    m = join(objs)
    n0 = len(m.F)
    if span is not None:
        m = strips.recut(m, span)
    tess.classify(m, crease, matline=False)
    base = cap if callable(cap) else (lambda p, L: cap)
    q = tess.refine(m, tol=tol, ang=ang, lmin=lmin, levels=levels, cap=walls.cap(m, base) if limit else base)
    N = tess_extra.face_forward(q, tess.corner_normals(q))
    split(objs, q, N)
    return n0, len(q.F)
