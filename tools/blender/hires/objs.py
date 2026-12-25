"""Make Blender objects from solids (points, triangles) in the glb frame, with materials and a UV patch of the atlas."""
import bpy
import numpy as np


def material(name, rgb, rough=0.5, metal=0.0, alpha=1.0):
    m = bpy.data.materials.get(name)
    if m:
        return m
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*rgb, 1.0)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    b.inputs["Alpha"].default_value = alpha
    m.use_backface_culling = True
    if alpha < 1.0:
        m.surface_render_method = "BLENDED"
    return m


def make(name, parts, origin, parent=None, uv_name="UVMap", crease=40.0):
    """parts = [((P, F), material, uv or None)]; P in the caller's frame, glb frame = P - origin. uv = centre of a clean
    patch of the atlas (Blender UV); the part is spread over a few texels there."""
    old = bpy.data.objects.get(name)
    if old:
        parent = parent or old.parent
        bpy.data.objects.remove(old)
    V, T, M, U, mats, n = [], [], [], [], [], 0
    for (P, F), mat, uv in parts:
        if mat not in mats:
            mats.append(mat)
        P = np.asarray(P, float)
        V.append(P - np.asarray(origin)), T.append(F + n), M.append(np.full(len(F), mats.index(mat)))
        n += len(P)
        d = P - P.mean(0)
        s = 0.004 / max(np.abs(d).max(), 1e-6)
        c = np.stack([d[:, 0] + 0.3 * d[:, 1], d[:, 2] + 0.3 * d[:, 1]], 1) * s + (uv or (0.5, 0.5))
        U.append(c[F].reshape(-1, 2))
    V, T, M, U = np.vstack(V), np.vstack(T), np.concatenate(M), np.vstack(U)
    if parent:                          # vertices in the parent's frame, so the node itself has no transform
        M4 = np.array(parent.matrix_world.inverted())
        V = V @ M4[:3, :3].T + M4[:3, 3]
    me = bpy.data.meshes.new(name)
    me.from_pydata(V.tolist(), [], T.tolist())
    for m in mats:
        me.materials.append(m)
    me.polygons.foreach_set("material_index", M.astype(np.int32))
    me.uv_layers.new(name=uv_name).data.foreach_set("uv", U.ravel())
    me.polygons.foreach_set("use_smooth", np.ones(len(T), bool))
    me.set_sharp_from_angle(angle=np.radians(crease))
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    if parent:
        o.parent = parent
        o.matrix_parent_inverse.identity()
    bpy.context.view_layer.update()
    return o


def triangles(o):
    """World-space triangles (n, 3, 3) of a mesh object."""
    me = o.data
    me.calc_loop_triangles()
    M = np.array(o.matrix_world)
    v = np.array([w.co[:] for w in me.vertices]) @ M[:3, :3].T + M[:3, 3]
    return v[np.array([t.vertices[:] for t in me.loop_triangles])]


def cut(T, axis, c):
    """Points where triangles T cross the plane axis = c."""
    out = []
    for i, j in ((0, 1), (1, 2), (2, 0)):
        a, b = T[:, i], T[:, j]
        s = (a[:, axis] - c) * (b[:, axis] - c) < 0
        k = ((c - a[s, axis]) / (b[s, axis] - a[s, axis]))[:, None]
        out.append(a[s] + k * (b[s] - a[s]))
    return np.vstack(out)
