"""c208 exterior: fixed tricycle gear: tubular spring main legs, oil-strut nose leg with fork, torque links and drag link.
Propeller: c208_prop.py.

build(mats) -> (objects, pivots). Pivots as convert_c172p: pivot_steer_nose (strut axis, up) carrying pivot_wheel_nose;
pivot_wheel_main_L / _R and pivot_wheel_nose with +X toward -y (+angle rolls forward). Tyres use the material "wheel_mat"
(AircraftModel.lift_tyres). Sizes: docs/knowledge/aircraft/c208_exterior.md section 5.
"""
import math

import numpy as np

import c208_atlas as A
import c208_lib as L
import c208_prop
import c208_shape as S
from c208_fuselage import box
from c208_solids import add, solids

RIM = {"nose": 0.108, "main": 0.134}         # 8 in and 10 in rims with their flanges


def tyre(r, w, rim):
    """Section of a tyre from bead to bead: (offset along the axle, radius): round shoulders and four tread grooves."""
    h = 0.5 * w
    t = np.linspace(-1.32, 1.32, 27)
    s = np.sign(np.sin(t)) * np.abs(np.sin(t)) ** 0.85 * h
    rr = rim + (r - rim) * np.clip(np.cos(t), 0, 1) ** 0.42
    p = [(a, b) for a, b in zip(s, rr) if abs(a) > 0.62 * h]
    tread = []
    for g in (-0.42, -0.14, 0.14, 0.42):
        for d, c in ((-0.055, 0.0), (-0.035, 0.008), (0.035, 0.008), (0.055, 0.0)):
            a = (g + d) * h
            tread.append((a, r - 0.045 * r * abs(a / h) ** 3 - c))
    left, right = [q for q in p if q[0] < 0], [q for q in p if q[0] > 0]
    bead = 0.74 * h
    return [(-bead, rim - 0.012)] + left + tread + right + [(bead, rim - 0.012)]


def wheel(md, centre, r, w, rim, m_tyre, m_hub, m_black):
    ax = (0, 1.0, 0)
    c = np.asarray(centre, float)
    add(md, solids.lathe(c, ax, tyre(r, w, rim), 64), m_tyre)
    h = 0.74 * 0.5 * w
    dish = [(h + 0.003, rim - 0.002), (h + 0.006, rim - 0.008), (h, rim - 0.016), (h - 0.028, rim - 0.024), (h - 0.034, 0.052),
            (h - 0.006, 0.040), (h + 0.008, 0.034), (h + 0.012, 0.024), (h + 0.012, 0.0)]
    add(md, solids.lathe(c, ax, [(-a, b) for a, b in dish[::-1]] + dish, 48), m_hub)
    for s in (-1, 1):
        for k in range(8):
            q = 2 * math.pi * k / 8
            p = c + (0.077 * math.cos(q), s * (h - 0.033), 0.077 * math.sin(q))
            add(md, solids.lathe(p, (0, s, 0), [(0, 0.0095), (0.009, 0.0095), (0.011, 0.007)], 6), m_black)


