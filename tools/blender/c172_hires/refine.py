"""High-detail C172 exterior: Blender -b --factory-startup --python tools/blender/c172_hires/refine.py [-- <out.glb>]"""
import os
import subprocess
import sys
import tempfile

import bpy

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HERE, os.path.join(HERE, "../hires")]
import caps  # noqa: E402
import incidence  # noqa: E402
import parts  # noqa: E402
import pins  # noqa: E402
import skins  # noqa: E402
import span  # noqa: E402

ROOT = os.path.abspath(os.path.join(HERE, "../../.."))
GLB = "game/aircraft/c172/models/exterior.glb"
COARSE = "3a9e0b2"  # the last revision with the coarse model
DROP = ("glas_interior", "glas_interior_back", "rightwindow_interior", "leftwindow_interior", "glas_back_interior_left_side",
        "glas_back_interior_right_side", "glas_front_interior_right_side", "glas_front_interior_left_side")


def coarse():
    path = os.path.join(tempfile.mkdtemp(), "coarse.glb")
    with open(path, "wb") as f:
        subprocess.run(["git", "-C", ROOT, "show", COARSE + ":" + GLB], stdout=f, check=True)
    return path


# end caps (part, axis, cut at, height, leading and trailing edge drawn in): the coarse tips were flat or pointed facets
CAPS = (("vstab.001", 2, 1.945, 0.075, 0.045, 0.0), ("rudder_1", 2, 1.925, 0.070, 0.02, 0.05),
        ("hstab", 1, 1.655, 0.070, 0.06, 0.0), ("hstab", 1, -1.655, -0.070, 0.06, 0.0),
        ("elevatorright", 1, 1.655, 0.070, 0.0, 0.05), ("elevatorleft", 1, -1.655, -0.070, 0.0, 0.05))
TAIL_UV = (1518 / 2048, 1 - 1290 / 2048)  # clean white of the tail atlas's body-paint mask


def thin(o, ratio):
    """Fewer triangles for parts nobody sees up close (the seat rails under the cabin had 12,800)."""
    d = o.modifiers.new("thin", "DECIMATE")
    d.ratio = ratio


def main(dst=None):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=coarse())
    bpy.context.view_layer.update()
    for n in DROP:
        bpy.data.objects.remove(bpy.data.objects[n])
    ob = bpy.data.objects
    for name, axis, at, h, le, te in CAPS:
        caps.round_end(ob[name], axis, at - parts.ORIGIN[axis], h, TAIL_UV, le, te)
    parts.build(bpy)
    done = {o.name for o in ob if o.type == "MESH" and any(m.name.startswith("c172_") for m in o.data.materials)}
    for n in ("SeatMounts.0", "SeatMounts.1", "SeatMounts.2", "TieDownLeft", "TieDownRight", "TieDownTail", "ruddercablelefthinge",
              "ruddercablerighthinge"):
        thin(ob[n], 0.22)
    cowl = [ob["fuselage_cowling"], ob["fuselage_cowling_top"]]
    joint = {"cowl": pins.cap(0.03, [ob["fuselage"]], parts.ORIGIN), "body": pins.cap(0.03, cowl, parts.ORIGIN)}
    print("SKIN body", *skins.refine([ob[n] for n in skins.BODY], cap=joint["body"]))
    print("SKIN wing", *skins.refine([ob[n] for n in skins.WING], span=1))
    done |= set(skins.BODY + skins.WING)
    for o in [o for o in ob if o.type == "MESH" and o.name not in done]:
        if o.name.startswith(("SeatMounts", "VHF", "TieDown", "ruddercable", "Beacon")):
            continue
        print("PART", o.name, *skins.refine([o], cap=joint["cowl"] if o in cowl else 0.03))
    print("SPAN", span.narrow(bpy), "vertices drawn in")
    print("INCIDENCE", incidence.settle(bpy), "vertices turned or lifted")
    bpy.ops.export_scene.gltf(filepath=dst or os.path.join(ROOT, GLB), export_format="GLB", export_yup=True, export_apply=True,
                              export_cameras=False, export_lights=False, export_image_format="AUTO")


main(*(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []))
