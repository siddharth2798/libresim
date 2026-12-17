"""c208 cockpit flight controls: both control wheels (black ram's-horn yokes with a satin hub plate on short black
shafts out of the panel under the displays, rubber boots at the panel) and the four rudder pedals with toe brakes.

build(mats) -> objects. Pivots (c208_controls.PIVOTS): yoke_<L|R> (roll, about the column), yoke_<L|R>_pitch (slides
along the column), pedal_<seat>_<l|r> (slides fore and aft with the rudder) and inside each its pedal_<..>_brake (the
pedal plate tips forward about its bottom hinge with the toe brake). DISC is where the AP DISC button sits on the left
horn (c208_afcs.py).
"""
import numpy as np

import c208_lib as L
import c208_panel as P
import c208_text as T
from c208_controls import PIVOTS, _pivot
from c208_fuselage import tube
from c208_gear import lathe

HUB_X, HUB_Y, HUB_Z = 3.75, 0.40, 1.72   # wheel hub (|y|): a short shaft out of the panel under the displays
GRIP_TOP = (0.012, 0.172, 0.068)  # grip top above the hub (x, |y|, z)
DISC = (GRIP_TOP[0], -GRIP_TOP[1], GRIP_TOP[2] + 0.019)
PEDAL_X, PEDAL_Z, PEDAL_DY = 3.30, 1.24, 0.11
TILT = (np.array((0.94, 0.0, 0.34)), np.array((-0.34, 0.0, 0.94)))  # pedal plate: thickness axis, up the plate


def _horn(md, hub, s, mat):
    gx, gy, gz = GRIP_TOP
    path = [(0.0, s * 0.045, -0.006), (0.004, s * 0.095, -0.024), (0.008, s * 0.135, -0.026), (0.011, s * 0.158, -0.012),
            (gx, s * gy, 0.012), (gx, s * gy, 0.045), (gx, s * (gy - 0.002), gz)]
    tube(md, [hub + np.array(p) for p in path], 0.019, mat, n=12)
    P.sphere(md, hub + np.array((gx, s * (gy - 0.002), gz)), 0.019, mat, n=12)


def yoke(m, side):
    sn = "L" if side < 0 else "R"
    y = side * HUB_Y
    root, hub = P.face(y, HUB_Z, 0.0), np.array((HUB_X, y, HUB_Z))
    md = L.MeshData()                                                         # black shaft, deep enough for full push
    tube(md, [root - P.NRM * 0.16, hub - (0.03, 0, 0)], 0.016, 0, n=14)
    col = L.make_object("yoke_column_" + sn, md, [m["yoke"]], 40.0)
    md = L.MeshData()
    T.roundbox(md, hub, (0.055, 0.12, 0.075), 0.018, 0)
    T.roundbox(md, hub + (0.027, 0, 0.004), (0.006, 0.085, 0.05), 0.007, 1)        # centre hub plate
    md.merge(T.labels([("CESSNA", hub + (0.0305, 0, 0.004), 0.0085)], 2, (0, 1.0, 0), (0, 0, 1.0), (1.0, 0, 0)))
    for s in (-1, 1):
        _horn(md, hub, s, 0)
    if side < 0:                                                               # electric trim rocker beside AP DISC
        T.roundbox(md, hub + (DISC[0] + 0.004, DISC[1] + 0.025, DISC[2] - 0.019), (0.012, 0.01, 0.014), 0.003, 2)
    wheel = L.make_object("yoke_" + sn, md, [m["yoke"], m["metal"], m["black"]], 40.0)
    roll = _pivot("yoke_" + sn, hub, hub + (1.0, 0, 0), [wheel])
    _pivot("yoke_%s_pitch" % sn, hub, hub + (1.0, 0, 0), [roll, col])
    PIVOTS["yoke_%s_pitch" % sn]["objects"] = ["pivot_yoke_" + sn, col.name]
    md = L.MeshData()                                                         # the boot where the column leaves the panel
    lathe(md, root, P.NRM, [(0.032, -0.002), (0.03, 0.006), (0.024, 0.014), (0.021, 0.022), (0.017, 0.03), (0.0152, 0.04)],
          16, 0)
    boot = L.make_object("yoke_boot_" + sn, md, [m["black"]], 50.0)
    return [col, wheel, boot]


def pedal(m, seat, k, ys, dy):
    ex, ez = TILT
    c = np.array((PEDAL_X, ys + dy, PEDAL_Z))
    hinge = c - ez * 0.085 - ex * 0.01
    md = L.MeshData()
    T.roundbox(md, c, (0.022, 0.09, 0.17), 0.008, 0, ex=ex, ez=ez)
    for i in range(6):                                                         # tread ribs
        P.box(md, c + ez * (-0.06 + i * 0.024) + ex * 0.012, (0.004, 0.078, 0.007), 1, ex=ex, ey=(0, 1, 0), ez=ez)
    plate = L.make_object("pedal_%s_%s_plate" % (seat, k), md, [m["pedal"], m["black"]], 40.0)
    md = L.MeshData()
    foot = hinge + np.array((0.05, 0.0, -0.11))
    for sy in (-0.03, 0.03):
        tube(md, [hinge + (0, sy, 0), hinge + (0.01, sy, -0.05), foot + (0, sy, 0)], 0.007, 0, n=8)
    lathe(md, hinge, (0, 1, 0), [(0.009, -0.04), (0.009, 0.04)], 10, 0)
    arm = L.make_object("pedal_%s_%s" % (seat, k), md, [m["metal"]], 40.0)
    br = _pivot("pedal_%s_%s_brake" % (seat, k), hinge, hinge - (0, 1.0, 0), [plate])   # + angle tips the top forward
    _pivot("pedal_%s_%s" % (seat, k), c, c + (1.0, 0, 0), [arm, br])
    PIVOTS["pedal_%s_%s" % (seat, k)]["objects"] = [arm.name, "pivot_pedal_%s_%s_brake" % (seat, k)]
    return [plate, arm]


def build(m):
    obs = yoke(m, -1) + yoke(m, 1)
    md = L.MeshData()                                                         # rails under the pedals
    for ys in (-0.43, 0.43):
        P.box(md, (PEDAL_X + 0.1, ys, 1.075), (0.16, 0.30, 0.03), 0)
        obs += pedal(m, "L" if ys < 0 else "R", "l", ys, -PEDAL_DY) + pedal(m, "L" if ys < 0 else "R", "r", ys, PEDAL_DY)
    obs.append(L.make_object("pedal_rails", md, [m["black"]], 40.0))
    return obs
