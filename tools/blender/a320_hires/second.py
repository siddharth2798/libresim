"""The second detail pass, called by refine.py: door gaps, skin waviness, fairing lip, cabin, landing gear and decals."""
import importlib.util
import os
from types import SimpleNamespace

import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

import bio
import cabin
import doors
import fairing
import gear
import make
import wavy
import wheels

FLAT = {  # name: (linear colour, roughness, metallic)
    "a320_seal": ((.030, .031, .033), .75, 0), "a320_recess": ((.20, .205, .21), .55, .2),
    "a320_shade": ((.55, .54, .51), .75, 0), "a320_cabin_side": ((.20, .195, .185), .8, 0), "a320_cabin_dark": ((.028, .028, .032), .9, 0),
    "a320_cabin_seat": ((.055, .075, .13), .85, 0), "a320_cabin_cover": ((.42, .41, .38), .85, 0), "a320_cabin_light": ((.24, .23, .21), .8, 0),
    "a320_pipe": ((.50, .51, .53), .35, .8), "a320_hose": ((.045, .046, .05), .65, 0), "a320_placard": ((.62, .61, .55), .5, 0),
    "a320_carbon": ((.055, .054, .056), .7, .1), "a320_tyre_text": ((.11, .108, .105), .7, 0), "a320_gear_paint": ((.66, .67, .68), .42, 0)}


def skin_pass(q, N, skin):
    """Cuts the door gaps and adds the waviness; returns (mesh, normals, door outlines)."""
    lines = [doors.Outline(d, skin) for d in doors.DOORS]
    q, N = doors.cut(q, N, lines)
    return *wavy.apply(q, N), lines


def context(skin, layers, trim):
    """What the part builders and decals.py get; see the attributes set here."""
    trees = {}

    def node(name):
        return bpy.data.objects[name]

    def reach(name, origin, direction, far=2.0):
        """Where a ray meets an existing node (aircraft frame), or None."""
        if name not in trees:
            o = node(name)
            P = np.empty(len(o.data.vertices) * 3)
            o.data.vertices.foreach_get("co", P)
            trees[name] = BVHTree.FromPolygons(bio.points_world(o, P.reshape(-1, 3)).tolist(), [f.vertices[:] for f in o.data.polygons])
        p = trees[name].ray_cast(Vector(origin), Vector(direction), far)[0]
        return None if p is None else np.array(p)

    def painted(name, part, crease=40):
        """A part standing on the skin that wears the skin's own paint: its UVs are those of the skin below each point."""
        P, F = part
        def under(p):
            """The skin right below p: straight in from the fuselage's axis, so the belly is found too."""
            d = np.array([0, p[1], p[2] - fairing.AXIS_Z])
            d /= np.linalg.norm(d)
            return skin.ray(p + .03 * d, -d)[2]
        uv = np.array([under(p) for p in P])
        return make.new_object(name, part, node("body").data.materials[0], crease, None, uv, layers)
    mats = {n: make.material(n, *v) for n, v in FLAT.items()}
    mats["a320_trim"] = trim
    for m in bpy.data.materials:
        mats.setdefault(m.name, m)
    return SimpleNamespace(skin=skin, ray=skin.ray, at=skin.at, materials=mats, new_object=make.new_object, painted=painted, node=node,
                           reach=reach, uv_layers=layers, doors=doors.DOORS, fairing=fairing.HALF, text=__import__("solids").text)


def add_parts(ctx, lines):
    doors.add(ctx, lines)
    aft = next(o for o in lines if o.d["id"] == "CA")
    ctx.painted("detail_fairing_lip", fairing.lip(ctx.skin, lambda p: p[1] > 0 and abs(p[0] - aft.edge()[:, 0].min()) < .03), 50)
    cabin.add(ctx)
    for side, tag in ((-1, "L"), (1, "R")):
        gear.main_leg(ctx, side, tag)
    gear.nose_leg(ctx)
    wheels.add_main(ctx)
    wheels.add_nose(ctx)
    path = os.path.join(os.path.dirname(os.path.abspath(__file__)), "decals.py")
    if os.path.exists(path) and not os.environ.get("A320_NO_DECALS"):       # set it to look at the bare geometry
        spec = importlib.util.spec_from_file_location("decals", path)
        mod = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(mod)
        mod.add(ctx)
