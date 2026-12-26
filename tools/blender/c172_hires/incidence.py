"""The C172S's wing angle: 1.5 deg nose-up along the constant inboard panel, then washed out by 3 deg 37 min to the tip rib.

The c172p model draws the chord 3.7 to 4.4 deg nose-up all the way out, with no washout. The washout is Cessna's (Structural
Repair Manual, 1996 on, 57-22-00); the root angle is from a secondary paper (docs/knowledge/aircraft/c172_exterior.md). Each section turns about its own leading edge, which is already at the drawing's height,
so the trailing edge rises. Whatever hangs on the wing turns with it, and the hinge lines of the flaps and ailerons follow.
The cabin top is one skin with the fuselage, so the strip over the doors is lifted to stay against the wing and the lift fades
out down the rear window; nothing below the door tops moves. Angles and places are in the flight model's axes."""
import json
import os

import numpy as np
from mathutils import Matrix, Vector

AIRCRAFT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../game/aircraft/c172/aircraft.json")
ROOT_DEG = 1.5
TIP_DEG = ROOT_DEG - (3 + 37 / 60)
BREAK_Y, TIP_Y = 2.616, 5.283  # m: end of the constant-chord panel; tip rib (BL 208)
CHORD = (1.656, 1.152)  # m: the model's chord at those two
# the model's leading edge and its drawn chord angle against the half span, measured on the exported exterior.glb
AT_Y = (0.0, 0.6, 2.0, 2.616, 5.3)
EDGE_X = (0.654, 0.654, 0.654, 0.654, 0.758)
EDGE_Z = (1.364, 1.364, 1.381, 1.384, 1.462)
DRAWN_Y = (0.6, 2.0, 2.6, 4.0, 5.2)
DRAWN_DEG = (4.37, 4.03, 3.69, 3.94, 4.29)
TRAIL_X = 2.31
FADE_X = 2.95  # m: the cabin top is back on the drawing here, down the rear window
WING = ("wing_", "flaps", "leftaileron", "rightaileron", "LandingLamps", "landinglightcover", "LeftTipLights", "RightTipLights",
        "FuelCap", "fuelcompartment", "fuelport", "fuelvent", "PitotTube", "TieDownLeft", "TieDownRight", "courtesyoff",
        "VHFAntenna", "wingventhole", "pivot_flaps", "pivot_aileron")
CABIN = ("fuselage", "glas")  # exact names: the skins that run up under the wing
SIDE_Y = 0.56  # m: outboard of this the fuselage mesh is the struts
HINGE_M = 2.7  # m: length of an aileron hinge line, from its pivot at one end
STRUT_Z = (0.15, 1.30)  # m: foot (stays) and head (goes with the wing)


def frame():
    """(turn, origin): p_structural = p_drawing @ turn.T + origin."""
    with open(AIRCRAFT) as f:
        m = json.load(f)["model"]
    a = np.radians(-m["pitch_deg"])
    c, s = np.cos(a), np.sin(a)
    return np.array([[c, 0, -s], [0, 1, 0], [s, 0, c]]), np.array(m["origin_m"])


def wanted(y):
    """Chord angle at y, deg. Both edges are straight between the break and the tip rib, as on a wing skinned over two ribs."""
    a = np.abs(y)
    drop = np.interp(a, (BREAK_Y, TIP_Y), np.array(CHORD) * np.sin(np.radians((ROOT_DEG, TIP_DEG))))
    return np.degrees(np.arcsin(drop / np.interp(a, (BREAK_Y, TIP_Y), CHORD)))


def turn(y):
    """Nose-down turn of the section at y, rad."""
    return np.radians(np.interp(np.abs(y), DRAWN_Y, DRAWN_DEG) - wanted(y))


def on_wing(p):
    a = np.abs(p[:, 1])
    ex, ez = np.interp(a, AT_Y, EDGE_X), np.interp(a, AT_Y, EDGE_Z)
    t = turn(a)
    c, s = np.cos(t), np.sin(t)
    x, z = p[:, 0] - ex, p[:, 2] - ez
    return np.stack([ex + x * c - z * s, p[:, 1], ez + x * s + z * c], 1)


