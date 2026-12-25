"""c208 exterior: small parts of the wing. Landing and taxi lamps in each leading edge, vortex generators, pitot-static tubes,
root air inlets, fuel caps and vents, stall vane, tie-down rings, static wicks.

build(mats) -> objects; wicks(md, side, mat) adds the aileron's own. Positions: docs/knowledge/aircraft/c208_exterior.md.
"""
import math

import numpy as np

import c208_foil as F
import c208_lib as L
import c208_shape as S
from c208_solids import add, solids

LAMP_Y = (4.75, 5.13)                  # window in the leading edge (BL 187 to 202)
LAMPS = {"taxi": 4.85, "landing": 5.03}
PITOT_Y = 4.71


def at(side, y, xc, upper=True, out=0.0):
    """Point on the wing skin and the outward normal."""
    z = float(S.wing_z(y, xc, upper))
    p = np.array(S.wing_point(side * y, xc, z))
    a, b = (np.array(S.wing_point(side * y, xc + d, float(S.wing_z(y, xc + d, upper)))) for d in (-0.004, 0.004))
    t = (b - a) / np.linalg.norm(b - a)
    n = np.array((-t[2], 0.0, t[0])) * (1 if upper else -1)
    return p + n * out, n


def le_patch(md, side, y0, y1, mat, x_lo, x_up, out):
    """A patch over the leading edge from x_lo on the lower skin round to x_up on the upper, pushed out."""
    rows = []
    for y in np.linspace(y0, y1, 7):
        lo, up = F.front(9, x_lo)[::-1][:-1], F.front(7, x_up)
        c = np.array(S.wing_point(side * y, 0.06, 0.0))
        p = [S.wing_point(side * y, b, float(S.wing_z(y, b, False))) for b in lo] + \
            [S.wing_point(side * y, b, float(S.wing_z(y, b))) for b in up]
        rows.append([np.array(q) + out * (np.array(q) - c) / np.linalg.norm(np.array(q) - c) for q in p])
    md.grid(rows if side > 0 else rows[::-1], None, mat, flip=True)


def lamp_centre(y):
    """Middle of a lamp's glass, just inside the leading-edge window."""
    return np.array(S.wing_point(y, 0.012, -0.012))


def lamps(md, side, m_black, m_metal, m_lens, m_glass):
    le_patch(md, side, *LAMP_Y, m_black, 0.075, 0.030, 0.002)
    for y in LAMPS.values():
        c = lamp_centre(side * y) + (0.012, 0, 0)
        add(md, solids.lathe(c, (-1, 0, -0.08), [(0.0, 0.066), (0.012, 0.066), (0.014, 0.058)], 28), m_metal)
        add(md, solids.dome(c + (-0.013, 0, -0.001), (-1, 0, -0.08), 0.057, 0.007, 28, 4), m_lens)
    le_patch(md, side, *LAMP_Y, m_glass, 0.075, 0.030, 0.024)


def plate(md, p, n, chord, h, mat, yaw=0.0, t=0.0015):
    """A vortex generator: a small thin fin standing on the skin, its leading edge raked."""
    n = n / np.linalg.norm(n)
    c = np.array((math.cos(yaw), math.sin(yaw), 0.0))
    c = c - n * (c @ n)
    s = np.cross(n, c)
    q = [p - c * chord / 2 - n * 0.003, p + c * chord / 2 - n * 0.003, p + c * chord / 2 + n * h, p - c * chord * 0.05 + n * h]
    v = [[md.vert(k + s * w * t) for k in q] for w in (-1, 1)]
    md.face(v[1], None, mat)
    md.face(v[0][::-1], None, mat)
    for i in range(4):
        j = (i + 1) % 4
        md.face([v[0][i], v[0][j], v[1][j], v[1][i]], None, mat)


