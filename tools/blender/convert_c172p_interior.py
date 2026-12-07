"""Blender (4.x) headless: FlightGear c172p cockpit interior (GPL-2.0-or-later, c172p team)
-> game/aircraft/c172/models/interior.glb

Usage (repo root): blender -b --factory-startup --python tools/blender/convert_c172p_interior.py
Same frame as exterior.glb (FlightGear model frame, origin = JSBSim VRP). Includes the panel shell,
seats, levers and switches (c172p-interior.ac), both yokes and pilot pedals. Instrument faces are
NOT imported: the game draws live gauges at the real instrument positions. Pivots (yokes, throttle, mixture,
switches, trim wheel, parking brake, fuel selector ...): tools/blender/c172_interior_pivots.py, which also
re-pivots the committed glb on its own when the FlightGear sources are not at hand.
"""
import importlib
import re
import shutil
import sys
import types
from pathlib import Path

import bpy
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[2]
FG = ROOT / "data/raw/fg/c172p/Models"
OUT = ROOT / "game/aircraft/c172/models"
sys.modules["imp"] = types.SimpleNamespace(reload=importlib.reload)
sys.path.insert(0, str(ROOT / "data/raw/fg/addon/Blender-AC3D-4.0"))
sys.path.insert(0, str(Path(__file__).resolve().parent))
import io_scene_ac3d  # noqa: E402
import c172_interior_pivots  # noqa: E402

PARTS = [  # (file, offset in FG metres)
    ("Interior/Panel/c172p-panel/c172p-interior.ac", (0, 0, 0)),
    ("Interior/Yoke/yoke.ac", (0, 0, 0)),
    ("Interior/Pedals/pedals.ac", (-0.56, -0.24, -0.61)),
    ("Interior/Pedals/pedals.ac", (-0.56, 0.24, -0.61)),
]
DROP_PREFIX = ("DomeLight", "glass_panel", "wing", "LowVoltageLed")


def import_part(rel, off):
    before = set(bpy.data.objects)
    src = FG / rel
    # the AC3D importer only looks for textures beside the .ac, but FlightGear uses a texture-path:
    # import a copy placed in Models/ next to interior.png etc.
    if not all((src.parent / t).exists() for t in textures(src)):
        tmp = FG / ("_tmp_" + src.name)
        shutil.copy(src, tmp)
        src = tmp
    bpy.ops.import_scene.import_ac3d(filepath=str(src))
    new = [o for o in bpy.data.objects if o not in before]
    for o in new:
        if o.parent is None:
            o.location += Vector(off)


def textures(ac):
    return set(re.findall(r'^texture "([^"]+)"', ac.read_text(errors="ignore"), re.M))


def bake_world():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.parent_clear(type="CLEAR_KEEP_TRANSFORM")
    for o in list(bpy.data.objects):
        if o.type != "MESH" or o.name.startswith(DROP_PREFIX):
            bpy.data.objects.remove(o, do_unlink=True)
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)


def relink_images():
    """FlightGear finds textures via <texture-path>; point missing images at Models/."""
    for img in bpy.data.images:
        path = Path(bpy.path.abspath(img.filepath))
        if img.filepath and not path.exists():
            hits = list(FG.rglob(path.name))
            if hits:
                img.filepath = str(hits[0])
                img.reload()
            else:
                print("WARN texture not found", path.name)


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    io_scene_ac3d.register()
    for rel, off in PARTS:
        import_part(rel, off)
    relink_images()
    bake_world()
    c172_interior_pivots.apply_all()
    for mat in bpy.data.materials:
        b = mat.node_tree.nodes.get("Principled BSDF") if mat.use_nodes else None
        if b:
            b.inputs["Roughness"].default_value = 0.6
    OUT.mkdir(parents=True, exist_ok=True)
    c172_interior_pivots.export(OUT / "interior.glb")
    print("EXPORTED", OUT / "interior.glb", "objects", len(bpy.data.objects))


main()
