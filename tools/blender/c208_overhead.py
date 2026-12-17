"""c208 cockpit: the overhead switch console above the windscreen. A dark console on the headliner just aft of the
windscreen's top edge, its face sloping down toward the pilots, with the switches in labelled groups (ENGINE: starter,
ignition; MASTER: battery, generator, standby alternator; AVIONICS; FUEL PUMP; LIGHTS: beacon, landing, taxi, nav,
strobe; ANTI ICE: pitot heat) and round OAT and cabin-air gauges at its right; a strip hanging under its front edge holds
the light knobs (PANEL works: controls/lights/panel; FLOOD, OVHD and CABIN are static) at the centre post's top.
The fuel tank selectors stay on the console aft of it (c208_controls.overhead).

build(mats) -> objects. Switch pivots (c208_controls.PIVOTS): <name> turns about +y; a negative angle tips the bat aft,
toward the group label (ON; START for the starter, MOTOR the other way). hotspots() gives the starter's START / MOTOR
click boxes for aircraft.json.
"""
import math

import numpy as np

import c208_lib as L
import c208_panel as P
import c208_text as T
from c208_controls import _pivot
from c208_fuselage import tube
from c208_gear import lathe

F, A = np.array((3.80, 0.0, 2.50)), np.array((4.10, 0.0, 2.585))   # switch face: forward and aft edges (centreline)
D = (A - F) / np.linalg.norm(A - F)                                   # along the face, aft and up (labels read "up")
N = np.array((D[2], 0.0, -D[0]))                                      # face normal: down and aft, toward the pilots
M = (F + A) / 2
HALF_Y, THICK = 0.42, 0.06
GROUPS = [("ENGINE", [("starter", "START"), ("ignition", "IGN")]),
          ("MASTER", [("battery", "BATT"), ("generator", "GEN"), ("standby_alt", "STBY ALT")]),
          ("AVIONICS", [("avionics", "AVN")]), ("FUEL PUMP", [(None, "BOOST")]),
          ("LIGHTS", [("beacon", "BCN"), ("landing_light", "LAND"), ("taxi_light", "TAXI"), ("nav_lights", "NAV"),
                      ("strobes", "STROBE")]),
          ("ANTI ICE", [("pitot_heat", "PITOT")])]
STEP, GAP, Y0, SW_V = 0.032, 0.02, -0.40, -0.012
GAUGES = [("OAT", 0.205), ("CABIN AIR", 0.315)]
STRIP = (3.77, 2.50, 0.08, 0.42, 0.12)            # front strip: centre x, z, depth, width, height
STRIP_N = np.array((1.0, 0.0, 0.0))
KNOBS = [("PANEL", -0.12), ("FLOOD", -0.06), ("OVHD", 0.06), ("CABIN", 0.12)]
KNOB_Z = 2.468


def ov(y, v, out=0.0):
    """Point on the switch face: y across, v aft along it, `out` toward the pilots."""
    return M + np.array((0.0, y, 0.0)) + D * v + N * out


def layout():
    """[(group, [(pivot or None, label, y)])], left to right."""
    out, y = [], Y0
    for g, items in GROUPS:
        row = []
        for name, lbl in items:
            row.append((name, lbl, y))
            y += STEP
        out.append((g, row))
        y += GAP
    return out


def _labels(items, mat):
    return T.labels([(t, ov(y, v, 0.0006 + o), s) for t, y, v, s, o in items], mat, (0, 1.0, 0), D, N)


def _switch_mesh(base, mat):
    md = L.MeshData()
    lathe(md, base, N, [(0.0068, 0.0), (0.0068, 0.003), (0.005, 0.0045), (0.0042, 0.006), (0.001, 0.006)], 6, mat)
    tube(md, [base + N * 0.004, base + N * 0.026], 0.0028, mat, n=8)
    tube(md, [base + N * 0.018, base + N * 0.028], 0.0042, mat, n=8)
    lathe(md, base + N * 0.028, N, [(0.0042, 0.0), (0.0042, 0.002), (0.001, 0.0042)], 8, mat)
    return md


def _gauge(md, y, name, BZ, BL, MT, lbl):
    c = ov(y, 0.0, 0.0)
    lathe(md, c, N, [(0.036, 0.0), (0.036, 0.008), (0.031, 0.011), (0.030, 0.009), (0.001, 0.009)], 22, BZ)
    lathe(md, c + N * 0.0092, N, [(0.029, 0.0), (0.001, 0.0002)], 22, BL)
    ex = np.array((0, 1.0, 0))
    for k in range(9):                                                         # 270-degree scale
        a = math.radians(225 - k * 33.75)
        P.box(md, c + N * 0.0098 + 0.024 * (math.cos(a) * ex + math.sin(a) * D), (0.0014, 0.006, 0.0008), MT, ex=ex, ey=D, ez=N)
    tube(md, [c + N * 0.010, c + N * 0.010 + 0.02 * (0.6 * ex + 0.8 * D)], 0.0011, MT, n=4)
    lbl += [(name, y, 0.012, 0.0042, 0.0098), ("C", y, -0.014, 0.0045, 0.0098)]


