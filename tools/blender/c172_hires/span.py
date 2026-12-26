"""Outer wing panels drawn in to the C172S's span: 36 ft 1 in (11.00 m) over the tip lights, where the c172p model has 11.31 m.

Everything outboard of the flap and aileron break is squeezed along y, so the constant-chord centre section, the struts and
the flaps stay as they are and the taper, the ailerons and the tips keep their shapes to 5 %."""
import numpy as np
from mathutils import Matrix, Vector

BREAK_Y = 2.616    # m: the flap / aileron break
DRAWN_Y = 5.656    # m: the drawn tip light
HALF_SPAN_Y = 5.499  # m: half of 36 ft 1 in
K = (HALF_SPAN_Y - BREAK_Y) / (DRAWN_Y - BREAK_Y)


def squeeze(y):
    a = np.abs(y)
    return np.where(a > BREAK_Y, np.sign(y) * (BREAK_Y + (a - BREAK_Y) * K), y)


def narrow(bpy):
    """Move the vertices of every mesh and the origin of every pivot; world positions outboard of BREAK_Y change, nothing else."""
    obs = [o for o in bpy.data.objects if o.type in ("MESH", "EMPTY")]
    world = {o.name: np.array(o.matrix_world) for o in obs}
    points = {}
    for o in obs:
        if o.type == "MESH":
            v = np.empty(len(o.data.vertices) * 3)
            o.data.vertices.foreach_get("co", v)
            points[o.name] = v.reshape(-1, 3) @ world[o.name][:3, :3].T + world[o.name][:3, 3]

    def depth(o):
        return 0 if o.parent is None else 1 + depth(o.parent)
    for o in sorted(obs, key=depth):
        at = world[o.name][:3, 3].copy()
        at[1] = float(squeeze(at[1]))
        m = o.matrix_world.copy()
        m.translation = Vector(at)
        o.matrix_world = Matrix(m)
        bpy.context.view_layer.update()
    moved = 0
    for name, p in points.items():
        o = bpy.data.objects[name]
        q = p.copy()
        q[:, 1] = squeeze(p[:, 1])
        moved += int((q != p).any(1).sum())
        inv = np.array(o.matrix_world.inverted())
        o.data.vertices.foreach_set("co", (q @ inv[:3, :3].T + inv[:3, 3]).ravel())
        o.data.update()
    return moved
