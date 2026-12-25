"""Blender helpers for the c208 scripts: a mesh builder with per-corner UVs and materials, materials, pivots, export.

Every c208 script builds in the model frame of c208_shape.py (x aft, y right, z up); the glTF export turns it Y-up
(glTF X = x, Y = z, Z = -y), which is what AircraftModel.fg_transform expects.
"""
import json
import math
import sys
from pathlib import Path

import bpy
import numpy as np
from mathutils import Matrix, Vector

ROOT = Path(__file__).resolve().parents[2]
AC = ROOT / "game/aircraft/c208"
MODELS = AC / "models"
sys.path.insert(0, str(Path(__file__).resolve().parent))


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


class MeshData:
    """Vertices, faces (vertex index tuples), per-face UV tuples and material slot per face."""

    def __init__(self):
        self.v, self.f, self.uv, self.m = [], [], [], []

    def vert(self, p):
        self.v.append(tuple(float(c) for c in p))
        return len(self.v) - 1

    def face(self, idx, uvs=None, mat=0):
        self.f.append(tuple(idx))
        self.uv.append(tuple(uvs) if uvs is not None else tuple((0.0, 0.0) for _ in idx))
        self.m.append(mat)

    def grid(self, pts, uvs=None, mat=0, close_u=False, flip=False):
        """Quads over a grid of points pts[i][j] (i along u, j along v); uvs the same shape or None."""
        ni, nj = len(pts), len(pts[0])
        ids = [[self.vert(pts[i][j]) for j in range(nj)] for i in range(ni)]
        last = ni if close_u else ni - 1
        for i in range(last):
            i2 = (i + 1) % ni
            for j in range(nj - 1):
                q = [ids[i][j], ids[i2][j], ids[i2][j + 1], ids[i][j + 1]]
                u = None if uvs is None else [uvs[i][j], uvs[i2][j], uvs[i2][j + 1], uvs[i][j + 1]]
                if flip:
                    q.reverse()
                    u = None if u is None else u[::-1]
                self.face(q, u, mat)
        return ids

    def merge(self, other):
        base = len(self.v)
        self.v += other.v
        self.f += [tuple(i + base for i in f) for f in other.f]
        self.uv += other.uv
        self.m += other.m


def make_object(name, md, mats, smooth_deg=35.0, parent=None):
    me = bpy.data.meshes.new(name)
    me.from_pydata(md.v, [], md.f)
    uvl = me.uv_layers.new(name="UVMap")
    k = 0
    for poly, uvs in zip(me.polygons, md.uv):
        for li, uv in zip(poly.loop_indices, uvs):
            uvl.data[li].uv = uv
            k += 1
    for mat in mats:
        me.materials.append(mat)
    for poly, mi in zip(me.polygons, md.m):
        poly.material_index = mi
    me.validate(clean_customdata=False)
    me.update()
    if smooth_deg is not None:
        me.shade_smooth()
        me.set_sharp_from_angle(angle=math.radians(smooth_deg))
    else:
        me.shade_flat()
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    if parent is not None:
        ob.parent = parent
    return ob


_MATS = {}


def material(name, color=(0.8, 0.8, 0.8), rough=0.5, metal=0.0, image=None, emit=None, alpha=None, double=False):
    """A Principled material (cached by name); image = a bpy image for the base colour. Single-sided unless double:
    the glTF doubleSided flag follows use_backface_culling, and the cockpit view relies on the exterior shell's
    inner faces being culled."""
    if name in _MATS:
        return _MATS[name]
    m = bpy.data.materials.new(name)
    m.use_backface_culling = not double
    if hasattr(m, "use_nodes") and not m.use_nodes:
        m.use_nodes = True
    nt = m.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = metal
    if image is not None:
        t = nt.nodes.new("ShaderNodeTexImage")
        t.image = image
        nt.links.new(t.outputs["Color"], bsdf.inputs["Base Color"])
    if emit is not None:
        bsdf.inputs["Emission Color"].default_value = (*emit, 1.0)
        bsdf.inputs["Emission Strength"].default_value = 1.0
    if alpha is not None:
        bsdf.inputs["Alpha"].default_value = alpha
        if hasattr(m, "surface_render_method"):
            m.surface_render_method = "BLENDED"
    _MATS[name] = m
    return m