def console(m):
    """The console body, group plates, labels, the static boost switch, the gauges and the front strip."""
    md = L.MeshData()
    BZ, KY, LB, BL, MT = range(5)
    # ey = -Y: D x -Y = N keeps the frame right-handed (with +Y the boxes were inside out and baked black AO)
    T.roundbox(md, M - N * (THICK / 2), (float(np.linalg.norm(A - F)), 2 * HALF_Y, THICK), 0.012, BZ, ex=D, ey=(0, -1, 0), ez=N)
    lbl = []
    for g, row in layout():
        y0, y1 = row[0][2], row[-1][2]
        T.roundbox(md, ov((y0 + y1) / 2, 0.012, 0.0015), (0.13, y1 - y0 + 0.026, 0.003), 0.003, KY, ex=D, ey=(0, -1, 0), ez=N)
        lbl.append((g, (y0 + y1) / 2, 0.065, 0.0055, 0.003))
        for name, t, y in row:
            lbl.append((t, y, 0.036, 0.0036 if len(t) > 5 else 0.0042, 0.003))
            if name is None:                                                   # FUEL PUMP boost: static, NORM
                md.merge(_switch_mesh(ov(y, SW_V, 0.003), MT))
                lbl.append(("NORM", y, -0.04, 0.0036, 0.003))
    lbl.append(("MOTOR", Y0, -0.04, 0.0034, 0.003))
    for name, y in GAUGES:
        _gauge(md, y, name, BZ, BL, MT, lbl)
    md.merge(_labels(lbl, LB))
    cx, cz, dx, wy, hz = STRIP                                                 # the front strip and its knob labels
    T.roundbox(md, (cx, 0.0, cz), (dx, wy, hz), 0.01, BZ)
    sl = [(t, (cx + dx / 2 + 0.0006, y, KNOB_Z + 0.02), 0.0045) for t, y in KNOBS]
    sl.append(("LIGHTS", (cx + dx / 2 + 0.0006, 0.0, KNOB_Z + 0.022), 0.005))
    md.merge(T.labels(sl, LB, (0, 1.0, 0), (0, 0, 1.0), STRIP_N))
    for t, y in KNOBS[1:]:                                                     # static knobs
        c = np.array((cx + dx / 2, y, KNOB_Z))
        lathe(md, c, STRIP_N, [(0.009, 0.0), (0.009, 0.011), (0.0075, 0.013), (0.001, 0.013)], 14, BL)
    return L.make_object("overhead_switch_console", md, [m["bezel"], m["key"], m["label"], m["black"], m["knob_white"]], 40.0)


def switches(m):
    obs = []
    for _g, row in layout():
        for name, _t, y in row:
            if name is None:
                continue
            base = ov(y, SW_V, 0.003)
            ob = L.make_object("switch_" + name, _switch_mesh(base, 0), [m["metal"]], 40.0)
            obs.append(ob)
            _pivot(name, base, base + np.array((0, 1.0, 0)), [ob])             # -angle tips the bat aft (ON)
    return obs


def dimmer(m):
    """PANEL lights dimmer on the front strip: turns about its axis into the strip (drag or wheel)."""
    cx, _cz, dx, _wy, _hz = STRIP
    c = np.array((cx + dx / 2, KNOBS[0][1], KNOB_Z))
    md = L.MeshData()
    lathe(md, c, STRIP_N, [(0.009, 0.0), (0.009, 0.0106), (0.0076, 0.012), (0.001, 0.012)], 16, 0)
    P.box(md, c + STRIP_N * 0.0128 + np.array((0, 0, 0.005)), (0.0016, 0.0025, 0.006), 1)
    ob = L.make_object("panel_lights", md, [m["key"], m["knob_white"]], 40.0)
    _pivot("panel_lights", c, c - STRIP_N, [ob])                              # + angle = clockwise seen from the seat
    return [ob]


def hotspots():
    """aircraft.json at points for the starter's START (aft of the bat) and MOTOR (forward) click boxes."""
    y = layout()[0][1][0][2]
    base = ov(y, SW_V, 0.003)
    return {k: [round(float(v), 4) for v in base + N * 0.024 + D * s * 0.022] for k, s in (("starter_start", 1),
                                                                                           ("starter_motor", -1))}


def build(m):
    return [console(m)] + switches(m) + dimmer(m)
