"""Round off a flat or pointed end of a wing, fin or tail surface: cut it and loft a smooth cap on (coarse mesh, before the
tessellation). World frame = the glb's: x aft, y right, z up (m)."""
import bmesh
import numpy as np
import objs
from mathutils import Vector


def _loops(edges):
    link = {}
    for e in edges:
        a, b = e.verts
        link.setdefault(a, []).append(b), link.setdefault(b, []).append(a)
    out, seen = [], set()
    for s in link:
        if s in seen:
            continue
        loop, prev, cur = [s], None, s
        seen.add(s)
        while True:
            nxt = [v for v in link[cur] if v is not prev and v not in seen]
            if not nxt:
                break
            prev, cur = cur, nxt[0]
            seen.add(cur), loop.append(cur)
        out.append(loop)
    return out


def _slopes(o, axis, at, sg, d=0.05):
    """How fast the leading and trailing edge move aft per metre toward the tip, just before the cut."""
    T = objs.triangles(o)
    a, b = (objs.cut(T, axis, at - sg * q)[:, 0] for q in (d, 0.004))
    return (b.min() - a.min()) / (d - 0.004), (b.max() - a.max()) / (d - 0.004)


def round_end(o, axis, at, height, uv, le=0.05, te=0.03, m=7, weld=2e-4):
    """Cut mesh o at world coordinate axis = at and close it with a cap that rises `height` beyond (sign = direction).
    le, te: how far the leading and trailing edge draw in; uv: atlas point of the cap's paint."""
    M = o.matrix_world
    sg = 1.0 if height > 0 else -1.0
    sl, st = _slopes(o, axis, at, sg)
    n = Vector([sg if i == axis else 0.0 for i in range(3)])
    b = bmesh.new()
    b.from_mesh(o.data)
    b.transform(M)
    bmesh.ops.remove_doubles(b, verts=b.verts[:], dist=weld)
    c = Vector([at if i == axis else 0.0 for i in range(3)])
    r = bmesh.ops.bisect_plane(b, geom=b.verts[:] + b.edges[:] + b.faces[:], plane_co=c, plane_no=n, clear_outer=True)
    cut = [e for e in r["geom_cut"] if isinstance(e, bmesh.types.BMEdge) and len(e.link_faces) == 1]
    loop = max(_loops(cut), key=len)
    P = np.array([v.co[:] for v in loop])
    t = 3 - axis                                            # thickness axis: y for a fin (axis z), z for a wing (axis y)
    x0, x1 = P[:, 0].min(), P[:, 0].max()
    mid = P[:, t].mean()
    mat = loop[0].link_faces[0].material_index
    lay = b.loops.layers.uv.active
    rows = [loop]
    for h in np.sin(np.linspace(0, np.pi / 2, m + 1))[1:-1]:
        e = np.sqrt(1 - h * h)
        s = (P[:, 0] - x0) / (x1 - x0)
        Q = P.copy()
        a, z = le * (1 - e) + sl * abs(height) * h, -te * (1 - e) + st * abs(height) * h
        Q[:, 0] = P[:, 0] + a * (1 - s) + z * s
        Q[:, t] = mid + (P[:, t] - mid) * e
        Q[:, axis] = at + height * h
        rows.append([b.verts.new(q) for q in Q])
    Q = np.array([v.co[:] for v in rows[-1]])
    faces = []
    for a, d in zip(rows[:-1], rows[1:]):
        for i in range(len(loop)):
            j = (i + 1) % len(loop)
            faces.append(b.faces.new((a[i], a[j], d[j], d[i])))
    faces.append(b.faces.new(rows[-1]))
    for f in faces:
        f.material_index = mat
        f.smooth = True
        for l in f.loops:
            q = l.vert.co
            l[lay].uv = (uv[0] + 0.004 * (q.x - x0), uv[1] + 0.004 * (q[axis] - at))
    b.normal_update()
    ctr = Vector([float(v) for v in Q.mean(0)]) - n * 0.02
    bad = sum((f.calc_center_median() - ctr).dot(f.normal) < 0 for f in faces)
    if bad > len(faces) / 2:
        bmesh.ops.reverse_faces(b, faces=faces)
    b.transform(M.inverted())
    b.to_mesh(o.data)
    b.free()
    return len(faces)
