"""c208 exterior: aerials (VHF blades, GPS pads, belly blades, ELT whip, pod radome), the tail stinger's tie-down, and the
light housings (nav and strobe in the moulded wing tips, beacon on the fin's front corner, white light on the stinger).

build(mats) -> objects. LIGHTS holds the model positions behind aircraft.json "lights" (structural = these + ORIGIN_M).
"""
import math

import numpy as np

import c208_lib as L
import c208_shape as S
import c208_tail
import c208_wing
import c208_wing_parts as WP
from c208_solids import add, solids


def tip_front(side, y, xc):
    return np.array(c208_wing.pt(side * y, xc, 0.0))


NAV_Y, STROBE_Y = 7.66, 7.80
BEACON = np.array(c208_tail.fin_pt(S.FIN_TOP_Z, 0.36, 0.0))
LIGHTS = {"tail": (S.FUSE_X1 + 0.045, 0.0, 2.30), "beacon": tuple(BEACON + (0, 0, 0.045))}
for _s, _n in ((-1, "L"), (1, "R")):
    LIGHTS["nav_" + _n] = tuple(tip_front(_s, NAV_Y, 0.0) + (-0.012, 0, 0))
    LIGHTS["strobe_" + _n] = tuple(tip_front(_s, STROBE_Y, 0.0) + (-0.010, _s * 0.01, 0))
    for _k, _y in WP.LAMPS.items():
        LIGHTS["%s_%s" % (_k, _n)] = tuple(WP.lamp_centre(_s * _y))


def blade_aerial(base, h, chord, rake, down=False):
    """A raked streamlined blade standing on (or hanging from) base."""
    q = solids.foil(9, 0.13)
    rows = []
    for f in (0.0, 0.25, 0.5, 0.75, 0.93, 1.0):
        c = chord * (1 - 0.42 * f) * (1.0 if f < 0.95 else 0.86)
        rows.append(np.stack([base[0] + rake * f + q[:, 0] * c, base[1] + q[:, 1] * c, np.full(len(q), base[2] + (-h if down else h) * f)], 1))
    return solids.outward(solids.rings(np.array(rows)))


def pad(c, a, b, h):
    """Low oval pad (half length a, half width b, height h)."""
    t = np.linspace(0, 2 * math.pi, 28, endpoint=False)
    rows = [np.stack([c[0] + a * r * np.cos(t), c[1] + b * r * np.sin(t), np.full(28, c[2] + z)], 1)
            for r, z in ((1.05, -0.02), (1.0, 0.25 * h), (0.93, 0.62 * h), (0.75, 0.88 * h), (0.40, h))]
    return solids.outward(solids.rings(np.array(rows)))


def top(x):
    return float(S.section(x)["zt"])


def wing_top(x):
    """Upper skin of the wing over the cabin at station x."""
    le, c, _ = S.wing_le(0.0)
    xc = (x - le) / c
    return S.wing_point(0.0, xc, float(S.wing_z(0.0, xc)))[2]


def build(mats):
    md = L.MeshData()
    for x in (4.95, 5.75):
        add(md, blade_aerial((x, 0.0, wing_top(x) - 0.012), 0.30, 0.17, 0.13), 1)
    for x, h, c in ((9.75, 0.15, 0.12), (10.45, 0.12, 0.10)):
        add(md, blade_aerial((x, 0.0, float(S.section(x)["zb"]) + 0.012), h, c, 0.06, down=True), 0)
    for x, y in ((3.66, -0.16), (3.66, 0.16), (7.05, 0.0)):
        add(md, pad((x, y, top(x) - 0.004), 0.062, 0.042, 0.020), 1)
    p = solids.dome((5.55, 0.0, S.POD["z_bot"] + 0.004), (0, 0, -1), 0.075, 0.045, 32, 8, base=0.01)
    add(md, p, 0)
    a = np.array((9.02, 0.0, top(9.02) - 0.01))
    add(md, solids.lathe(a, (0.25, 0, 1), [(0, 0.016), (0.03, 0.012), (0.035, 0.005)], 14), 0)
    add(md, solids.tube([a, a + (0.10, 0, 0.18), a + (0.24, 0, 0.40)], (0.0035, 0.003, 0.002), 8), 0)
    t = np.linspace(0, 2 * math.pi, 17)
    add(md, solids.tube([(12.55 + 0.026 * math.sin(q), 0.0, float(S.section(12.55)["zb"]) - 0.020 - 0.026 * math.cos(q)) for q in t], 0.0045, 8), 2)
    ob = [L.make_object("aerials", md, [mats["black"], mats["fuse_white"], mats["metal"]], 40.0)]
    md = L.MeshData()
    for s, n, m in ((-1, "L", 0), (1, "R", 1)):
        add(md, solids.dome(np.array(LIGHTS["nav_" + n]) + (0.030, 0, 0), (-1, 0, 0), 0.026, 0.042, 20, 7, base=0.01), m)
        add(md, solids.dome(np.array(LIGHTS["strobe_" + n]) + (0.026, 0, 0), (-1, s * 0.4, 0), 0.020, 0.032, 18, 6, base=0.01), 2)
    add(md, solids.dome(np.array(LIGHTS["tail"]) - (0.028, 0, 0), (1, 0, 0), 0.027, 0.040, 20, 7, base=0.02), 2)
    b = BEACON
    add(md, solids.lathe(b - (0, 0, 0.03), (0, 0, 1), [(0, 0.046), (0.038, 0.046), (0.042, 0.041)], 28), 3)
    add(md, solids.dome(b + (0, 0, 0.012), (0, 0, 1), 0.040, 0.075, 28, 9), 0)
    ob.append(L.make_object("light_lenses", md, [mats[k] for k in ("lens_red", "lens_green", "lens", "metal")], 40.0))
    return ob