def nose_gear(mats):
    x, y, z = S.NOSE_WHEEL
    axle = np.array((x, 0.0, z))
    crown, top = np.array((x + 0.045, 0.0, z + S.NOSE_R + 0.075)), np.array((x + 0.135, 0.0, 1.10))
    up = solids.unit(top - crown)
    steer = L.empty("pivot_steer_nose", tuple(crown), tuple(top))
    md = L.MeshData()
    add(md, solids.lathe(top, -up, [(0, 0.060), (0.20, 0.060), (0.205, 0.066), (0.235, 0.066), (0.24, 0.045)], 32), 1)      # barrel
    add(md, solids.tube([crown, top], 0.040, 28), 2)                                                                       # chrome
    add(md, solids.lathe(crown - up * 0.02, up, [(0, 0.050), (0.06, 0.056), (0.085, 0.050)], 28), 1)
    for s in (-1, 1):                                                                                                  # fork
        arm = [crown + (0, s * 0.03, 0.015), crown + (0, s * 0.115, 0.012), crown + (-0.012, s * 0.158, -0.045),
               axle + (0.012, s * 0.162, 0.14), axle + (0, s * 0.160, 0.0)]
        add(md, solids.tube(solids.spline(arm, 6), np.interp(np.linspace(0, 1, 25), (0, 0.4, 1), (0.034, 0.030, 0.024)), 16, 0.62, up=(0, 0, 1)), 1)
        add(md, solids.lathe(axle + (0, s * 0.140, 0), (0, s, 0), [(0, 0.026), (0.036, 0.026), (0.042, 0.018)], 20), 0)
    add(md, solids.tube([axle - (0, 0.15, 0), axle + (0, 0.15, 0)], 0.016, 14), 0)
    a, b = crown + up * 0.045 - (0.045, 0, 0), top - up * 0.225 - (0.055, 0, 0)                                          # torque links
    knee = 0.5 * (a + b) - (0.135, 0, 0)
    for p, q in ((a, knee), (b, knee)):
        for s in (-1, 1):
            d = np.array((0, s * 0.030, 0))
            add(md, solids.tube([p + d, q + d * 0.35], (0.011, 0.009), 10, 1.5), 1)
        add(md, solids.lathe(p - (0, 0.042, 0), (0, 1, 0), [(0, 0.013), (0.084, 0.013)], 14), 0)
    add(md, solids.lathe(knee - (0, 0.024, 0), (0, 1, 0), [(0, 0.012), (0.048, 0.012)], 14), 0)
    strut = L.make_object("nose_strut", md, [mats["metal"], mats["fuse_white"], mats["chrome"]], 40.0)
    L.reparent([strut], steer)
    md = L.MeshData()                                                         # spring-steel drag link: does not turn with the wheel
    link = solids.spline([crown + (0.05, 0, 0.0), crown + (0.32, 0, 0.13), crown + (0.68, 0, 0.27), (2.44, 0, 1.02)], 6)
    add(md, solids.tube(link, 0.030, 16, 0.45, up=(0, 0, 1)), 0)
    drag = L.make_object("nose_drag_link", md, [mats["fuse_white"]], 40.0)
    wpiv = L.empty("pivot_wheel_nose", (x, 0.1, z), (x, -0.1, z), parent=steer)
    md = L.MeshData()
    wheel(md, axle, S.NOSE_R, S.NOSE_W, RIM["nose"], 0, 1, 2)
    nw = L.make_object("nose_wheel", md, [mats["tyre"], mats["hub"], mats["black"]], 40.0)
    L.reparent([nw], wpiv)
    return [strut, drag, nw], {"steer_nose": {"p1": list(crown), "p2": list(top)},
                               "wheel_nose": {"p1": [x, 0.1, z], "p2": [x, -0.1, z], "parent": "steer_nose"}}


LEG_TURN = A.LEG_RECT[1][3] / A.FUSE[1]


def leg_uv(side, a, b, n, k):
    """UVs of a tube of n rings with k points, laid along a..b of the leg's paint island."""
    return [A.uv(A.LEG_RECT[side], A.FUSE, a + (b - a) * i / (n - 1), (j + 0.5) / k) for i in range(n) for j in range(k)] + \
        [A.uv(A.LEG_RECT[side], A.FUSE, v, 0.5) for v in (a, b)]


