"""c208 cockpit moving controls: power quadrant (power lever with beta / reverse behind idle, prop lever, condition
lever), flap selector, fuel shutoff, elevator trim wheel, parking brake, inertial separator, the switch row, overhead
fuel-tank selectors, both yokes and the four rudder pedals.

build(mats) -> (objects, pivots). Every moving part sits under an empty pivot_<name> whose +X is its axis (rotate
about it, or slide along it). PIVOTS records point, axis and the meshes for models/interior_pivots.json.
"""
import math

import numpy as np

import c208_lib as L
import c208_panel as P
from c208_fuselage import tube
from c208_gear import lathe

QUAD_X, QUAD_Z = 3.66, 1.30          # quadrant lever pivots (inside the pedestal)
SWITCHES = ["starter", "ignition", "battery", "generator", "avionics", "standby_alt", "beacon", "landing_light",
            "taxi_light", "nav_lights", "strobes", "pitot_heat"]
SWITCH_Y0, SWITCH_DY = -0.62, 0.036
PIVOTS = {}


def _pivot(name, p1, p2, obs, parent=None):
    e = L.empty("pivot_" + name, tuple(p1), tuple(p2), parent=parent)
    L.reparent(obs, e)
    PIVOTS[name] = {"at": [round(float(v), 4) for v in p1],
                    "axis": [round(float(v), 4) for v in (np.asarray(p2) - np.asarray(p1)) / np.linalg.norm(np.asarray(p2) - np.asarray(p1))],
                    "objects": [o.name for o in obs]}
    return e


def _knob(md, c, r, mat, axis=(0, 0, 1)):
    lathe(md, c, axis, [(max(r * math.sin(a), 0.001), -r * math.cos(a)) for a in np.linspace(0, math.pi, 7)], 12, mat)


def quadrant(m):
    obs = []
    md = L.MeshData()
    P.box(md, (3.95, 0.0, 1.22), (0.78, 0.19, 0.36), 0)                       # pedestal
    P.box(md, (3.64, 0.0, 1.47), (0.18, 0.22, 0.10), 0)                       # quadrant housing under the panel
    for y in (-0.055, 0.0, 0.055):
        P.box(md, (3.64, y, 1.522), (0.15, 0.012, 0.004), 1)                  # lever slots
    obs.append(L.make_object("pedestal", md, [m["pedestal"], m["black"]], 40.0))
    levers = {"power": (-0.055, "lever", "t"), "prop": (0.0, "knob_blue", "ridged"), "condition": (0.055, "knob_red", "ridged")}
    for name, (y, kmat, shape) in levers.items():
        md = L.MeshData()
        tube(md, [(QUAD_X, y, QUAD_Z + 0.05), (QUAD_X, y, 1.60)], 0.006, 0, n=8)
        if shape == "t":
            P.box(md, (QUAD_X, y - 0.01, 1.615), (0.035, 0.075, 0.03), 1)      # the power lever's T handle
        else:
            lathe(md, (QUAD_X, y, 1.595), (0, 0, 1), [(0.018, 0.0), (0.02, 0.01), (0.02, 0.03), (0.012, 0.042), (0.001, 0.044)], 12, 1)
        ob = L.make_object("lever_" + name, md, [m["metal"], m[kmat]], 40.0)
        obs.append(ob)
        _pivot(name, (QUAD_X, y + 0.05, QUAD_Z), (QUAD_X, y - 0.05, QUAD_Z), [ob])   # axis -y: +angle = forward
    return obs


def flap_selector(m):
    md = L.MeshData()
    base = P.face(0.17, 1.64, 0.0)
    tip = P.face(0.17, 1.64, 0.07)
    tube(md, [base, tip], 0.005, 0, n=8)
    P.box(md, tip + P.NRM * 0.01, (0.03, 0.05, 0.02), 1, ex=(0, 1, 0), ey=P.UP, ez=P.NRM)  # flap-shaped handle
    ob = L.make_object("lever_flaps", md, [m["metal"], m["knob_white"]], 40.0)
    _pivot("flaps_lever", base, base - P.UP, [ob])                            # slides down the face: UP .. FULL
    md = L.MeshData()
    P.on_face(md, 0.17, 1.595, 0.02, 0.11, 0.004, 0)                          # the slot
    return [ob, L.make_object("flap_slot", md, [m["black"]], 40.0)]


def pull_knob(m, name, at, mat, r=0.016, tee=False):
    md = L.MeshData()
    a = np.asarray(at, float)
    tube(md, [a - (0.04, 0, 0), a], 0.004, 0, n=6)
    if tee:
        P.box(md, a + (0.01, 0, 0), (0.02, 0.07, 0.022), 1)
    else:
        _knob(md, a + (0.012, 0, 0), r, 1, axis=(1, 0, 0))
    ob = L.make_object("knob_" + name, md, [m["metal"], m[mat]], 40.0)
    _pivot(name, a, a + (1.0, 0, 0), [ob])                                    # pulled out = aft (+x)
    return [ob]


