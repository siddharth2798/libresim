"""Check renders of the c208 glbs with Blender's own renderer (EEVEE), and the start-screen preview.

    Blender -b --factory-startup --python tools/blender/c208_render.py -- [--out DIR] [--views a,b] [--preview]
        [--interior] [--pose flaps=30,aileron=15,elevator=-15,rudder=20,steer=20]

Views are model-frame camera positions (x aft, y right, z up) looking at a target. --preview writes
game/aircraft/c208/preview.jpg (1680 x 350, side-on, transparent sky replaced by the start-screen grey).
"""
import math
import sys
from pathlib import Path

import bpy
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[2]
AC = ROOT / "game/aircraft/c208"
VIEWS = {
    "front34": ((-6.5, -9.0, 4.2), (5.5, 0.0, 1.9), 40),
    "side": ((6.4, -26.0, 2.3), (6.4, 0.0, 2.3), 30),
    "top": ((6.4, 0.0, 30.0), (6.4, 0.0, 2.0), 32),
    "front": ((-18.0, 0.0, 2.2), (4.0, 0.0, 2.2), 38),
    "rear34": ((20.0, 9.0, 5.0), (7.0, 0.0, 2.2), 38),
    "nose": ((-2.5, -3.6, 2.4), (1.4, 0.0, 1.6), 45),
    "tail": ((15.5, -4.5, 4.6), (11.6, 0.0, 3.0), 45),
    "under": ((4.0, -6.0, -1.5), (5.5, 0.0, 1.5), 50),
    "gear": ((3.0, -5.5, 0.6), (4.6, 0.0, 0.6), 45),
    "cockpit": ((4.35, -0.38, 2.02), (2.6, -0.38, 1.75), 75),
    "cockpit_wide": ((4.6, -0.1, 2.05), (2.8, 0.0, 1.70), 80),
    "pedestal": ((4.25, -0.12, 1.85), (3.75, 0.0, 1.42), 60),
    "lower_panel": ((4.0, 0.0, 1.95), (3.25, 0.0, 1.35), 60),
    "pilot": ((4.30, -0.42, 2.28), (3.55, -0.30, 1.78), 70),
    "left_side": ((4.30, -0.30, 2.20), (4.10, -0.90, 1.70), 75),
    "cabin": ((3.3, 0.0, 1.9), (8.0, 0.0, 1.7), 80),
    "glass": ((1.2, -1.2, 2.9), (3.8, -0.2, 2.1), 50),
}
POSE = {"flaps": "flap", "aileron": "aileron", "elevator": "elevator", "rudder": "rudder", "steer": "steer_nose"}


def args():
    a = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    out = {"out": str(ROOT / "review_screenshots/c208"), "views": "front34,side,top", "preview": False, "interior": False, "pose": ""}
    for i, k in enumerate(a):
        if k in ("--preview", "--interior"):
            out[k[2:]] = True
        elif k.startswith("--") and i + 1 < len(a):
            out[k[2:]] = a[i + 1]
    return out


def scene(interior):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(AC / "models/exterior.glb"))
    if interior:
        bpy.ops.import_scene.gltf(filepath=str(AC / "models/interior.glb"))
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_EEVEE" if "BLENDER_EEVEE" in [e.identifier for e in bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items] else "BLENDER_EEVEE_NEXT"
    w = bpy.data.worlds.new("w")
    sc.world = w
    w.use_nodes = True
    bg = w.node_tree.nodes["Background"]
    bg.inputs[0].default_value = (0.55, 0.62, 0.72, 1)
    bg.inputs[1].default_value = 0.9
    sun = bpy.data.lights.new("sun", "SUN")
    sun.energy = 3.5
    so = bpy.data.objects.new("sun", sun)
    so.rotation_euler = (math.radians(50), math.radians(10), math.radians(-35))
    sc.collection.objects.link(so)
    me = bpy.data.meshes.new("ground")
    me.from_pydata([(-400, -400, 0), (400, -400, 0), (400, 400, 0), (-400, 400, 0)], [], [(0, 1, 2, 3)])
    g = bpy.data.objects.new("ground", me)
    gm = bpy.data.materials.new("ground")
    gm.diffuse_color = (0.35, 0.36, 0.34, 1)
    me.materials.append(gm)
    sc.collection.objects.link(g)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    sc.collection.objects.link(cam)
    sc.camera = cam
    return sc, cam, g


def pose(spec):
    for item in filter(None, spec.split(",")):
        k, v = item.split("=")
        for o in bpy.data.objects:
            if o.name.startswith("pivot_" + POSE.get(k, k)):
                o.rotation_mode = "QUATERNION"
                from mathutils import Quaternion
                o.rotation_quaternion = o.rotation_quaternion @ Quaternion((1, 0, 0), math.radians(float(v)))


def shoot(sc, cam, name, eye, tgt, fov, out, res=(1280, 720)):
    cam.location = Vector(eye)
    cam.rotation_euler = (Vector(tgt) - Vector(eye)).to_track_quat("-Z", "Y").to_euler()
    cam.data.angle = math.radians(fov)
    cam.data.clip_start = 0.02
    sc.render.resolution_x, sc.render.resolution_y = res
    sc.render.filepath = str(out)
    bpy.ops.render.render(write_still=True)
    print("RENDERED", name, out)


def main():
    a = args()
    sc, cam, ground = scene(a["interior"])
    pose(a["pose"])
    out = Path(a["out"])
    out.mkdir(parents=True, exist_ok=True)
    if a["preview"]:  # 3/4 front view like the other aircraft's start-screen strips
        sc.world.node_tree.nodes["Background"].inputs[0].default_value = (0.62, 0.72, 0.88, 1)
        sc.render.image_settings.file_format = "JPEG"
        sc.render.image_settings.quality = 88
        shoot(sc, cam, "preview", (-7.0, 19.0, 6.8), (5.2, 0.0, 2.6), 68.0, AC / "preview.jpg", (1680, 350))
        return
    for v in a["views"].split(","):
        eye, tgt, fov = VIEWS[v]
        shoot(sc, cam, v, eye, tgt, fov, out / ("%s.png" % v))


main()
