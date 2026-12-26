"""c208 cockpit moving controls: power quadrant (power lever with beta / reverse behind idle, prop lever, condition
lever) on the pedestal, flap selector, fuel shutoff, elevator trim wheel and its position pointer, parking brake,
inertial separator, cabin heat and the overhead fuel-tank selectors. Yokes and pedals: c208_yoke.py; the switches and the PANEL
lights dimmer: c208_overhead.py.

build(mats) -> (objects, pivots). Every moving part sits under an empty pivot_<name> whose +X is its axis (rotate
about it, or slide along it). PIVOTS records point, axis and the meshes for models/interior_pivots.json.
"""
import math

import numpy as np

import c208_lib as L
import c208_panel as P
import c208_text as T
from c208_fuselage import tube
from c208_lib import lathe

QUAD_X, QUAD_Z = 3.80, 1.30          # quadrant lever pivots (inside the pedestal)
QUAD_TOP = 1.432                     # quadrant plate surface
GA_AT = (QUAD_X, -0.1095, 1.612)    # GA button: left end of the power lever's handle (c208_afcs.py)
TRIM_C = (4.05, -0.112, 1.25)        # elevator trim wheel centre (left face of the pedestal)
SHUTOFF = np.array((3.68, 0.085, 1.465))  # fuel shutoff knob (pulls aft), on a plate standing on the pedestal
FLAPS = (0.235, 1.60)                # flap selector on the panel, right of the pedestal (UP at the top of its slot)
PIVOTS = {}
UPTXT = ((0, 1.0, 0), (-1.0, 0, 0), (0, 0, 1.0))  # text lying on a level surface, read from the seats


def _pivot(name, p1, p2, obs, parent=None):
    e = L.empty("pivot_" + name, tuple(p1), tuple(p2), parent=parent)
    L.reparent(obs, e)
    PIVOTS[name] = {"at": [round(float(v), 4) for v in p1],
                    "axis": [round(float(v), 4) for v in (np.asarray(p2) - np.asarray(p1)) / np.linalg.norm(np.asarray(p2) - np.asarray(p1))],
                    "objects": [o.name for o in obs]}
    return e


def _knob(md, c, r, mat, axis=(0, 0, 1)):
    lathe(md, c, axis, [(max(r * math.sin(a), 0.001), -r * math.cos(a)) for a in np.linspace(0, math.pi, 7)], 12, mat)


def pedestal(m):
    md = L.MeshData()
    T.roundbox(md, (3.97, 0.0, 1.22), (0.82, 0.21, 0.36), 0.025, 0)            # pedestal
    T.roundbox(md, (3.80, 0.0, QUAD_TOP - 0.02), (0.30, 0.22, 0.04), 0.012, 3)  # quadrant plate (dark top)
    for y in (-0.055, 0.0, 0.055):
        P.box(md, (3.78, y, QUAD_TOP + 0.0005), (0.21, 0.012, 0.002), 1)         # lever slots
    P.box(md, (TRIM_C[0], -0.1065, TRIM_C[2]), (0.20, 0.004, 0.17), 1)            # trim wheel well
    P.box(md, (TRIM_C[0] - 0.135, -0.1065, 1.25), (0.012, 0.003, 0.15), 1)       # trim pointer slot
    T.roundbox(md, SHUTOFF - (0.048, 0, 0.02), (0.012, 0.045, 0.09), 0.004, 0)   # fuel shutoff mount
    lbl = [("POWER", (3.915, -0.055, QUAD_TOP + 0.001), 0.0062), ("PROP", (3.915, 0.0, QUAD_TOP + 0.001), 0.0062),
           ("FUEL COND", (3.915, 0.055, QUAD_TOP + 0.001), 0.0055)]
    for t, x in (("MAX", 3.72), ("IDLE", 3.80), ("BETA", 3.823), ("REV", 3.85)):   # where each lever crosses the plate
        lbl.append((t, (x, -0.083, QUAD_TOP + 0.001), 0.0048))
    for t, x in (("MAX", 3.726), ("MIN", 3.814), ("FEATHER", 3.842)):
        lbl.append((t, (x, 0.027, QUAD_TOP + 0.001), 0.0042))
    for t, x in (("HIGH IDLE", 3.744), ("LOW IDLE", 3.80), ("CUTOFF", 3.845)):
        lbl.append((t, (x, 0.083, QUAD_TOP + 0.001), 0.0038))
    md.merge(T.labels([(t, p, s) for t, p, s in lbl], 2, *UPTXT))
    side = []                                                                  # trim labels on the left face
    for t, z in (("NOSE DN", 1.335), ("TAKEOFF", 1.25), ("NOSE UP", 1.165)):
        side.append((t, (TRIM_C[0] - 0.175, -0.1076, z), 0.0055))
    side.append(("ELEV TRIM", (TRIM_C[0], -0.1076, 1.355), 0.006))
    md.merge(T.labels(side, 1, (1.0, 0, 0), (0, 0, 1.0), (0, -1.0, 0)))           # black on the light grey side
    sm = SHUTOFF - (0.0415, 0, 0)
    md.merge(T.labels([("FUEL", sm + (0, 0, 0.036), 0.0045), ("SHUTOFF", sm + (0, 0, 0.029), 0.0045),
                       ("PULL OFF", sm - (0, 0, 0.03), 0.0038)], 1,
                      (0, 1.0, 0), (0, 0, 1.0), (1.0, 0, 0)))
    return [L.make_object("pedestal", md, [m["pedestal"], m["black"], m["label"], m["bezel"]], 40.0)]