def main_gear(side, mats):
    sn = "L" if side < 0 else "R"
    x, z = S.MAIN_WHEEL_X, S.MAIN_R
    w = np.array((x, side * S.MAIN_TRACK_Y, z))
    m = np.array((1, side, 1.0))
    path = solids.spline([np.array(p) * m for p in ((x - 0.07, 0.45, 1.09), (x - 0.065, 0.78, 1.075), (x - 0.05, 1.00, 0.955),
                                                    (x - 0.03, 1.28, 0.66), (x, S.MAIN_TRACK_Y - 0.175, z + 0.015))], 8)
    md = L.MeshData()
    n, k = len(path), 22
    f = np.linspace(0, 1, n)
    add(md, solids.tube(path, np.interp(f, (0, 0.5, 1), (0.050, 0.046, 0.038)), k), 0, leg_uv(side, 0.0, 0.55, n, k), turn=LEG_TURN)
    c = np.array((x - 0.06, side * 0.80, 1.075))                              # teardrop fairing where the leg leaves the body
    s = 0.5 * (1 - np.cos(np.linspace(0, math.pi, 24)))
    h = np.sqrt(s) * (1 - s) ** 0.75 / 0.4885
    a = np.linspace(0, 2 * math.pi, 28, endpoint=False)
    R = np.stack([np.stack([np.full(28, c[0] - 0.42 + 1.14 * t), c[1] + side * 0.02 + 0.14 * q * np.cos(a), c[2] - 0.01 + 0.13 * q * np.sin(a)], 1)
                  for t, q in zip(s, np.maximum(h, 0.004))])
    add(md, solids.outward(solids.rings(R)), 0, leg_uv(side, 0.6, 1.0, 24, 28), turn=LEG_TURN)
    i0, i1 = int(n * 0.30), int(n * 0.56)
    add(md, solids.tube(path[i0:i1], np.concatenate([[0.053], np.full(i1 - i0 - 2, 0.057), [0.053]]), 24), 1)     # black sleeve
    d = solids.unit(path[-1] - path[-3])
    add(md, solids.lathe(path[-1] - d * 0.05, d, [(0, 0.045), (0.02, 0.050), (0.07, 0.050), (0.08, 0.040)], 24), 2)
    add(md, solids.tube(path[i1 - 2:] + np.array((0.052, 0, 0.004)), 0.0045, 8), 1)                                # brake hose
    leg = L.make_object("main_leg_" + sn, md, [mats["fuse"], mats["black"], mats["metal"]], 40.0)
    md = L.MeshData()
    disc = w - (0, side * 0.105, 0)
    add(md, solids.lathe(disc, (0, side, 0), [(-0.006, 0.0), (-0.006, 0.118), (0.006, 0.118), (0.006, 0.0)], 44), 0)
    add(md, solids.tube([path[-1], w], 0.026, 18), 0)                                                              # axle
    for q in (0.55, 1.05):                                                                                         # caliper
        p = disc + (-0.104 * math.cos(q - 0.8), 0, 0.104 * math.sin(q + 0.25))
        add(md, solids.lathe(p - (0, side * 0.034, 0), (0, side, 0), [(0, 0.026), (0.052, 0.026), (0.056, 0.020)], 20), 1)
    box(md, disc + (-0.085, -side * 0.012, 0.085), (0.034, 0, 0.034), (0, 0.022, 0), (-0.026, 0, 0.026), 1)
    brake = L.make_object("brake_" + sn, md, [mats["metal"], mats["black"]], 40.0)
    p1, p2 = (x, side * (S.MAIN_TRACK_Y - 0.1), z), (x, side * (S.MAIN_TRACK_Y + 0.1), z)
    if side > 0:
        p1, p2 = p2, p1
    wp = L.empty("pivot_wheel_main_" + sn, p1, p2)
    md = L.MeshData()
    wheel(md, w, S.MAIN_R, S.MAIN_W, RIM["main"], 0, 1, 2)
    wh = L.make_object("main_wheel_" + sn, md, [mats["tyre"], mats["hub"], mats["black"]], 40.0)
    L.reparent([wh], wp)
    return [leg, brake, wh], {"wheel_main_" + sn: {"p1": list(p1), "p2": list(p2)}}


def build(mats):
    obs, piv = [], {}
    for part in (nose_gear(mats), main_gear(-1, mats), main_gear(1, mats), c208_prop.build(mats)):
        obs += part[0]
        piv.update(part[1])
    for v in piv.values():
        v["p1"] = [round(float(c), 4) for c in v["p1"]]
        v["p2"] = [round(float(c), 4) for c in v["p2"]]
    return obs, piv
