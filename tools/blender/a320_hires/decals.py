"""Signs as their own thin mesh, 2 mm off the skin (runs in Blender): add(ctx) makes the object "detail_decals", material
"a320_decals". UVMap = the decal sheet; UV2 = the spot of the paint sheet under the sign, one for a whole sign, so the shader
can choose an ink that is readable on this livery; vertex colour = the ink, alpha 1 on the engine sheet, 0 on the fuselage's.
What and where: tools/a320_paint/signs.py. Follows the skin: a sign is a grid of STEP metres, each point dropped on the mesh."""
import sys
from pathlib import Path

import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "a320_paint"))
import signs  # noqa: E402

LIFT = .002
STEP = .07
STRAY = .015  # a point this far off the smooth surface through its sign fell into a door gap or hit another part
SHEETS = ("a320_fuselage", "a320_engine")


def _skin():
    """Triangles of the fixed body in world metres: positions, corner UVs, sheet number."""
    o = bpy.data.objects["body"]
    me = o.data
    me.calc_loop_triangles()
    n = len(me.loop_triangles)
    co = np.empty(len(me.vertices) * 3)
    me.vertices.foreach_get("co", co)
    M = np.array(o.matrix_world)
    P = co.reshape(-1, 3) @ M[:3, :3].T + M[:3, 3]
    F, C, S = (np.empty(n * k, np.int64) for k in (3, 3, 1))
    me.loop_triangles.foreach_get("vertices", F)
    me.loop_triangles.foreach_get("loops", C)
    me.loop_triangles.foreach_get("material_index", S)
    uv = np.empty(len(me.loops) * 2)
    me.uv_layers[0].data.foreach_get("uv", uv)
    uv = uv.reshape(-1, 2)[C.reshape(-1, 3)]
    uv[..., 1] = 1 - uv[..., 1]  # down, like the pictures
    names = [m.name.split(".")[0] if m else "" for m in me.materials]
    sheet = np.array([SHEETS.index(x) if x in SHEETS else -1 for x in names])[S]
    keep = sheet >= 0
    return P, F.reshape(-1, 3)[keep], uv[keep], sheet[keep]


def _bary(p, t):
    a, b, c = t
    m = np.array([b - a, c - a]).T
    s = np.linalg.lstsq(m, p - a, rcond=None)[0]
    return np.array([1 - s.sum(), *s])


def _from_atlas(P, F, uv, sheet, x, y, deg):
    """The skin point under an atlas pixel and the reading direction there."""
    q = np.array([x, y]) / 4096
    a, b, c = uv[:, 0], uv[:, 1], uv[:, 2]
    d = (b[:, 0] - a[:, 0]) * (c[:, 1] - a[:, 1]) - (c[:, 0] - a[:, 0]) * (b[:, 1] - a[:, 1])
    d = np.where(np.abs(d) < 1e-14, np.inf, d)
    s = ((q[0] - a[:, 0]) * (c[:, 1] - a[:, 1]) - (c[:, 0] - a[:, 0]) * (q[1] - a[:, 1])) / d
    t = ((b[:, 0] - a[:, 0]) * (q[1] - a[:, 1]) - (q[0] - a[:, 0]) * (b[:, 1] - a[:, 1])) / d
    hit = np.flatnonzero((s >= -1e-6) & (t >= -1e-6) & (s + t <= 1 + 1e-6) & np.isfinite(d) & (sheet == 0))
    if not len(hit):
        return None
    f = hit[0]
    T = P[F[f]]
    e1, e2 = T[1] - T[0], T[2] - T[0]
    J = np.linalg.lstsq(np.array([b[f] - a[f], c[f] - a[f]]), np.array([e1, e2]), rcond=None)[0]  # d position / d uv
    g = np.radians(deg)
    return T[0] + s[f] * e1 + t[f] * e2, np.array([np.cos(g), np.sin(g)]) @ J


def _lay(tree, G, nor):
    """The grid points G dropped along -nor on the skin: (points, normals). A point over a gap follows the others."""
    d, N = np.full(len(G), np.nan), np.tile(nor, (len(G), 1))
    for k, g in enumerate(G):
        hit = tree.ray_cast(Vector(g + nor * .25), Vector(-nor), .6)
        if hit[0]:
            d[k] = (np.array(hit[0]) - g) @ nor
            N[k] = np.array(hit[1]) * (1 if np.array(hit[1]) @ nor > 0 else -1)
    R = (G - G.mean(0)) @ np.linalg.svd(G - G.mean(0), full_matrices=False)[2][:2].T
    x, y = R.T
    A = np.c_[np.ones(len(G)), x, y] if len(G) < 12 else np.c_[np.ones(len(G)), x, y, x * x, x * y, y * y]
    ok = np.isfinite(d)
    w = ok.astype(float)
    for _ in range(30):  # least absolute deviations: a few strays do not pull the surface
        fit = A @ np.linalg.lstsq(A * w[:, None], np.where(ok, d, 0) * w, rcond=None)[0]
        w = np.where(ok, 1 / np.sqrt(np.maximum(np.abs(np.where(ok, d, 0) - fit), 2e-4)), 0)
    bad = ~ok | (np.abs(np.where(ok, d, 0) - fit) > STRAY)
    d[bad] = fit[bad]
    good = N[~bad].mean(0) if (~bad).any() else nor
    N[bad] = good / np.linalg.norm(good)
    return G + d[:, None] * nor, N, int(bad.sum())


