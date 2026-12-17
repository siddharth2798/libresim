"""Cessna 208B Grand Caravan EX exterior (original, scripted): game/aircraft/c208/models/exterior.glb,
models/exterior_pivots.json and the livery masks game/aircraft/c208/livery/<atlas>_<region>.png.

    /Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup --python tools/blender/c208_exterior.py

Parts: c208_fuselage.py (skin, cowl, windows, exhaust stacks, cargo pod), c208_wing.py, c208_tail.py, c208_gear.py
(gear, propeller), c208_details.py (antennas, light lenses); paint and masks c208_paint.py; shape numbers c208_shape.py.
Frame: c208_shape.py header (x aft from the POH datum, y right, z up from the ground; model.origin_m = [0, 0, 0]).
Prints the triangle count, the overall size and a ray check of face orientation (hits on back faces per object).
"""
import json
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

import bpy  # noqa: E402
import numpy as np  # noqa: E402
from mathutils import Vector  # noqa: E402

import c208_ao  # noqa: E402
import c208_details  # noqa: E402
import c208_fuselage  # noqa: E402
import c208_gear  # noqa: E402
import c208_lib as L  # noqa: E402
import c208_paint  # noqa: E402
import c208_tail  # noqa: E402
import c208_wing  # noqa: E402

LIVERY = L.AC / "livery"
# drive and sign per pivot (aircraft.json model.surfaces carries the same)
DRIVES = {"aileron_L": ("aileron", 1), "aileron_R": ("aileron", -1), "elevator_L": ("elevator", -1),
          "elevator_R": ("elevator", -1), "trim_L": ("pitch_trim", 1), "trim_R": ("pitch_trim", 1), "rudder": ("rudder", -1),
          "flap_L": ("flap_deg", 1), "flap_R": ("flap_deg", 1), "steer_nose": ("nose_steer_deg", -1),
          "wheel_nose": ("wheel_nose_rad", 1), "wheel_main_L": ("wheel_main_l_rad", 1), "wheel_main_R": ("wheel_main_r_rad", 1),
          "prop": ("propeller", -1)}


def textures():
    """Paint the atlases, write the masks, return {atlas: bpy image} and the luma table."""
    LIVERY.mkdir(parents=True, exist_ok=True)
    imgs, lumas = {}, {}
    for name, (rgb, masks) in c208_paint.paint().items():
        rgba = np.concatenate([np.clip(rgb, 0, 1), np.ones(rgb.shape[:2] + (1,))], 2)
        imgs[name] = L.new_image(name, rgb.shape[1], rgb.shape[0], rgba)
        for region, m in masks.items():
            q = np.round(np.clip(m, 0, 1) * 255) / 255
            L.save_png(np.stack([q, q, q, np.ones_like(q)], 2), LIVERY / ("%s_%s.png" % (name, region)), "mask")
            lumas["%s_%s" % (name, region)] = c208_paint.luma(rgb, q)
    return imgs, lumas


def materials(imgs):
    m = L.material
    return {
        "fuse": m("c208_fuselage", rough=0.32, image=imgs["fuselage"]),
        "wing": m("c208_wing", rough=0.36, image=imgs["wing"]),
        "tail": m("c208_tail", rough=0.34, image=imgs["tail"]),
        "glass": m("c208_glass", (0.3, 0.35, 0.38), rough=0.05, alpha=0.25),
        "seal": m("c208_seal", (0.035, 0.035, 0.04), rough=0.7),
        "tint": m("c208_window_tint", (0.025, 0.03, 0.035), rough=0.08, metal=0.2),
        "black": m("c208_black", (0.03, 0.03, 0.03), rough=0.6, double=True),
        "metal": m("c208_metal", (0.55, 0.56, 0.58), rough=0.35, metal=0.9),
        "exhaust": m("c208_exhaust", (0.42, 0.36, 0.30), rough=0.45, metal=0.85),
        "tyre": m("wheel_mat", (0.045, 0.045, 0.048), rough=0.85),
        "hub": m("c208_hub", (0.72, 0.72, 0.74), rough=0.4, metal=0.6),
        "prop": m("c208_prop", (0.04, 0.04, 0.04), rough=0.55, double=True),
        "prop_tip": m("c208_prop_tip", (0.92, 0.92, 0.9), rough=0.5, double=True),
        "spinner": m("c208_spinner", (0.9, 0.9, 0.9), rough=0.22, metal=0.1),
        "fuse_white": m("c208_white", (0.9, 0.9, 0.895), rough=0.35, double=True),
        "lens": m("c208_lens", (0.85, 0.87, 0.9), rough=0.08),
        "lens_red": m("c208_lens_red", (0.75, 0.05, 0.04), rough=0.1),
        "lens_green": m("c208_lens_green", (0.05, 0.6, 0.2), rough=0.1),
    }


