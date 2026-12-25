"""c208 exterior ambient occlusion: baked with Cycles into one map per atlas (fuselage, wing, tail) and wired to the glTF
occlusion slot, so Godot imports it as the material's ao_texture (sky and reflected light only; the sun has its own
shadows). Gives the contact shading real paint shows where parts meet: wing root on the cabin roof, the underside of the
wing over the fuselage, the cargo pod against the belly, strut and gear-leg roots, fin and stabiliser roots, around the
window frames. Same map on every graphics preset (a texture read, no pass).

bake(mats) after every part is built, before the export. Maps are half the atlas size (AO is soft), written as
models/exterior_<atlas>_ao.png by the Godot glb import (VRAM-compressed with mipmaps: their .import files).
"""
import bpy
import numpy as np

import c208_atlas as A

DIST_M = 0.9            # occluders farther than this do not darken (contact shading, not whole-sky occlusion)
SAMPLES = 96
MARGIN_PX = 12           # islands bleed outwards so mipmaps never fetch the unbaked gaps
FLOOR = 0.22             # darkest value kept (deep slots would turn black under the sky light)
SIZE = {"fuse": (A.FUSE[0] // 2, A.FUSE[1] // 2), "wing": (A.WING[0] // 2, A.WING[1] // 2), "tail": (A.TAIL[0] // 2, A.TAIL[1] // 2)}
NAME = {"fuse": "fuselage_ao", "wing": "wing_ao", "tail": "tail_ao"}
SKIP = ("propeller",)    # spins: no blade shadows painted on the cowl


def _settings_group():
    """The glTF exporter's 'glTF Material Output' node group (its Occlusion input becomes occlusionTexture)."""
    name = "glTF Material Output"
    if name in bpy.data.node_groups:
        return bpy.data.node_groups[name]
    g = bpy.data.node_groups.new(name, "ShaderNodeTree")
    g.interface.new_socket("Occlusion", socket_type="NodeSocketFloat")
    return g


def _world():
    sc = bpy.context.scene
    if sc.world is None:
        sc.world = bpy.data.worlds.new("bake_world")
    sc.world.light_settings.distance = DIST_M


def _joined(objs):
    """A copy of all the objects as one mesh, in place."""
    copies = []
    for o in objs:
        c = o.copy()
        c.data = o.data.copy()
        c.parent = None
        c.matrix_world = o.matrix_world.copy()
        bpy.context.scene.collection.objects.link(c)
        copies.append(c)
    bpy.ops.object.select_all(action="DESELECT")
    for c in copies:
        c.select_set(True)
    bpy.context.view_layer.objects.active = copies[0]
    bpy.ops.object.join()
    return copies[0]


def bake(mats):
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = SAMPLES
    _world()
    targets = {k: mats[k] for k in SIZE}
    imgs, nodes = {}, []
    for k, mat in targets.items():
        w, h = SIZE[k]
        img = bpy.data.images.new(NAME[k], w, h, alpha=False)
        img.colorspace_settings.name = "Non-Color"
        imgs[k] = img
    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    use = [o for o in meshes if any(s.material in targets.values() for s in o.material_slots)]
    whole = _joined(use)  # one mesh: a bake of several objects lets each one's margin overwrite its neighbours' islands
    hidden = [o for o in meshes if o.name in SKIP or o in use]
    for o in hidden:
        o.hide_render = True
    dummy = bpy.data.images.new("ao_dummy", 8, 8, alpha=False)
    for mat in {s.material for o in use for s in o.material_slots if s.material is not None}:
        nt = mat.node_tree
        n = nt.nodes.new("ShaderNodeTexImage")
        key = next((k for k, m in targets.items() if m == mat), None)
        n.image = imgs[key] if key else dummy  # the bake writes into the active image node of each material
        nt.nodes.active = n
        nodes.append((mat, n, key))
    bpy.ops.object.select_all(action="DESELECT")
    whole.select_set(True)
    bpy.context.view_layer.objects.active = whole
    bpy.ops.object.bake(type="AO", margin=MARGIN_PX, use_clear=True)
    for o in hidden:
        o.hide_render = False
    bpy.data.objects.remove(whole)
    group = _settings_group()
    for mat, n, key in nodes:
        nt = mat.node_tree
        if key is None:
            nt.nodes.remove(n)
            continue
        img = imgs[key]
        px = np.empty(img.size[0] * img.size[1] * 4, np.float32)
        img.pixels.foreach_get(px)
        px = px.reshape(-1, 4)
        ao = np.maximum(px[:, 0], FLOOR)
        px[:, 0] = px[:, 1] = px[:, 2] = ao
        px[:, 3] = 1.0
        img.pixels.foreach_set(px.ravel())
        img.file_format = "PNG"
        img.pack()
        sep = nt.nodes.new("ShaderNodeSeparateColor")
        nt.links.new(n.outputs["Color"], sep.inputs["Color"])
        out = nt.nodes.new("ShaderNodeGroup")
        out.node_tree = group
        nt.links.new(sep.outputs["Red"], out.inputs["Occlusion"])
        print("AO %-10s %dx%d mean %.3f min %.3f" % (NAME[key], img.size[0], img.size[1], float(ao.mean()), float(ao.min())))
    bpy.data.images.remove(dummy)
