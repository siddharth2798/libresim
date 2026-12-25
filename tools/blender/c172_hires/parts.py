"""New small parts of the C172S, from docs/knowledge/aircraft/c172_exterior.md, in structural metres (x aft, y right, z up;
glb frame + ORIGIN): propeller, spinner, main gear legs, exhaust stub, beacon, tip lights, landing and taxi lamps, static
wicks. Wheel fairings: fairings.py."""
import numpy as np
from mathutils import Matrix, Vector

import fairings
import objs
import prop
import solids as S

ORIGIN = (1.08204, 0.0, 0.9779)
IN = 0.0254
BODY_UV = (0.0156, 1 - 416 / 2048)      # clean white of the body-paint mask, flat normal (exterior_fuselage.png)
STRUT_UV = (386 / 2048, 1 - 1818 / 2048)  # the same for the strut and gear-leg mask
AXIS = np.array((0.0, 0.001, 0.926))    # propeller axis
SPINNER_TIP, SPINNER_BASE, SPINNER_R = -1.075, -0.699, 0.142
MAIN_Y, AXLE_X, AXLE_Z = 1.277, 1.612, -0.169   # wheel centre: track 2.553 m
LAMP_Z = 1.480
TIP = (1.135, 5.630, 1.545)             # middle of the lens on the tip's leading corner
DRAWN_PITCH = 5.2                       # deg nose-up of the whole drawing; aircraft.json model.pitch_deg takes it out


def mats(bpy):
    m = objs.material
    return {"paint": bpy.data.materials["exterior-parts"], "tyre": bpy.data.materials["wheel_mat"],
            "metal": m("c172_metal", (0.62, 0.63, 0.65), 0.24, 0.95), "black": m("c172_black", (0.03, 0.03, 0.032), 0.6),
            "blade": m("c172_blade", (0.045, 0.046, 0.05), 0.42), "tip": m("c172_blade_tip", (0.86, 0.86, 0.84), 0.45),
            "exhaust": m("c172_exhaust", (0.2, 0.155, 0.125), 0.62, 0.7), "soot": m("c172_soot", (0.012, 0.011, 0.01), 0.95),
            "clear": m("c172_lens", (0.85, 0.9, 0.93), 0.06, 0.0, 0.28), "red": m("c172_lens_red", (0.6, 0.02, 0.015), 0.12, 0.0, 0.6),
            "green": m("c172_lens_green", (0.01, 0.4, 0.12), 0.12, 0.0, 0.6)}


def propeller(M):
    """McCauley 1A170E/JHA7660: 76 in across, 60 in pitch, one forged two-blade piece; the outer 0.1 m is the light tip band."""
    c = np.array((SPINNER_BASE - 0.045, AXIS[1], AXIS[2]))
    R = 0.965
    chord = [(0.05, 0.075), (0.14, 0.085), (0.25, 0.125), (0.4, 0.152), (0.6, 0.152), (0.8, 0.135), (0.93, 0.112), (1, 0.09)]
    thick = [(0.05, 0.75), (0.14, 0.52), (0.25, 0.27), (0.4, 0.165), (0.6, 0.115), (0.8, 0.085), (1, 0.07)]
    parts = []
    for phi in (-0.45, np.pi - 0.45):
        P, F = prop.blade(c, R, 60 * IN, 0.045, chord, thick, phi, tip=0.05, n=46, k=13)
        up = np.array((0, np.sin(phi), np.cos(phi)))
        r = (P - c) @ up
        far = r[F].min(1) > 0.868
        parts += [((P, F[~far]), M["blade"], None), ((P, F[far]), M["tip"], None)]
    return parts


def spinner(M):
    tip = (SPINNER_TIP, AXIS[1], AXIS[2])
    P, F = prop.spinner(tip, SPINNER_BASE, SPINNER_R, 72, 24, 0.68)
    plate = S.lathe((SPINNER_BASE, AXIS[1], AXIS[2]), (1, 0, 0), [(-0.006, SPINNER_R + 0.002), (0.004, SPINNER_R + 0.002),
                                                                   (0.004, 0.05)], 72, (True, True))
    return [((P, F), M["metal"], None), (plate, M["metal"], None)]