def quadrant(m):
    obs = []
    levers = {"power": (-0.055, "lever"), "prop": (0.0, "knob_blue"), "condition": (0.055, "knob_red")}
    for name, (y, kmat) in levers.items():
        md = L.MeshData()
        P.box(md, (QUAD_X, y, QUAD_Z + 0.16), (0.016, 0.006, 0.26), 0)            # flat lever blade
        top = np.array((QUAD_X, y, 1.60))
        if name == "power":                                                    # the wide power handle
            T.roundbox(md, top + (0, -0.012, 0.012), (0.034, 0.085, 0.032), 0.011, 1)
        elif name == "prop":                                                   # prop: ridged round knob
            lathe(md, top, (0, 0, 1), [(0.006, -0.02), (0.016, -0.004), (0.019, 0.004), (0.019, 0.02), (0.015, 0.027),
                                       (0.001, 0.028)], 16, 1)
        else:                                                                  # condition: flat ridged paddle
            T.roundbox(md, top + (0, 0, 0.008), (0.03, 0.028, 0.038), 0.009, 1)
        ob = L.make_object("lever_" + name, md, [m["metal"], m[kmat]], 40.0)
        obs.append(ob)
        _pivot(name, (QUAD_X, y + 0.05, QUAD_Z), (QUAD_X, y - 0.05, QUAD_Z), [ob])   # axis -y: +angle = forward
    return obs


def flap_selector(m):
    md = L.MeshData()
    y, z = FLAPS
    base = P.face(y, z, 0.0)
    tip = P.face(y, z, 0.06)
    P.box(md, (base + tip) / 2, (0.004, 0.006, 0.06), 0, ex=(0, 1, 0), ey=P.UP, ez=P.NRM)
    T.roundbox(md, tip + P.NRM * 0.008, (0.03, 0.012, 0.02), 0.005, 1, ex=(0, 1, 0), ey=P.UP, ez=P.NRM)  # flap-shaped grip
    ob = L.make_object("lever_flaps", md, [m["metal"], m["knob_white"]], 40.0)
    _pivot("flaps_lever", base, base - P.UP, [ob])                            # slides down the face: UP .. FULL
    md = L.MeshData()
    P.on_face(md, y, z - 0.045, 0.008, 0.11, 0.004, 0)                          # the slot
    # the EX's three detents, 0.045 apart along the 0.09 m travel (aircraft.json cockpit flaps_lever map)
    lbl = [(t, (y + 0.033, z - i * 0.045), 0.0045, 0.0005) for i, t in enumerate(("UP", "15", "FULL"))]
    lbl.append(("FLAPS", (y, z + 0.015), 0.0048, 0.0005))
    md.merge(T.panel_labels(lbl, 0))                                           # black on the grey panel
    return [ob, L.make_object("flap_slot", md, [m["black"], m["label"]], 40.0)]


def pull_knob(m, name, at, mat, r=0.016, tee=False):
    md = L.MeshData()
    a = np.asarray(at, float)
    tube(md, [a - (0.04, 0, 0), a], 0.004, 0, n=8)
    if tee:
        T.roundbox(md, a + (0.01, 0, 0), (0.02, 0.07, 0.022), 0.008, 1)
    else:
        lathe(md, a + (0.004, 0, 0), (1, 0, 0), [(0.006, 0.0), (r, 0.004), (r, 0.016), (r * 0.8, 0.02), (0.001, 0.021)], 16, 1)
    ob = L.make_object("knob_" + name, md, [m["metal"], m[mat]], 40.0)
    _pivot(name, a, a + (1.0, 0, 0), [ob])                                    # pulled out = aft (+x)
    return [ob]


