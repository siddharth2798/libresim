"""Small solids for the landing gear: pipes, clamps, boxes, nuts, turned parts about a wheel axle, flat lettering."""
import bpy
import numpy as np

import parts
import tess


def smooth(path, step=.03):
    """Catmull-Rom points through a path."""
    p = np.array(path, float)
    e = np.vstack([2 * p[0] - p[1], p, 2 * p[-1] - p[-2]])
    out = []
    for i in range(1, len(e) - 2):
        a, b, c, d = e[i - 1:i + 3]
        t = np.linspace(0, 1, max(2, int(np.ceil(np.linalg.norm(c - b) / step)) + 1))[:-1, None]
        out.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t ** 2 + (3 * b - a - 3 * c + d) * t ** 3))
    return np.vstack(out + [p[-1:]])


def tube(path, r, n=8):
    """A pipe along a path with flat ends (frames carried along, so it does not twist)."""
    p = np.asarray(path, float)
    t = tess.unit(np.gradient(p, axis=0))
    u = np.cross(t[0], (0, 0, 1) if abs(t[0][2]) < .9 else (1, 0, 0))
    a, rings = np.linspace(0, 2 * np.pi, n, endpoint=False), []
    for q, d in zip(p, t):
        u = tess.unit(u - d * (u @ d))
        v = np.cross(d, u)
        rings.append(q + r * (np.cos(a)[:, None] * u + np.sin(a)[:, None] * v))
    P, F = parts.grid(rings, True)
    k = len(P)
    ends = [(k, (j + 1) % n, j) for j in range(n)] + [(k + 1, k - n + j, k - n + (j + 1) % n) for j in range(n)]
    return np.vstack([P, p[0], p[-1]]), np.vstack([F, ends])


def block(c, u, v, w, size):
    """A box centred at c with axes u, v, w (unit vectors) and full sizes."""
    s = np.array([[i, j, k] for i in (-.5, .5) for j in (-.5, .5) for k in (-.5, .5)]) * size
    F = np.array([(0, 1, 3), (0, 3, 2), (4, 6, 7), (4, 7, 5), (0, 4, 5), (0, 5, 1), (2, 3, 7), (2, 7, 6), (0, 2, 6), (0, 6, 4), (1, 5, 7), (1, 7, 3)])
    B = np.array([u, v, w])
    return np.asarray(c) + s @ B, F if np.linalg.det(B) > 0 else F[:, ::-1]


def lathe(profile, cx, cz, n=64):
    """profile [(y, r)] turned about an axle along y; the outside faces along the way the profile is walked to its left."""
    a = np.linspace(0, 2 * np.pi, n, endpoint=False)
    return parts.grid([np.stack([cx + r * np.cos(a), np.full(n, y), cz + r * np.sin(a)], 1) for y, r in profile], True)


def disc(y, r, cx, cz, out, n=6, h=.006, turn=0.0, bevel=.0012):
    """A nut or cap (n sides) on a face at y, standing h outward (out = -1 or 1 along y)."""
    a = np.linspace(0, 2 * np.pi, n, endpoint=False) + turn
    rings = [np.stack([cx + q * np.cos(a), np.full(n, y + out * d), cz + q * np.sin(a)], 1) for q, d in ((r, -.001), (r, h - bevel), (r - bevel, h))]
    P, F = parts.grid(rings, True, out > 0)
    o = len(P) - n
    t = np.array([(o + j, o + (j + 1) % n, o + n) for j in range(n)])
    return np.vstack([P, rings[-1].mean(0)]), np.vstack([F, t[:, ::-1] if out > 0 else t])


def text(s, size):
    """Flat lettering as (P (n, 2), F), centred on x with its base line at 0, from Blender's own font."""
    c = bpy.data.curves.new("t", "FONT")
    c.body, c.size, c.resolution_u, c.align_x = s, size, 2, "CENTER"
    o = bpy.data.objects.new("t", c)
    bpy.context.scene.collection.objects.link(o)
    me = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    me.calc_loop_triangles()
    P = np.array([v.co[:2] for v in me.vertices])
    F = np.array([t.vertices[:] for t in me.loop_triangles])
    bpy.data.objects.remove(o)
    bpy.data.curves.remove(c)
    bpy.data.meshes.remove(me)
    return P, F