def smooth(t):
    t = np.clip(t, 0.0, 1.0)
    return t * t * (3 - 2 * t)


def on_cabin(p):
    """Lifted by as much as the wing root above it: whole at the roof, none from the door and window tops down."""
    x, y, z = p[:, 0], np.abs(p[:, 1]), p[:, 2]
    side = y <= SIDE_Y
    reach = np.where(side, np.minimum(x, TRAIL_X), x) - np.interp(y, AT_Y, EDGE_X)
    lift = np.maximum(reach, 0.0) * np.tan(turn(y)) * np.where(side, 1 - smooth((x - TRAIL_X) / (FADE_X - TRAIL_X)), 1.0)
    low = np.interp(x, (1.72, 1.80, 2.15, 2.35, 2.60), (1.262, 1.235, 1.215, 1.16, 1.00))
    high = np.interp(x, (1.72, 2.15, 2.35), (1.32, 1.30, 1.27))
    share = np.where(side, smooth((z - low) / (high - low)), np.clip((z - STRUT_Z[0]) / (STRUT_Z[1] - STRUT_Z[0]), 0, 1))
    q = p.copy()
    q[:, 2] += lift * share
    return q


def carried(move, p, n):
    """Normals n at the points p after `move`: turned with the skin (inverse transpose of the move's slope), not worked out again."""
    h = 1e-4
    slope = np.stack([(move(p + e) - move(p - e)) / (2 * h) for e in np.eye(3) * h], 2)
    out = np.linalg.solve(slope.transpose(0, 2, 1), n[:, :, None])[:, :, 0]
    return out / np.linalg.norm(out, axis=1)[:, None]


def settle(bpy):
    """Move the vertices of the wing's meshes and of the cabin top, and the wing's pivots with their hinge lines."""
    r, o = frame()

    def moved(f, p):
        return (f(p @ r.T + o) - o) @ r
    for ob in [ob for ob in bpy.data.objects if ob.type == "EMPTY" and ob.name.startswith(WING)]:
        m = np.array(ob.matrix_world)
        a = m[:3, 3].copy()
        far = a + m[:3, 0] * HINGE_M if ob.name != "pivot_flaps" else a  # both flaps share one hinge line: it stays square
        ends = moved(on_wing, np.stack([a, far]))
        old, new = Vector(m[:3, 0]).normalized(), Vector(ends[1] - ends[0]).normalized()
        rot = old.rotation_difference(new).to_matrix().to_4x4() if new.length > 0 else Matrix.Identity(4)
        kids = [(k, k.matrix_world.copy()) for k in ob.children]
        at = Matrix(m)
        at.translation = Vector((0, 0, 0))
        ob.matrix_world = Matrix.Translation(Vector(ends[0])) @ rot @ at
        bpy.context.view_layer.update()
        for k, w in kids:
            k.matrix_world = w
        bpy.context.view_layer.update()
    n = 0
    for ob in bpy.data.objects:
        f = on_wing if ob.name.startswith(WING) else on_cabin if ob.name in CABIN else None
        if ob.type != "MESH" or f is None:
            continue
        m = np.array(ob.matrix_world)
        v = np.empty(len(ob.data.vertices) * 3)
        ob.data.vertices.foreach_get("co", v)
        p = v.reshape(-1, 3) @ m[:3, :3].T + m[:3, 3]
        q = moved(f, p)
        inv = np.linalg.inv(m)
        corner = np.empty(len(ob.data.loops), int)
        ob.data.loops.foreach_get("vertex_index", corner)
        light = np.empty(len(corner) * 3)
        ob.data.corner_normals.foreach_get("vector", light)
        light = carried(lambda x: moved(f, x), p[corner], light.reshape(-1, 3) @ inv[:3, :3]) @ m[:3, :3]
        ob.data.vertices.foreach_set("co", (q @ inv[:3, :3].T + inv[:3, 3]).ravel())
        ob.data.normals_split_custom_set(light / np.linalg.norm(light, axis=1)[:, None])
        ob.data.update()
        n += int((np.abs(q - p) > 1e-6).any(1).sum())
    return n
