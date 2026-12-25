"""Blender objects and materials for new parts, and the aircraft skin as something to place parts on."""
import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

import bio
import tess


def material(name, rgb, rough, metal):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*rgb, 1)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    return m


def new_object(name, part, mat, crease=40, parent=None, uv=None, layers=("UVMap",)):
    """part = (P, F) in the aircraft frame. uv: per-point coordinates (n, 2 per layer), else zero.
    parent: an existing object that shall carry the part; the points then become relative to it."""
    P, F = part
    F = np.asarray(F)
    A = np.zeros((len(F), 3, 2 * len(layers))) if uv is None else np.asarray(uv)[F]
    m = tess.weld(np.asarray(P, float), F, A, np.zeros(len(F), np.int64), 1e-5)
    tess.classify(m, crease)
    me = bpy.data.meshes.new(name)
    me.materials.append(mat)
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    if parent is not None:
        o.parent = parent
        o.matrix_parent_inverse.identity()
        bpy.context.view_layer.update()
        m.P = bio.points_local(o, m.P)
    bio.write(o, m, tess.corner_normals(m), list(layers))
    return o


class Skin:
    """The finished body skin, before anything is cut out of it (a320_fuselage faces and all others)."""

    def __init__(self, m, N):
        self.F, self.P, self.N, self.A = m.F.copy(), m.P.copy(), N.copy(), m.A.copy()
        self.tree = BVHTree.FromPolygons(m.P.tolist(), m.F.tolist())

    def _at(self, loc, i):
        a, b, c = self.P[self.F[i]]
        p = np.array(loc)
        n = np.cross(b - a, c - a)
        d = n @ n
        w = np.array([np.cross(c - b, p - b) @ n, np.cross(a - c, p - c) @ n, np.cross(b - a, p - a) @ n]) / d
        w = np.clip(w, 0, 1)
        w /= w.sum()
        return p, tess.unit(w @ self.N[i]), w @ self.A[i]

    def ray(self, origin, direction):
        """First skin point along a ray: (point, smooth outward normal, uv = [UVMap u, v, AO u, v]) or None. Blender's v."""
        loc, _, i, _ = self.tree.ray_cast(Vector(origin), Vector(direction).normalized())
        return None if loc is None else self._at(loc, i)

    def at(self, x, z, side):
        """The skin at (x, z) seen from the side (-1 left, 1 right)."""
        return self.ray((x, side * 4.0, z), (0, -side, 0))

    def hit(self, x, z, side):
        p, n, _, _ = self.tree.ray_cast(Vector((x, side * 4.0, z)), Vector((0, -side, 0)))
        return p, n if n.y * side > 0 else -n