def pitot(md, side, m_metal, m_black):
    """Pitot-static tube on a short mast under each wing, reaching about 0.6 m ahead of the leading edge."""
    p, _ = at(side, PITOT_Y, 0.10, False)
    x = S.wing_le(PITOT_Y)[0] - 0.58
    mast = [p + (0.03, 0, 0.02), p + (0.0, 0, -0.05), p + (-0.06, 0, -0.095), p + (-0.14, 0, -0.105)]
    add(md, solids.tube(solids.spline(mast, 5), np.linspace(0.022, 0.014, 16), 14), m_metal)
    a = p + (-0.13, 0, -0.105)
    add(md, solids.lathe(a, (-1, 0, 0), [(0, 0.014), (a[0] - x - 0.05, 0.013), (a[0] - x, 0.0095), (a[0] - x, 0.006)], 18), m_metal)
    add(md, solids.lathe((x - 0.0005, a[1], a[2]), (-1, 0, 0), [(0, 0.006), (0.0008, 0.006)], 12), m_black)


def wick(p, d, n=0.14):
    d = solids.unit(d)
    return solids.tube([p, p + d * 0.03, p + d * 0.031, p + d * n], [0.0032, 0.0032, 0.0018, 0.0012], 6)


def wicks(md, side, mat, ys=(6.58, 7.04, 7.42)):
    for y in ys:
        add(md, wick(np.array(S.wing_point(side * y, 0.995, 0.0)), (1, 0, -0.1)), mat)


def build(mats):
    md = L.MeshData()
    for s in (-1, 1):
        lamps(md, s, 0, 1, 2, 3)
    obs = [L.make_object("wing_lamp_lenses", md, [mats[k] for k in ("black", "metal", "lamp", "glass")], 40.0)]
    md = L.MeshData()
    for s in (-1, 1):
        for y in np.arange(1.75, 7.4, 0.55):                                  # behind the leading edge
            p, n = at(s, y, 0.075)
            plate(md, p, n, 0.045, 0.016, 0, yaw=s * 0.26)
        pitot(md, s, 1, 0)
        p = np.array(S.wing_point(s * 1.03, 0.0, 0.0))                         # round cabin-air inlet in the fillet
        add(md, solids.lathe(p + (0.03, 0, 0), (-1, 0, 0), [(0, 0.052), (0.028, 0.050), (0.038, 0.045), (0.036, 0.038), (0.0, 0.034)], 28), 2)
        add(md, solids.lathe(p + (0.012, 0, 0), (-1, 0, 0), [(0, 0.040), (0.004, 0.040)], 24), 0)
        p, n = at(s, 5.28, 0.22)                                              # fuel cap
        add(md, solids.lathe(p - n * 0.003, n, [(0, 0.052), (0.005, 0.052), (0.007, 0.046), (0.0055, 0.044), (0.0055, 0.0)], 28), 1)
        p, _ = at(s, 5.65, 0.66, False)                                       # fuel vent
        add(md, solids.tube([p + (0, 0, 0.01), p + (0.02, 0, -0.03), p + (0.07, 0, -0.045)], 0.009, 10), 1)
        p, _ = at(s, 3.60, 0.32, False)                                       # tie-down ring
        a = np.linspace(0, 2 * math.pi, 17)
        add(md, solids.tube([p + (0.024 * math.sin(q), 0, -0.022 - 0.024 * math.cos(q)) for q in a], 0.004, 6), 1)
        add(md, wick(np.array(S.wing_point(s * 7.72, 0.995, 0.0)), (1, s * 0.1, -0.1)), 0)
    p = np.array(S.wing_point(-3.3, 0.004, -0.018))                            # stall warning vane, left
    add(md, solids.tube([p + (0.02, 0, 0), p - (0.035, 0, 0.004)], (0.014, 0.011), 8, 0.18), 1)
    obs.append(L.make_object("wing_details", md, [mats[k] for k in ("black", "metal", "fuse_white")], 40.0))
    return obs
