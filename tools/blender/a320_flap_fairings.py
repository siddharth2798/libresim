"""Split the flap track fairings ("canoes") and the pylons' aft fairings out of the static body so they move with the flaps.

Blender -b --factory-startup --python tools/blender/a320_flap_fairings.py
Upstream animates FairingL1..3 / FairingR1..3 (A320-216.ac) and EngineFairingL / R (CFM56.ac) on the flap position:
their aft end drops as the flaps run out (a320_hinges.py FAIRING_MAP_*). convert_a320.py had merged them into `body`,
so the extended flaps passed through them. This finds each fairing's faces in `body` by position (its upstream
vertices, read with ac3d_parse.py from data/raw), separates them into a mesh named after the upstream object,
hangs that under a new `pivot_fairing_<side><n>` and writes the pivots (and the flaps' Fowler "slide") into
exterior_pivots.json. A fresh convert_a320.py builds the same pivots from a320_hinges.py. Idempotent (skips when
the pivots exist); restores the glb if an existing pivot_* moves or a fairing is not found whole.
"""
import json
import math
import shutil
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Vector, kdtree

sys.path.insert(0, str(Path(__file__).resolve().parent))
import a320_hinges as H  # noqa: E402
import a320_scene as S  # noqa: E402
import ac3d_parse as ac  # noqa: E402

GLB = S.ROOT / "game/aircraft/a320/models/exterior.glb"
PIVOTS = S.ROOT / "game/aircraft/a320/models/exterior_pivots.json"
RAW = S.ROOT / "data/raw/fg/a320/Models/Fuselage/res"
BAK = Path("/tmp/exterior.glb.fairings.bak")
TOL = 2e-3  # m: a body vertex this close to an upstream fairing vertex belongs to it


def upstream_points(names):
    """{object name: [Vector]} in the FlightGear model frame (== Blender world after the glTF import)."""
    out = {}
    for f in ("A320-216.ac", "CFM56.ac"):
        _mats, root = ac.parse(RAW / f)
        for o, vs in ac.walk(root):
            if o.name in names:
                out[o.name] = [Vector((x, -z, y)) for (x, y, z) in vs]
    return out


def split(body, name, pts):
    """Separate the body faces whose corners all lie on the upstream object's vertices; -> the new object."""
    mw = body.matrix_world
    tree = kdtree.KDTree(len(pts))
    for i, p in enumerate(pts):
        tree.insert(p, i)
    tree.balance()
    bm = bmesh.new()
    bm.from_mesh(body.data)
    on = [tree.find(mw @ v.co)[2] <= TOL for v in bm.verts]
    picked = 0
    for fc in bm.faces:
        fc.select = all(on[v.index] for v in fc.verts)
        picked += fc.select
    for v in bm.verts:
        v.select = False
    bm.to_mesh(body.data)
    bm.free()
    if picked == 0:
        return None, 0
    bpy.ops.object.select_all(action="DESELECT")
    body.select_set(True)
    bpy.context.view_layer.objects.active = body
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_mode(type="FACE")
    bpy.ops.mesh.separate(type="SELECTED")
    bpy.ops.object.mode_set(mode="OBJECT")
    new = [o for o in bpy.context.selected_objects if o != body][0]
    new.name = name
    new.data.name = name
    return new, picked


def main():
    shutil.copy2(GLB, BAK)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(GLB))
    fair = {k: h for k, h in H.HINGES.items() if k.startswith("fairing_")}
    if all(("pivot_" + k) in bpy.data.objects for k in fair):
        print("FAIRINGS ALREADY SPLIT")
        return
    before = {o.name: o.matrix_world.copy() for o in bpy.data.objects if o.name.startswith("pivot_")}
    body = bpy.data.objects["body"]
    pts = upstream_points({h["objs"][0] for h in fair.values()})
    bad = []
    for k, h in sorted(fair.items()):
        src = h["objs"][0]
        ob, n = split(body, src, pts.get(src, []))
        print("FAIRING", k, src, "faces", n)
        if ob is None:
            bad.append(k)
            continue
        S.add_pivot(k, [ob], h["p1"], h["p2"])
    for n, m in before.items():
        o = bpy.data.objects[n]
        dt = (o.matrix_world.translation - m.translation).length
        ang = math.degrees(m.to_quaternion().rotation_difference(o.matrix_world.to_quaternion()).angle)
        if dt > 0.001 or ang > 0.1:
            bad.append(n)
    if bad:
        print("FAIRINGS FAIL", bad)
        shutil.copy2(BAK, GLB)
        raise SystemExit(1)
    S.export_glb(GLB)
    table = json.loads(PIVOTS.read_text())
    for k, h in H.HINGES.items():
        if k.startswith("fairing_") or "slide" in h:
            table[k] = {x: h[x] for x in ("drive", "sign", "p1", "p2", "map", "parent", "slide") if x in h}
    PIVOTS.write_text(json.dumps(table, indent=1))
    print("EXPORTED", GLB)


main()