def ray_check(objs):
    """Rays from a sphere round the aircraft: share of hits on back faces per object (should be ~0)."""
    dg = bpy.context.evaluated_depsgraph_get()
    rng = np.random.default_rng(3)
    stats = {}
    centre = Vector((6.5, 0.0, 2.0))
    for _ in range(6000):
        d = rng.normal(size=3)
        d /= np.linalg.norm(d)
        o = centre + Vector(d * 14.0)
        tgt = centre + Vector((rng.uniform(-6, 6), rng.uniform(-8, 8), rng.uniform(-1.8, 2.6)))
        ray = (tgt - o).normalized()
        hit, loc, nrm, idx, ob, _ = bpy.context.scene.ray_cast(dg, o, ray)
        if not hit:
            continue
        s = stats.setdefault(ob.name, [0, 0])
        s[0] += 1
        s[1] += 1 if nrm.dot(ray) > 0 else 0
    bad = {k: "%d/%d" % (v[1], v[0]) for k, v in sorted(stats.items()) if v[1] > 0.05 * v[0]}
    print("RAY CHECK hits per object:", {k: v[0] for k, v in sorted(stats.items())})
    print("RAY CHECK back-face hits (over 5 %):", bad or "none")


def bounds(objs):
    pts = [o.matrix_world @ Vector(c) for o in objs if o.type == "MESH" for c in o.bound_box]
    lo = [min(p[i] for p in pts) for i in range(3)]
    hi = [max(p[i] for p in pts) for i in range(3)]
    print("BOUNDS x %.3f..%.3f (length %.3f)  y %.3f..%.3f (span %.3f)  z %.3f..%.3f (height %.3f)" % (
        lo[0], hi[0], hi[0] - lo[0], lo[1], hi[1], hi[1] - lo[1], lo[2], hi[2], hi[2] - lo[2]))


def main():
    L.reset()
    imgs, lumas = textures()
    mats = materials(imgs)
    objs = c208_fuselage.build(mats)
    piv = {}
    for mod in (c208_wing, c208_tail, c208_gear):
        o, p = mod.build(mats)
        objs += o
        piv.update(p)
    objs += c208_details.build(mats)
    bpy.context.view_layer.update()
    c208_ao.bake(mats)  # contact shading per atlas, the glTF occlusion map (c208_ao.py)
    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    for o in meshes:
        print("TRIS %-22s %6d" % (o.name, L.triangles([o])))
    print("TRIS TOTAL", L.triangles(meshes))
    bounds(meshes)
    ray_check(meshes)
    print("LUMAS", json.dumps(lumas))
    out = {"_note": "generated by tools/blender/c208_exterior.py; frame = model frame (x aft from the POH datum, y right, z up "
                    "from the ground, m). Each pivot_<name> turns about its own +X = p1 -> p2."}
    for k, v in piv.items():
        d = DRIVES.get(k, ("", 1))
        out[k] = {"drive": d[0], "sign": d[1], **v}
    L.MODELS.mkdir(parents=True, exist_ok=True)
    (L.MODELS / "exterior_pivots.json").write_text(json.dumps(out, indent=1) + "\n")
    L.export_glb(L.MODELS / "exterior.glb")
    print("EXPORTED", L.MODELS / "exterior.glb")


main()