def trim_wheel(m):
    md = L.MeshData()
    c = (3.98, -0.03, 1.36)
    prof = [(0.001, -0.012), (0.085, -0.012), (0.09, -0.008), (0.09, 0.008), (0.085, 0.012), (0.001, 0.012)]
    lathe(md, c, (0, 1, 0), prof, 32, 0)
    for k in range(16):                                                        # grip ridges
        t = 2 * math.pi * k / 16
        P.box(md, (c[0] + 0.092 * math.cos(t), c[1], c[2] + 0.092 * math.sin(t)), (0.008, 0.026, 0.008), 0,
              ex=(math.cos(t), 0, math.sin(t)), ey=(0, 1, 0), ez=(-math.sin(t), 0, math.cos(t)))
    ob = L.make_object("trim_wheel", md, [m["black"]], 40.0)
    _pivot("pitch_trim", c, (c[0], c[1] + 1.0, c[2]), [ob])
    return [ob]


def switches(m):
    obs = []
    for i, name in enumerate(SWITCHES):
        md = L.MeshData()
        y = SWITCH_Y0 + i * SWITCH_DY
        base = P.face(y, P.SWITCH_Z, 0.012)
        tube(md, [base, base + P.NRM * 0.026], 0.0035, 0, n=6)
        _knob(md, base + P.NRM * 0.028, 0.005, 0, axis=tuple(P.NRM))
        ob = L.make_object("switch_" + name, md, [m["metal"]], 40.0)
        obs.append(ob)
        _pivot(name, base, base + np.array((0, 1.0, 0)), [ob])               # +y: -angle lifts the bat (ON up)
    return obs


def overhead(m):
    md = L.MeshData()
    P.box(md, (4.25, 0.0, 2.555), (0.42, 0.24, 0.07), 0)
    obs = [L.make_object("overhead_console", md, [m["pedestal"]], 40.0)]
    for name, y in (("fuel_left", -0.05), ("fuel_right", 0.05)):
        md = L.MeshData()
        p = np.array((4.25, y, 2.52))
        tube(md, [p, p - (0, 0, 0.07)], 0.006, 0, n=8)
        P.box(md, p - (0, 0, 0.085), (0.05, 0.016, 0.03), 1)
        ob = L.make_object("lever_" + name, md, [m["metal"], m["knob_red"]], 40.0)
        obs.append(ob)
        _pivot(name, p, p + (0, 1.0, 0), [ob])                                # +angle swings the handle forward (ON)
    return obs


def yoke(m, side):
    sn = "L" if side < 0 else "R"
    y = side * 0.43
    root, hub = P.face(y, 1.70, 0.0), np.array((3.93, y, 1.70))
    md = L.MeshData()
    tube(md, [root - P.NRM * 0.05, hub], 0.018, 0, n=10)
    col = L.make_object("yoke_column_" + sn, md, [m["yoke"]], 40.0)
    md = L.MeshData()
    lathe(md, hub, (1, 0, 0), [(0.03, -0.03), (0.035, 0.0), (0.03, 0.02), (0.001, 0.02)], 12, 0)
    for s in (-1, 1):
        tube(md, [hub + (0.0, 0.0, -0.01), hub + (0.01, s * 0.10, -0.035), hub + (0.015, s * 0.16, -0.01),
                  hub + (0.015, s * 0.175, 0.06)], 0.016, 0, n=10)
    wheel = L.make_object("yoke_" + sn, md, [m["yoke"]], 40.0)
    roll = _pivot("yoke_" + sn, hub, hub + (1.0, 0, 0), [wheel])
    _pivot("yoke_%s_pitch" % sn, hub, hub + (1.0, 0, 0), [roll, col])
    PIVOTS["yoke_%s_pitch" % sn]["objects"] = ["pivot_yoke_" + sn, col.name]
    return [col, wheel]


def pedals(m):
    obs = []
    for seat, ys in (("L", -0.43), ("R", 0.43)):
        for k, dy in (("l", -0.11), ("r", 0.11)):
            md = L.MeshData()
            c = np.array((3.30, ys + dy, 1.24))
            P.box(md, c, (0.03, 0.09, 0.16), 0, ex=(0.94, 0, 0.34), ez=(-0.34, 0, 0.94))
            tube(md, [c + (0.02, 0, -0.06), c + (0.10, 0, -0.17)], 0.008, 1, n=6)
            ob = L.make_object("pedal_%s_%s" % (seat, k), md, [m["pedal"], m["metal"]], 40.0)
            obs.append(ob)
            _pivot("pedal_%s_%s" % (seat, k), c, c + (1.0, 0, 0), [ob])
    return obs


def build(m):
    PIVOTS.clear()
    obs = quadrant(m) + flap_selector(m) + trim_wheel(m) + switches(m) + overhead(m) + yoke(m, -1) + yoke(m, 1) + pedals(m)
    obs += pull_knob(m, "fuel_shutoff", (3.70, 0.13, 1.44), "knob_red")
    obs += pull_knob(m, "parking_brake", (3.56, -0.62, 1.47), "lever", tee=True)
    obs += pull_knob(m, "inertial_separator", (3.56, -0.74, 1.53), "lever", tee=True)
    return obs, dict(PIVOTS)
