"""c208 cockpit helpers: engraved labels (Blender text turned into mesh) and rounded boxes (seats, cushions, yoke hubs).

labels(items, mat, ex, ey, ez) -> MeshData of filled text, each item (text, centre, size) laid in the plane (ex, ey)
pushed along ez. panel_labels(items, mat) lays them on the instrument panel face. roundbox(md, c, size, r, mat, ...)
is a box with every edge rounded by r (two segments per edge).
"""
import bpy
import numpy as np

import c208_lib as L


def labels(items, mat, ex=(0, 1.0, 0), ey=(0, 0, 1.0), ez=(1.0, 0, 0)):
    md = L.MeshData()
    ex, ey, ez = (np.asarray(v, float) for v in (ex, ey, ez))
    for text, c, size in items:
        cu = bpy.data.curves.new("lbl", "FONT")
        cu.body, cu.size, cu.align_x, cu.align_y = text, size, "CENTER", "CENTER"
        cu.resolution_u = 2  # letters a few millimetres tall: 2 segments per curve is plenty (12, the default, is 5x the triangles)
        ob = bpy.data.objects.new("lbl", cu)
        bpy.context.scene.collection.objects.link(ob)
        ev = ob.evaluated_get(bpy.context.evaluated_depsgraph_get())
        me = ev.to_mesh()
        base = len(md.v)
        c = np.asarray(c, float)
        for v in me.vertices:
            md.v.append(tuple(float(k) for k in (c + ex * v.co.x + ey * v.co.y + ez * v.co.z)))
        for poly in me.polygons:
            md.face([base + i for i in poly.vertices], None, mat)
        ev.to_mesh_clear()
        bpy.data.objects.remove(ob)
        bpy.data.curves.remove(cu)
    return md


def panel_labels(items, mat):
    """Labels on the instrument panel face: items (text, (y, z), size, out)."""
    import c208_panel as P
    return labels([(t, P.face(y, z, out), s) for t, (y, z), s, out in items], mat, (0, 1.0, 0), P.UP, P.NRM)


def _coords(h, r, seg):
    return [-h, -h + 0.3 * r, -h + r, h - r, h - 0.3 * r, h] if seg > 1 else [-h, -h + r, h - r, h]


def roundbox(md, c, size, r, mat, ex=(1, 0, 0), ey=(0, 1, 0), ez=(0, 0, 1), seg=2):
    """A box of `size` (along ex, ey, ez) centred on c, its edges rounded by r (clamped to half the smallest side).
    seg=2: two segments per edge (300 triangles); seg=1: chamfered (108), for parts seen from afar."""
    c, ex, ey, ez = (np.asarray(v, float) for v in (c, ex, ey, ez))
    h = np.asarray(size, float) / 2
    r = min(r, float(h.min()) * 0.95)
    lim = h - r
    axes = np.stack([ex, ey, ez])

    def point(q):
        inner = np.clip(q, -lim, lim)
        d = q - inner
        n = np.linalg.norm(d)
        return c + (inner + d / n * r) @ axes if n > 1e-9 else c + q @ axes

    for ax in range(3):
        for s in (-1, 1):
            a1, a2 = [k for k in range(3) if k != ax]
            g1, g2 = _coords(h[a1], r, seg), _coords(h[a2], r, seg)
            pts = []
            for u in g1:
                row = []
                for v in g2:
                    q = np.zeros(3)
                    q[ax], q[a1], q[a2] = s * h[ax], u, v
                    row.append(point(q))
                pts.append(row)
            # outward winding: (a1 x a2) points along +ax for the cyclic order, so flip on the other faces
            flip = (s > 0) != ((a1, a2) in ((1, 2), (2, 0), (0, 1)))
            md.grid(pts, None, mat, flip=flip)