def heat_knob(m, travel=0.035):
    """CABIN HEAT on the lower panel: the head and its rod, which slide out of the bushing c208_panel.lower_centre draws."""
    md = L.MeshData()
    a = P.face(*P.HEAT, 0.018)
    tube(md, [a - P.NRM * (0.018 + travel), a], 0.004, 0, n=10)
    lathe(md, a, P.NRM, P.KNOB, 14, 1)
    ob = L.make_object("knob_cabin_heat", md, [m["metal"], m["black"]], 40.0)
    _pivot("cabin_heat", a, a + P.NRM, [ob])                                  # pulled out = toward the pilot
    return [ob]


def trim_wheel(m):
    md = L.MeshData()
    c = TRIM_C
    prof = [(0.001, -0.011), (0.072, -0.011), (0.076, -0.007), (0.076, 0.007), (0.072, 0.011), (0.001, 0.011)]
    lathe(md, c, (0, 1, 0), prof, 36, 0)
    for k in range(24):                                                        # grip ridges
        t = 2 * math.pi * k / 24
        P.box(md, (c[0] + 0.077 * math.cos(t), c[1], c[2] + 0.077 * math.sin(t)), (0.006, 0.02, 0.006), 0,
              ex=(math.cos(t), 0, math.sin(t)), ey=(0, 1, 0), ez=(-math.sin(t), 0, math.cos(t)))
    P.box(md, (c[0], c[1] - 0.0115, c[2] + 0.05), (0.01, 0.002, 0.012), 1)       # white index mark
    ob = L.make_object("trim_wheel", md, [m["black"], m["knob_white"]], 40.0)
    _pivot("pitch_trim", c, (c[0], c[1] + 1.0, c[2]), [ob])
    md = L.MeshData()
    p = np.array((c[0] - 0.135, -0.109, 1.25))
    P.box(md, p, (0.02, 0.004, 0.006), 0)
    ob2 = L.make_object("trim_pointer", md, [m["knob_white"]], 40.0)
    _pivot("trim_pos", p, p + (0, 0, 1.0), [ob2])                             # slides up (nose down) and down (nose up)
    return [ob, ob2]


def overhead(m):
    """The fuel console aft of the overhead switch console (c208_overhead.py): tank selectors, vents, map lights."""
    md = L.MeshData()
    T.roundbox(md, (4.30, 0.0, 2.56), (0.40, 0.26, 0.08), 0.02, 0)
    for y in (-0.09, 0.09):                                                    # eyeball vents and map lights
        lathe(md, (4.44, y, 2.52), (0, 0, -1), [(0.022, 0.0), (0.02, 0.006), (0.014, 0.012), (0.001, 0.012)], 14, 1)
        lathe(md, (4.15, y * 1.3, 2.52), (0, 0, -1), [(0.013, 0.0), (0.013, 0.004), (0.001, 0.004)], 10, 2)
    lbl = [("FUEL TANK SELECTORS", (4.17, 0.0, 2.5195), 0.0075), ("LEFT", (4.345, -0.05, 2.5195), 0.007),
           ("RIGHT", (4.345, 0.05, 2.5195), 0.007), ("ON", (4.20, 0.0, 2.5195), 0.0055), ("OFF", (4.30, 0.0, 2.5195), 0.0055)]
    md.merge(T.labels(lbl, 3, (0, 1.0, 0), (1.0, 0, 0), (0, 0, -1.0)))   # read looking up: letter tops toward the tail
    obs = [L.make_object("overhead_console", md, [m["bezel"], m["black"], m["knob_white"], m["label"]], 40.0)]
    for name, y in (("fuel_left", -0.05), ("fuel_right", 0.05)):
        md = L.MeshData()
        p = np.array((4.25, y, 2.52))
        tube(md, [p, p - (0, 0, 0.06)], 0.005, 0, n=8)
        T.roundbox(md, p - (0, 0, 0.078), (0.055, 0.016, 0.032), 0.006, 1)
        ob = L.make_object("lever_" + name, md, [m["metal"], m["knob_red"]], 40.0)
        obs.append(ob)
        _pivot(name, p, p + (0, 1.0, 0), [ob])                                # +angle swings the handle forward (ON)
    return obs


def build(m):
    PIVOTS.clear()
    obs = pedestal(m) + quadrant(m) + flap_selector(m) + trim_wheel(m) + overhead(m)
    obs += pull_knob(m, "fuel_shutoff", SHUTOFF, "knob_red")
    obs += pull_knob(m, "parking_brake", (3.56, -0.62, 1.47), "lever", tee=True)
    obs += pull_knob(m, "inertial_separator", (3.56, -0.74, 1.53), "lever", tee=True)
    obs += heat_knob(m)
    return obs, dict(PIVOTS)
