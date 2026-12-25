"""An editable piece of a refined mesh (tess.py): plane cuts that carry UVs and custom normals, then sewn back in."""
import bmesh
import numpy as np
from mathutils import Vector

import tess


class Patch:
    """near: faces that may be cut. Their neighbours come along, because they take the new points of shared edges."""

    def __init__(self, m, N, near):
        self.m, self.na = m, m.A.shape[2]
        self.A = np.concatenate([m.A, N, np.zeros((len(m.F), 3, 1))], 2)
        near0 = near
        near = np.isin(m.F, np.unique(m.F[near])).any(1) | near
        self.ring = np.isin(m.F, np.unique(m.F[near])).any(1)
        self.ids, inv = np.unique(m.F[self.ring], return_inverse=True)
        self.bm = bm = bmesh.new()
        self.vs = vs = [bm.verts.new(p) for p in m.P[self.ids]]
        self.uv = [bm.loops.layers.uv.new(f"u{k}") for k in range(self.A.shape[2] // 2)]
        self.keep, self.near = [], []                       # near[i]: bm face i was asked for
        for f, a, mat, asked in zip(inv.reshape(-1, 3), self.A[self.ring], m.M[self.ring], near0[self.ring]):
            try:
                q = bm.faces.new([vs[i] for i in f])
            except ValueError:                              # an opposite-wound twin: handed back unchanged
                self.keep.append((f, a, mat))
                continue
            q.material_index = int(mat)
            self.near.append(bool(asked))
            for l, t in zip(q.loops, a):
                for k, u in enumerate(self.uv):
                    l[u].uv = t[2 * k:2 * k + 2]
        bm.normal_update()

    def split(self, faces, co, no):
        """Cut faces by a plane; returns them with the new ones."""
        geom = list(faces) + list({e for f in faces for e in f.edges}) + list({v for f in faces for v in f.verts})
        out = bmesh.ops.bisect_plane(self.bm, geom=geom, dist=2e-5, plane_co=Vector(co), plane_no=Vector(no))["geom"]
        return {g for g in out if isinstance(g, bmesh.types.BMFace) and g.is_valid} | {f for f in faces if f.is_valid}

    def delete(self, faces):
        bmesh.ops.delete(self.bm, geom=list(faces), context="FACES")

    def finish(self, tag):
        """Sew the piece back; returns (mesh, corner normals)."""
        m, bm, na = self.m, self.bm, self.na
        bmesh.ops.triangulate(bm, faces=bm.faces[:])
        bm.verts.index_update()
        P = np.array([v.co[:] for v in bm.verts])           # single precision: old points take back their exact place
        for v, i in zip(self.vs, self.ids):
            if v.is_valid:
                P[v.index] = m.P[i]
        F = np.array([[v.index for v in f.verts] for f in bm.faces])
        A = np.array([[[t for u in self.uv for t in l[u].uv] for l in f.loops] for f in bm.faces]).reshape(len(F), 3, -1)
        M = np.array([f.material_index for f in bm.faces])
        bm.free()
        F, A, M = np.vstack([m.F[~self.ring], F + len(m.P)]), np.vstack([self.A[~self.ring], A]), np.r_[m.M[~self.ring], M]
        if self.keep:
            F = np.vstack([F, self.ids[np.array([k[0] for k in self.keep])]])
            A, M = np.vstack([A, np.array([k[1] for k in self.keep])]), np.r_[M, [k[2] for k in self.keep]]
        print(tag, len(m.F), "->", len(F), "twins", len(self.keep))
        q = tess.weld(np.vstack([m.P, P]), F, A, M, 1e-6)
        N, q.A = tess.unit(q.A[:, :, na:na + 3].astype(float)), q.A[:, :, :na]
        return q, N