def atlas_uv(rect, size, s, t):
    """Blender UV of the point (s, t) in 0..1 inside a pixel rect [x, y, w, h] (rows down) of an atlas (W, H)."""
    x, y, w, h = rect
    return ((x + s * w) / size[0], 1.0 - (y + t * h) / size[1])


def empty(name, p1, p2, parent=None):
    """An empty at p1 with local +X along p1 -> p2 (the hinge or spin axis), like convert_c172p.add_pivot."""
    a, b = Vector(p1), Vector(p2)
    x = (b - a).normalized()
    up = Vector((0, 0, 1)) if abs(x.z) < 0.9 else Vector((1, 0, 0))
    y = up.cross(x).normalized()
    m = Matrix((x, y, x.cross(y))).transposed().to_4x4()
    m.translation = a
    e = bpy.data.objects.new(name, None)
    bpy.context.scene.collection.objects.link(e)
    if parent is not None:
        e.parent = parent
        bpy.context.view_layer.update()
        e.matrix_world = m
    else:
        e.matrix_world = m
    bpy.context.view_layer.update()
    return e


def reparent(obs, parent):
    bpy.context.view_layer.update()
    for o in obs:
        mw = o.matrix_world.copy()
        o.parent = parent
        o.matrix_world = mw


def triangles(objs=None):
    n = 0
    for o in objs or bpy.data.objects:
        if o.type == "MESH":
            n += sum(len(p.vertices) - 2 for p in o.data.polygons)
    return n


def export_glb(path):
    path.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=str(path), export_format="GLB", export_yup=True, export_apply=True,
                              export_cameras=False, export_lights=False, export_image_format="AUTO")


def _frame(axis):
    a = np.asarray(axis, float)
    a /= np.linalg.norm(a)
    ref = np.array((0, 0, 1.0)) if abs(a[2]) < 0.9 else np.array((1.0, 0, 0))
    u = np.cross(a, ref)
    u /= np.linalg.norm(u)
    return a, u, np.cross(a, u)


def lathe(md, centre, axis, profile, n, mat, cap_ends=False):
    """Revolve profile [(radius, offset along axis), ...] about axis through centre. Outward faces for a profile that
    runs from -axis to +axis over the outside."""
    a, u, v = _frame(axis)
    c = np.asarray(centre, float)
    rings = [[c + a * off + r * (math.cos(t) * u + math.sin(t) * v) for t in np.linspace(0, 2 * math.pi, n + 1)[:-1]]
             for r, off in profile]
    ids = [[md.vert(p) for p in rg] for rg in rings]
    for i in range(len(rings) - 1):
        for j in range(n):
            k = (j + 1) % n
            md.face([ids[i][j], ids[i][k], ids[i + 1][k], ids[i + 1][j]], None, mat)
    if cap_ends:
        for i, sg in ((0, -1), (len(rings) - 1, 1)):
            cc = md.vert(c + a * profile[i][1])
            for j in range(n):
                tri = [ids[i][j], ids[i][(j + 1) % n], cc]
                md.face(tri if sg > 0 else tri[::-1], None, mat)


def new_image(name, w, h, rgba):
    """A packed bpy image from a float array (h, w, 4) with row 0 at the TOP (numpy painting order)."""
    img = bpy.data.images.new(name, w, h, alpha=True)
    img.pixels.foreach_set(rgba[::-1].astype("float32").ravel())
    img.file_format = "PNG"
    img.pack()
    return img


def save_png(rgba, path, name="tmp"):
    """Write an (h, w, 4) float array (row 0 at the top) as an 8-bit PNG."""
    h, w = rgba.shape[:2]
    img = bpy.data.images.new(name, w, h, alpha=True)
    img.pixels.foreach_set(rgba[::-1].astype("float32").ravel())
    img.filepath_raw = str(path)
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)


def write_images(glb, ending):
    """Write the pictures of `glb` whose name ends in `ending` beside it as <glb>_<name>.png. Godot extracts a model's
    pictures only when they are new or it wrote them itself; the ones with their own import settings would stay old."""
    b = Path(glb).read_bytes()
    n = int.from_bytes(b[12:16], "little")
    doc = json.loads(b[20:20 + n])
    for im in doc.get("images", []):
        if im["name"].endswith(ending):
            v = doc["bufferViews"][im["bufferView"]]
            at = 28 + n + v.get("byteOffset", 0)
            Path(glb).with_name("%s_%s.png" % (Path(glb).stem, im["name"])).write_bytes(b[at:at + v["byteLength"]])
