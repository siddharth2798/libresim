"""C172 cockpit pivots: the empties `pivot_<name>` that aircraft.json cockpit.levers moves (game/aircraft/common/cockpit_levers.gd).

Used by convert_c172p_interior.py after the FlightGear import, and on its own to re-pivot the committed glb without the
FlightGear sources (import interior.glb, add the missing pivots, export it again):
    blender -b --factory-startup --python tools/blender/c172_interior_pivots.py

FlightGear model frame (x aft, y right, z up, metres). Each pivot's +X is its axis: a lever turns about it (degrees) or
slides along it (metres). Points and axes are the c172p's own animation centres (Models/Interior/Panel/c172p-panel/
c172p.xml, Interior/Yoke/yoke.xml); None in a point = the centre of the first object on that axis.
"""
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

ROOT = Path(__file__).resolve().parents[2]
GLB = ROOT / "game/aircraft/c172/models/interior.glb"
X, Y, Z = (1, 0, 0), (0, 1, 0), (0, 0, 1)
# name -> (objects, point, axis). Order matters: a pivot that holds another one comes after it.
PIVOTS = {
    "yoke_L": (["LeftYoke", "LeftYokeMain"], (-0.34713, -0.22065, -0.09786), X),  # roll (wheel turns about the column)
    "yoke_R": (["RightYoke", "RightYokeMain"], (-0.34602, 0.23951, -0.09581), X),
    "yoke_L_pitch": (["pivot_yoke_L"], (-0.34713, -0.22065, -0.09786), X),  # pitch: the column slides fore and aft
    "yoke_R_pitch": (["pivot_yoke_R"], (-0.34602, 0.23951, -0.09581), X),
    "throttle": (["Throttle"], None, X),  # push-pull plungers, modelled pulled out (idle, cut-off)
    "mixture": (["Mixture"], None, X),
    "alternator": (["GenSwitch"], (-0.36849, None, -0.20595), Y),  # MASTER: ALT (left half), BAT (right half)
    "battery": (["MasterSwitch"], (-0.36849, None, -0.20595), Y),
    "avionics": (["AvionicsSwitch"], (-0.36841, -0.3251, -0.2353), Y),
    "taxi_light": (["TaxiLightSwitch"], (-0.36819, None, -0.18854), Y),
    "landing_light": (["LandingLightSwitch"], (-0.36819, None, -0.18854), Y),
    "pitot_heat": (["PitotHeatSwitch"], (-0.36818, None, -0.23619), Y),
    "nav_lights": (["NavLightSwitch"], (-0.36818, None, -0.23619), Y),
    "beacon": (["BeaconSwitch"], (-0.36818, None, -0.23619), Y),
    "strobes": (["StrobeSwitch"], (-0.36818, None, -0.23619), Y),
    "panel_lights": (["panel-light-knob"], None, X),
    "alt_static": (["AltStaticAir"], None, X),
    "pitch_trim": (["TrimWheel"], (-0.40625, None, -0.44705), Y),  # not "..._wheel": Godot imports that as a VehicleWheel3D
    "trim_pos": (["ElevatorTrimPos"], (-0.40646, None, -0.44635), Y),
    "parking_brake": (["ParkingBrake"], (-0.56245, -0.20409, -0.29935), X),
    "fuel_selector": (["FuelSelectorBoth"], (-0.2425, 0.0011, -0.623), Z),  # the handle turns about the face normal
}
# The selector came as four handles (FlightGear shows one at a time): keep BOTH and turn it.
DROP = ["FuelSelectorLeft", "FuelSelectorRight", "FuelSelectorOff"]


def centre(o):
    pts = [o.matrix_world @ Vector(c) for c in o.bound_box]
    return sum(pts, Vector()) / 8


def add_pivot(name, objs, point, axis):
    """An empty pivot_<name> at `point` with +X along `axis`; `objs` become its children (world pose kept)."""
    pname = "pivot_" + name
    found = [o for o in (bpy.data.objects.get(n) for n in objs) if o]
    if not found:
        print("WARN no objects for", name)
        return
    if bpy.data.objects.get(pname):
        return  # already there (re-pivoting a glb that has it)
    c = centre(found[0])
    p = Vector(tuple(c[i] if point is None or point[i] is None else point[i] for i in range(3)))
    x = Vector(axis).normalized()
    up = Vector((0, 0, 1)) if abs(x.z) < 0.9 else Vector((1, 0, 0))
    y = up.cross(x).normalized()
    m = Matrix((x, y, x.cross(y))).transposed().to_4x4()
    m.translation = p
    e = bpy.data.objects.new(pname, None)
    e.matrix_world = m
    bpy.context.scene.collection.objects.link(e)
    for o in found:
        mw = o.matrix_world.copy()
        o.parent = e
        o.matrix_world = mw


def apply_all():
    for n in DROP:
        o = bpy.data.objects.get(n)
        if o:
            bpy.data.objects.remove(o, do_unlink=True)
    bpy.context.view_layer.update()
    for n, (objs, pt, ax) in PIVOTS.items():
        add_pivot(n, objs, pt, ax)
        bpy.context.view_layer.update()


def export(path):
    bpy.ops.export_scene.gltf(filepath=str(path), export_format="GLB", export_yup=True,
                              export_apply=True, export_cameras=False, export_lights=False)


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(GLB))
    apply_all()
    export(GLB)
    print("REPIVOTED", GLB, "pivots", sorted(o.name for o in bpy.data.objects if o.name.startswith("pivot_")))


if __name__ == "__main__":
    main()
