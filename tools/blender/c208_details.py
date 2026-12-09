"""c208 exterior: antennas (VHF blades, GPS domes, belly blades, ELT whip) and the light housings (wing-tip nav and strobe
lenses, beacon on the fin top, white tail light on the tail-cone tip).

build(mats) -> objects. LIGHTS holds the structural positions aircraft.json "lights" uses.
"""
import math

import numpy as np

import c208_lib as L
import c208_shape as S
from c208_fuselage import tube
from c208_gear import lathe

TIP_LE = S.wing_point(S.WING_SPAN_HALF - 0.04, 0.05, 0.0)
LIGHTS = {
    "nav_L": (TIP_LE[0] - 0.02, -S.WING_SPAN_HALF + 0.02, TIP_LE[2]),
    "nav_R": (TIP_LE[0] - 0.02, S.WING_SPAN_HALF - 0.02, TIP_LE[2]),
    "tail": (12.77, 0.0, 2.29),
    "beacon": (12.42, 0.0, S.FIN_TOP_Z + 0.05),
}


def blade_antenna(md, base, h, chord, sweep, mat, down=False):
    """A thin swept blade antenna standing on base (x, y, z)."""
    x, y, z = base
    sg = -1.0 if down else 1.0
    t = 0.006
    quad = [(x, z), (x + chord, z), (x + sweep + chord * 0.5, z + sg * h), (x + sweep, z + sg * h)]
    vs = [[md.vert((qx, y + s * t, qz)) for qx, qz in quad] for s in (-1, 1)]
    md.face(vs[1] if not down else vs[1][::-1], None, mat)
    md.face(vs[0][::-1] if not down else vs[0], None, mat)
    for i in range(4):
        j = (i + 1) % 4
        q = [vs[0][i], vs[0][j], vs[1][j], vs[1][i]]
        md.face(q[::-1] if down else q, None, mat)


def dome(md, centre, r, h, axis, mat, n=12):
    prof = [(r * math.cos(a), h * math.sin(a)) for a in np.linspace(0, math.pi / 2, 5)]
    prof[-1] = (0.001, h)
    lathe(md, centre, axis, prof, n, mat)


def build(mats):
    md = L.MeshData()
    for x in (6.90, 7.85):
        blade_antenna(md, (x, 0.0, S.section(x)["zt"] - 0.01), 0.30, 0.16, 0.12, 0)
    blade_antenna(md, (9.6, 0.0, S.section(9.6)["zb"] + 0.01), 0.16, 0.12, 0.06, 0, down=True)
    blade_antenna(md, (10.3, 0.0, S.section(10.3)["zb"] + 0.01), 0.12, 0.10, 0.05, 0, down=True)
    tube(md, [(10.5, 0.0, S.section(10.5)["zt"] - 0.01), (10.62, 0.0, S.section(10.5)["zt"] + 0.40)], 0.006, 0, n=6)
    for x in (3.95, 4.20):
        dome(md, (x, 0.0, S.section(x)["zt"] - 0.005), 0.07, 0.03, (0, 0, 1), 1)
    ob = [L.make_object("antennas", md, [mats["black"], mats["fuse_white"]], 40.0)]
    md = L.MeshData()
    for k, mat in (("nav_L", 0), ("nav_R", 1)):
        x, y, z = LIGHTS[k]
        dome(md, (x + 0.04, y, z), 0.035, 0.06, (-1, 0, 0), mat, n=10)
    dome(md, LIGHTS["tail"], 0.025, 0.03, (1, 0, 0), 2, n=10)
    bx, by, bz = LIGHTS["beacon"]
    dome(md, (bx, by, bz - 0.05), 0.04, 0.06, (0, 0, 1), 3, n=12)
    ob.append(L.make_object("light_lenses", md, [mats["lens_red"], mats["lens_green"], mats["lens"], mats["lens_red"]], 50.0))
    return ob
