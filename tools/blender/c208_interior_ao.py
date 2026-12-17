"""Baked ambient occlusion for the c208 interior (called by c208_interior.py before export).

Every opaque cockpit mesh is unwrapped into one shared UV atlas (Smart UV project over all of them at once, so the
islands are packed together) and Cycles bakes ambient occlusion into it. The image is wired to each material's glTF
occlusion input (a "glTF Material Output" group node), so Godot imports it as the material's ao_texture: the sky's
ambient light no longer floods the footwell, the space under the glareshield, the gaps between keys and the seat
creases, and the cabin reads as a closed room lit through its windows. Screens and the standby dial faces keep their
own UVs (the displays are drawn into them) and get no occlusion. The same image carries grime (G) and edge wear (B)
masks, and every baked object gets a second UV layer in metres for the tiling detail maps (c208_interior_masks.py).

AO_DIST: occluders farther than this do not count. 2.5 m, about the cabin's width and height: the map is close to the
sky each texel sees through the windows (the cabin shell has the window holes), so the cockpit reads as a room lit
from its windows instead of a box lit evenly by a blue sky (0.9 m only darkened corners and left walls and floor
white). FLOOR lifts the darkest texels so a closed corner still gets some bounced light.
"""
import math

import bpy
import numpy as np

import c208_interior_masks as M

SIZE = 2048
AO_DIST = 2.5
SAMPLES = 256
BLUR_PX = 3           # masked box blur (2 passes) against the bake's grain and texel steps; islands are 6 px apart
ISLAND_MARGIN = 0.003
FLOOR = 0.32          # the cream headliner and walls read as a lit room, not a dark box (G1000 Caravan reference)
GAMMA = 0.75
IMAGE = "c208_interior_ao"
SKIP_MATS = ("c208_ck_screen",)


def targets():
    out = []
    for o in bpy.data.objects:
        if o.type != "MESH" or not o.data.polygons:
            continue
        if o.name.startswith(("screen_", "face_")):
            continue
        out.append(o)
    return out


def _materials(obs):
    seen = {}
    for o in obs:
        for m in o.data.materials:
            if m is not None and m.name not in SKIP_MATS:
                seen[m.name] = m
    return list(seen.values())


def unwrap(obs):
    """One atlas for all `obs`: their first UV layer is replaced (these materials have no textures of their own)."""
    bpy.ops.object.select_all(action="DESELECT")
    for o in obs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(55.0), island_margin=ISLAND_MARGIN, area_weight=0.0,
                             correct_aspect=True, scale_to_bounds=False)
    bpy.ops.uv.select_all(action="SELECT")  # smart project filled under half the square: repack to fill it
    bpy.ops.uv.pack_islands(udim_source="CLOSEST_UDIM", rotate=True, scale=True, margin_method="FRACTION",
                            margin=ISLAND_MARGIN)
    bpy.ops.object.mode_set(mode="OBJECT")


def _gpu():
    prefs = bpy.context.preferences.addons["cycles"].preferences
    for kind in ("METAL", "OPTIX", "CUDA", "HIP", "ONEAPI"):
        try:
            prefs.compute_device_type = kind
        except TypeError:
            continue
        prefs.get_devices()
        devs = [d for d in prefs.devices if d.type == kind]
        if devs:
            for d in prefs.devices:
                d.use = True
            return "GPU"
    return "CPU"


def bake(obs):
    """Bake AO for `obs` into a new image; returns it (pixels post-processed, packed for the glb)."""
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = _gpu()
    sc.cycles.samples = SAMPLES
    if sc.world is None:
        sc.world = bpy.data.worlds.new("ao_world")
    sc.world.light_settings.distance = AO_DIST
    img = bpy.data.images.new(IMAGE, SIZE, SIZE, alpha=False)
    mats = _materials(obs)
    for m in mats:
        nt = m.node_tree
        tex = nt.nodes.new("ShaderNodeTexImage")
        tex.name = "ao_bake"
        tex.image = img
        tex.interpolation = "Linear"
        nt.nodes.active = tex
    bpy.ops.object.select_all(action="DESELECT")
    for o in obs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]
    bpy.ops.object.bake(type="AO", margin=6, margin_type="EXTEND", use_clear=True)
    px = np.empty(SIZE * SIZE * 4, dtype=np.float32)
    img.pixels.foreach_get(px)
    raw = px[0::4].reshape(SIZE, SIZE)
    print("AO RAW mean %.3f min %.3f" % (float(raw.mean()), float(raw.min())))
    valid = (raw > 1e-3).astype(np.float32)
    ao = _soften(raw, valid)
    ao = FLOOR + (1.0 - FLOOR) * np.clip(ao, 0.0, 1.0) ** GAMMA
    grime, wear = M.masks(obs, mats, ao, valid, lambda x, w, r: _soften(x, w, r=r))
    px[0::4], px[1::4], px[2::4], px[3::4] = ao.ravel(), grime.ravel(), wear.ravel(), 1.0
    img.pixels.foreach_set(px)
    img.file_format = "PNG"
    img.pack()
    _wire(mats, img)
    return img


def _box(x, r):
    """Box filter of half-width r along both axes (edges clamped), by running sums."""
    for ax in (0, 1):
        p = np.pad(x, [(r + 1, r) if i == ax else (0, 0) for i in (0, 1)], mode="edge")
        c = np.cumsum(p, axis=ax, dtype=np.float64)
        n = x.shape[ax]
        hi = np.take(c, np.arange(2 * r + 1, 2 * r + 1 + n), axis=ax)
        lo = np.take(c, np.arange(n), axis=ax)
        x = ((hi - lo) / (2 * r + 1)).astype(np.float32)
    return x


def _soften(ao, mask, passes=2, r=BLUR_PX):
    """Blur only inside the baked islands (mask): the unbaked black between them never leaks into their edges."""
    a, w = ao * mask, mask
    for _ in range(passes):
        a, w = _box(a, r), _box(w, r)
    return np.where(w > 1e-4, a / np.maximum(w, 1e-4), ao)


def _wire(mats, img):
    """Image -> red channel -> the glTF Material Output group's Occlusion input in every baked material."""
    from io_scene_gltf2.blender.com.material_helpers import create_settings_group, get_gltf_node_name
    name = get_gltf_node_name()
    grp = bpy.data.node_groups.get(name) or create_settings_group(name)
    for m in mats:
        nt = m.node_tree
        tex = nt.nodes["ao_bake"]
        sep = nt.nodes.new("ShaderNodeSeparateColor")
        out = nt.nodes.new("ShaderNodeGroup")
        out.node_tree = grp
        nt.links.new(tex.outputs["Color"], sep.inputs["Color"])
        nt.links.new(sep.outputs["Red"], out.inputs["Occlusion"])


def run():
    obs = targets()
    unwrap(obs)
    M.detail_uv(obs)
    img = bake(obs)
    print("AO BAKED", len(obs), "objects", img.size[0], "px")
    return img
