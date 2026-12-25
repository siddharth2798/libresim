"""Blender mesh <-> numpy (see tess.py)."""
import bpy
import numpy as np
import tess


def read(o, tol=0.0008):
    m = o.data
    m.calc_loop_triangles()
    n = len(m.vertices)
    v = np.empty(n * 3)
    m.vertices.foreach_get("co", v)
    k = len(m.loop_triangles)
    t = np.empty(k * 3, np.int64)
    m.loop_triangles.foreach_get("vertices", t)
    lp = np.empty(k * 3, np.int64)
    m.loop_triangles.foreach_get("loops", lp)
    mi = np.empty(k, np.int64)
    m.loop_triangles.foreach_get("material_index", mi)
    at = []
    for l in m.uv_layers:
        u = np.empty(len(m.loops) * 2)
        l.data.foreach_get("uv", u)
        at.append(u.reshape(-1, 2)[lp].reshape(-1, 3, 2))
    A = np.concatenate(at, 2) if at else np.zeros((k, 3, 0))
    return tess.weld(v.reshape(-1, 3), t.reshape(-1, 3), A, mi, tol)


def write(o, m, N, uv_names):
    old = o.data
    me = bpy.data.meshes.new(old.name + "_n")
    me.from_pydata(m.P.tolist(), [], m.F.tolist())
    for s in old.materials:
        me.materials.append(s)
    me.polygons.foreach_set("material_index", m.M.astype(np.int32))
    me.polygons.foreach_set("use_smooth", np.ones(len(m.F), bool))
    for i, n in enumerate(uv_names):
        me.uv_layers.new(name=n).data.foreach_set("uv", m.A[:, :, 2 * i:2 * i + 2].ravel())
    me.normals_split_custom_set(N.reshape(-1, 3).tolist())
    name = old.name
    o.data = me
    bpy.data.meshes.remove(old)
    me.name = name


def world(o):
    return np.array(o.matrix_world)


def points_world(o, P):
    M = world(o)
    return P @ M[:3, :3].T + M[:3, 3]


def points_local(o, P):
    M = np.linalg.inv(world(o))
    return P @ M[:3, :3].T + M[:3, 3]