def build():
    """(points, quads, sheet uv, paint uv, colours, names of signs that found no skin)."""
    P, F, uv, sheet = _skin()
    tree = BVHTree.FromPolygons([Vector(p) for p in P], F.tolist())
    cells = signs.cells()
    jobs = [(n, _from_atlas(P, F, uv, sheet, x, y, deg)) for n, x, y, deg in signs.placed()]
    jobs += [(n, (np.array(p, float), np.array(r, float))) for n, p, r in signs.placed_3d()]
    V, Q, A, B, C, lost = [], [], [], [], [], []
    for name, at in jobs:
        if at is None:
            lost.append(name)
            continue
        w, h, _, ink = signs.SIGNS[name]
        loc, nor, face, _ = tree.find_nearest(Vector(at[0]))
        loc, nor = np.array(loc), np.array(nor)
        right = at[1] - nor * (at[1] @ nor)
        right /= np.linalg.norm(right)
        up = np.cross(nor, right)
        px = _bary(loc, P[F[face]]) @ uv[face]
        nu, nv = max(1, round(w / STEP)), max(1, round(h / STEP))
        cx, cy, cw, ch = cells[name]
        base = len(V)
        ST = [(i / nu, j / nv) for j in range(nv + 1) for i in range(nu + 1)]
        G = np.array([loc + right * (s - .5) * w + up * (.5 - t) * h for s, t in ST])
        on, N, strays = _lay(tree, G, nor)
        if strays:
            print("decals: %s at %s: %d of %d points placed by the others" % (name, loc.round(2), strays, len(G)))
        V += list(on + N * LIFT)
        A += [((cx + s * cw) / signs.ATLAS[0], (cy + t * ch) / signs.ATLAS[1]) for s, t in ST]
        B += [px] * len(ST)
        C += [(*ink, float(sheet[face]))] * len(ST)
        for j in range(nv):
            for i in range(nu):
                a = base + j * (nu + 1) + i
                Q.append((a, a + nu + 1, a + nu + 2, a + 1))
    return np.array(V), np.array(Q), np.array(A), np.array(B), np.array(C), lost


def add(ctx=None):
    V, Q, A, B, C, lost = build()
    me = bpy.data.meshes.new("detail_decals")
    me.from_pydata(V.tolist(), [], Q.tolist())
    ix = Q.reshape(-1)
    for name, src in (("UVMap", A), ("UV2", B)):
        lay = me.uv_layers.new(name=name)
        lay.data.foreach_set("uv", np.c_[src[ix, 0], 1 - src[ix, 1]].reshape(-1))
    col = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
    col.data.foreach_set("color", C.reshape(-1))
    me.color_attributes.active_color = col
    me.shade_smooth()
    m = bpy.data.materials.new("a320_decals")
    m.use_nodes = True
    node = m.node_tree.nodes.new("ShaderNodeVertexColor")  # the exporter keeps vertex colours only where the material uses them
    node.layer_name = "Col"
    skin = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    m.node_tree.links.new(node.outputs["Color"], skin.inputs["Base Color"])
    m.node_tree.links.new(node.outputs["Alpha"], skin.inputs["Alpha"])
    me.materials.append(m)
    o = bpy.data.objects.new("detail_decals", me)
    bpy.context.scene.collection.objects.link(o)
    print("decals: %d signs, %d triangles, no skin under: %s" % (len(signs.placed()) + len(signs.placed_3d()) - len(lost), len(Q) * 2, lost or "none"))
    return o


def hide_undressed(glb):
    """Signs without the game's shader (finish_detail.gd) would be white boxes: the material in the file shows nothing."""
    import json
    import struct
    b = open(glb, "rb").read()
    n = struct.unpack("<I", b[12:16])[0]
    g = json.loads(b[20:20 + n])
    for m in g["materials"]:
        if m["name"] == "a320_decals":
            m.setdefault("pbrMetallicRoughness", {})["baseColorFactor"] = [1, 1, 1, 0]
            m.update(alphaMode="MASK", alphaCutoff=0.5)
    j = json.dumps(g, separators=(",", ":")).encode()
    j += b" " * (-len(j) % 4)
    rest = b[20 + n:]
    open(glb, "wb").write(struct.pack("<4sIIII", b"glTF", 2, 20 + len(j) + len(rest), len(j), 0x4E4F534A) + j + rest)