def leg(M, s):
    """Tapered tubular spring-steel leg from the door post down to the axle, a moulded cuff at the belly, brake line, step."""
    path = S.spline([(1.795, 0.40, 0.205), (1.762, 0.50, 0.150), (1.690, 0.83, 0.0), (1.632, 1.09, -0.128),
                     (AXLE_X, 1.185, AXLE_Z)], 9) * (1, s, 1)
    r = np.interp(np.linspace(0, 1, len(path)), [0, 0.5, 1], [0.030, 0.024, 0.0185])
    tube = S.tube(path, r, 24)
    a, b = np.array((1.800, 0.385 * s, 0.215)), np.array((1.725, 0.665 * s, 0.077))
    t = np.linspace(0, 1, 9)[:, None]
    cuff = S.tube(a + (b - a) * t, 0.0295 + 0.034 * (1 - t[:, 0]) ** 2.2, 28, 0.8)
    line = S.tube(path[8:-3] + (0.027, 0, -0.004), 0.0035, 8)
    q = np.array((1.660, 0.955 * s, -0.060))
    step = _box(q + (0.03, 0, 0.030), (0.085, 0.045, 0.006))
    post = _box(q + (0.015, 0, 0.012), (0.018, 0.030, 0.018))
    return [(tube, M["paint"], STRUT_UV), (cuff, M["paint"], BODY_UV), (line, M["black"], None),
            (step, M["black"], None), (post, M["paint"], STRUT_UV)]


def _box(c, h):
    """Rounded box: centre c, half sizes h."""
    t = np.linspace(0, 2 * np.pi, 24, endpoint=False)
    e = 0.35
    q = np.stack([np.sign(np.cos(t)) * np.abs(np.cos(t)) ** e * h[0], np.sign(np.sin(t)) * np.abs(np.sin(t)) ** e * h[1]], 1)
    R = [np.column_stack([q * f, np.full(len(q), z * h[2])]) + c for f, z in ((0.97, -1), (1, -0.8), (1, 0.8), (0.97, 1))]
    return S.outward(S.rings(R))


def exhaust(M):
    a, b = np.array((-0.281, 0.195, 0.52)), np.array((-0.250, 0.296, 0.240))
    d = b - a
    path = a + d * np.linspace(0, 1, 7)[:, None]
    wall = S.tube(path, 0.0345, 32, closed=(True, False))
    lip = S.lathe(b, d, [(-0.006, 0.0345), (0.0005, 0.0345), (0.002, 0.0330), (0.0005, 0.0315), (-0.06, 0.0315)], 32, (False, False))
    P, F = lip
    if np.einsum("ij,ij->i", np.cross(P[F[:, 1]] - P[F[:, 0]], P[F[:, 2]] - P[F[:, 0]]), P[F].mean(1) - b)[:64].mean() < 0:
        F = F[:, ::-1]
    plug = S.lathe(b, d, [(-0.062, 0.0315), (-0.058, 0.0315), (-0.058, 0.0005)], 32)
    return [(wall, M["exhaust"], None), ((P, F), M["exhaust"], None), (plug, M["soot"], None)]


def beacon(M):
    c = np.array((6.579, 0.0, 2.028))
    base = S.lathe(c, (0, 0, 1), [(-0.02, 0.040), (0.004, 0.040), (0.010, 0.037), (0.013, 0.030)], 32)
    return [(base, M["paint"], BODY_UV)], [(S.dome(c + (0, 0, 0.012), (0, 0, 1), 0.031, 0.046, 28, 10), M["red"], None)]


def tip_lights(M, s):
    """Nav light and strobe side by side on the tip's leading corner under one clear teardrop cover."""
    c = np.array(TIP) * (1, s, 1)
    t = np.linspace(0, np.pi, 19)
    R = [c + np.stack([np.full(24, -0.072 * np.cos(a) * (1.0 if a < np.pi / 2 else 1.35)),
                       0.026 * np.sin(a) * np.cos(u), 0.030 * np.sin(a) * np.sin(u)], 1)
         for a in np.clip(t, 1e-3, np.pi - 1e-3) for u in [np.linspace(0, 2 * np.pi, 24, endpoint=False)]]
    cover = S.outward(S.rings(R))
    base = S.lathe(c - (0, 0.006 * s, 0), (0, s, 0), [(-0.02, 0.026), (0.004, 0.026), (0.004, 0.001)], 20)
    base = (((base[0] - c) * (2.5, 1, 0.75)) + c, base[1])
    nav = S.dome(c + (-0.030, 0.006 * s, 0), (0, s, 0), 0.0125, 0.013, 18, 7)
    tube = S.dome(c + (0.040, 0.004 * s, 0), (0, s, 0), 0.0125, 0.012, 18, 7)
    return [(base, M["metal"], None), (nav, M["red" if s < 0 else "green"], None), (tube, M["tip"], None), (cover, M["clear"], None)]


def lamps(M):
    out = []
    for y in (-2.94, -2.78):
        c = (1.012, y, LAMP_Z)
        out.append((S.lathe(c, (-1, 0, 0), [(-0.004, 0.010), (0.0, 0.016), (0.010, 0.026), (0.026, 0.033), (0.029, 0.034),
                                            (0.029, 0.032), (0.025, 0.031), (0.011, 0.024), (0.004, 0.013), (0.003, 0.001)], 36),
                    M["metal"], None))
        out.append((S.dome((0.988, y, LAMP_Z), (-1, 0, 0), 0.031, 0.004, 36, 6), M["clear"], None))
    return out


def wick(p, d, L=0.15):
    d = S.unit(d)
    return S.tube([p, p + d * 0.03, p + d * 0.031, p + d * L], [0.0032, 0.0032, 0.0018, 0.0012], 8)


def rubber(wheel):
    """Atlas point of plain tyre rubber: the UV of the nose tyre's tread."""
    me = wheel.data
    v = np.array([wheel.matrix_world @ w.co for w in me.vertices])
    c = 0.5 * (v.min(0) + v.max(0))
    r = np.hypot(v[:, 0] - c[0], v[:, 2] - c[2])
    uv = [me.uv_layers.active.data[l.index].uv[:] for l in me.loops if r[l.vertex_index] > 0.97 * r.max()]
    return tuple(float(q) for q in np.median(uv, 0))


def build(bpy):
    M = mats(bpy)
    ob = bpy.data.objects

    def mk(name, parts, parent=None):
        return objs.make(name, parts, ORIGIN, ob.get(parent) if parent else None)

    mk("Propeller", propeller(M))
    mk("Spinner", spinner(M))
    mk("Exhaust", exhaust(M))
    base, lens = beacon(M)
    mk("BeaconMount", base)
    mk("BeaconLens", lens)
    mk("LandingLamps", lamps(M))
    for s, n in ((-1, "Left"), (1, "Right")):
        mk(n + "WheelStrut", leg(M, s))
        mk(n + "TipLights", tip_lights(M, s))
    fairings.build(M, mk, BODY_UV, rubber(ob["NoseWheel"]), (AXLE_X, MAIN_Y, AXLE_Z))
    wicks(bpy, M, mk)
    tail_light(bpy, M, mk)
    aim_prop(bpy)


def aim_prop(bpy):
    """Propeller, spinner and their pivot stand along the drawn airframe (the thrust line), not along the drawing's x axis."""
    c = Vector((SPINNER_BASE - 0.045, AXIS[1], AXIS[2])) - Vector(ORIGIN)
    turn = Matrix.Translation(c) @ Matrix.Rotation(np.radians(DRAWN_PITCH), 4, "Y") @ Matrix.Translation(-c)
    p = bpy.data.objects["pivot_prop"]
    p.matrix_world = turn @ p.matrix_world
    bpy.context.view_layer.update()


def tail_light(bpy, M, mk):
    """White position light at the top of the rudder's trailing edge."""
    p = objs.cut(objs.triangles(bpy.data.objects["rudder_1"]) + ORIGIN, 2, 1.86)
    p = p[p[:, 0].argmax()]
    print("TAIL LIGHT", p.round(3).tolist())
    base = S.lathe(p, (1, 0, 0), [(-0.030, 0.006), (-0.022, 0.0145), (0.004, 0.0145), (0.005, 0.012)], 20)
    mk("TailLight", [(base, M["metal"], None), (S.dome(p + (0.004, 0, 0), (1, 0, 0), 0.0125, 0.017, 20, 7), M["clear"], None)],
       "pivot_rudder")


def wicks(bpy, M, mk):
    """Ten static wicks: two a wing tip, three on the left and two on the right elevator, one on the rudder."""
    def te(name, axis, at):
        p = objs.cut(objs.triangles(bpy.data.objects[name]) + ORIGIN, axis, at)
        return p[p[:, 0].argmax()] - (0.004, 0, 0)
    for s, w in ((-1, "wing_left"), (1, "wing_right")):
        mk(w + "_wicks", [(wick(te(w, 1, s * y), (1, 0, -0.10)), M["black"], None) for y in (5.49, 5.58)])
    for n, piv, ys in (("elevatorleft", "pivot_elevator_L", (-1.12, -1.40, -1.66)), ("elevatorright", "pivot_elevator_R", (1.42, 1.66))):
        mk(n + "_wicks", [(wick(te(n, 1, y), (1, 0, -0.03)), M["black"], None) for y in ys], piv)
    mk("rudder_wick", [(wick(te("rudder_1", 2, 1.25), (1, 0, 0.05)), M["black"], None)], "pivot_rudder")
