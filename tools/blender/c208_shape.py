"""Cessna 208B Grand Caravan EX: the shape numbers every c208_*.py script shares (no bpy; numpy only).

Frame (exterior.glb, interior.glb, aircraft.json lights / hull / ramp): metres, x aft, y right, z up from the ground with
the aircraft standing on its gear. Fuselage station FS (inches, POH datum) -> x = fs(FS): the same mapping as config.json,
which sits 0.58 m further forward, so aircraft.json model.origin_m = ORIGIN_M and the structural positions in aircraft.json
lights / hull.json / ramp are this frame + ORIGIN_M.
Figures and sources: docs/knowledge/aircraft/c208_exterior.md. Differences kept on purpose, because the cabin is built round
them: the roof is 9 cm lower and the belly 17 cm lower than on the drawings, and the windscreen is steeper.
"""
import math

import numpy as np

import c208_foil


def fs(station):
    """Fuselage station (in) -> model x (m)."""
    return station * 0.0254 + 0.098


SPINNER_TIP_X = 0.24          # length 12.67 -> rudder trailing edge at 12.91
SPINNER_L, SPINNER_R = 0.53, 0.245
PROP_X = 0.60                 # propeller disc
THRUST_Z = 1.65               # propeller axis height (drawings 1.63 to 1.70)
PROP_R = 1.295                # McCauley 102 in
FIREWALL_X = fs(100)
TAIL_END_X = 12.91

# Fuselage sections: x, half width, z bottom, z of the widest line, z top, exponent bottom, exponent top.
# A side point at angle t (0 top .. pi bottom): y = w sin(t)^(2/n), z = zm + (zt - zm) cos(t)^(2/n) (bottom half mirrored).
SECTIONS = np.array([
    [0.86, 0.520, 1.28, 1.65, 2.020, 2.2, 2.2],   # nose ring, oval 1.04 x 0.74
    [1.00, 0.565, 1.16, 1.66, 2.075, 2.4, 2.3],
    [1.30, 0.610, 1.06, 1.66, 2.120, 2.6, 2.5],
    [1.80, 0.655, 1.01, 1.66, 2.160, 2.9, 2.6],
    [2.20, 0.685, 1.00, 1.66, 2.185, 3.1, 2.7],
    [2.53, 0.730, 1.00, 1.68, 2.220, 3.3, 2.8],
    [2.98, 0.810, 1.01, 1.72, 2.470, 3.5, 3.0],
    [3.43, 0.860, 1.02, 1.78, 2.640, 3.6, 3.8],
    [3.98, 0.875, 1.02, 1.80, 2.680, 3.6, 5.0],
    [6.32, 0.875, 1.02, 1.80, 2.680, 3.6, 5.0],   # roof flat to FS 245
    [7.34, 0.865, 1.02, 1.81, 2.665, 3.6, 4.6],   # belly level to FS 285
    [8.23, 0.760, 1.10, 1.86, 2.640, 3.3, 3.8],
    [9.14, 0.655, 1.30, 1.95, 2.590, 3.0, 2.9],
    [10.1, 0.515, 1.57, 2.04, 2.535, 2.7, 2.6],
    [11.1, 0.365, 1.84, 2.15, 2.480, 2.5, 2.5],
    [12.1, 0.215, 2.07, 2.26, 2.430, 2.4, 2.4],
    [12.6, 0.120, 2.18, 2.30, 2.410, 2.2, 2.2],
    [12.82, 0.045, 2.255, 2.30, 2.345, 2.0, 2.0],  # tail stinger, below the rudder
])
FUSE_X0, FUSE_X1 = float(SECTIONS[0, 0]), float(SECTIONS[-1, 0])
# The cockpit scripts (c208_interior.py and its parts) were drawn when the cabin sat 0.42 m further aft. They keep their own x
# and set DX = CABIN_DX: section() then reads the skin at x + DX, and c208_interior.py moves the finished cabin by it.
CABIN_DX = -0.42
DX = 0.0

# Wing: one straight taper, chord 2.09 at the centreline to 1.22 at the tip (MAC 1.687 with its leading edge at FS 177.57).
WING_LE_X, WING_LE_SLOPE = 4.419, 0.054
WING_ROOT_C, WING_C_SLOPE = 2.09, -0.1125
WING_TIP_Y = 7.50             # the moulded tip cap runs from here to the half span
WING_SPAN_HALF = 7.935
WING_ROOT_Z = 2.62            # chord line at the centreline (lower skin sits on the cabin roof)
FILLET = (0.80, 1.45, 0.34)   # root fillet ahead of the leading edge: full to |y|, gone at |y|, forward reach
DIHEDRAL = math.radians(3.0)
INCIDENCE_ROOT, INCIDENCE_TIP = math.radians(2.62), math.radians(-0.6)
FLAP_Y = (0.90, 5.77)         # BL 35 to 227.5
AIL_Y = (5.79, 7.50)          # BL 227.5 to 304 less the tip cap
FLAP_CF, AIL_CF = 0.30, 0.27  # control chord fractions on the lower skin
FLAP_SHROUD = 0.115           # flap chord left visible behind the upper skin
STRUT_WING_Y = 3.15           # strut on the wing (BL 124; and the fuselage end below)
STRUT_FUSE = (fs(190), 0.82, 1.14)

# Tail: hinge lines straight; the tailplane's leading edge and the fin sweep back.
STAB_Z = 2.44
STAB_HALF = 3.045             # tip cap out to 3.125 (span 6.25)
STAB_ROOT = (11.38, 1.32)     # LE x, chord at the centreline
STAB_TIP = (11.737, 0.77)
STAB_HORN_Y = 2.90            # outboard of this the elevator reaches the leading edge (balance horn)
ELEV_CF = 0.35
TAB_Y = (1.12, 2.64)          # elevator trim tab, both sides
FIN = {"root": (11.15, 2.42, 1.76), "tip": (12.26, 4.64, 0.65)}  # (LE x, z, chord)
FIN_HORN_Z = 4.24             # above this the rudder reaches the leading edge
RUDDER_CF = (0.369, 0.43)     # at the fin's root and tip
RUDDER_Z0 = 2.46              # rudder bottom, on the tail cone
FIN_TOP_Z = 4.71
DORSAL_X = fs(366)

# Gear (static: tyres on the ground): track 3.56, wheelbase 4.06.
NOSE_R, NOSE_W, MAIN_R, MAIN_W = 0.28, 0.203, 0.326, 0.221   # 22x8.00-8 and 8.50-10
NOSE_WHEEL = (1.52, 0.0, NOSE_R)
# config.json (flight model) uses x 0.58 m further forward: its main contacts are at x 5.0, ours at 5.58
ORIGIN_M = (-0.58, 0.0, 0.0)     # aircraft.json model.origin_m: structural position of this frame's origin
EYE = (4.30, -0.42, 2.28)        # pilot eye (cockpit.eye), in the cockpit scripts' x
MAIN_WHEEL_X, MAIN_TRACK_Y = 5.58, 1.78

# Cargo pod (belly): FS 100 to 366, bottom z, half width.
POD = {"x0": fs(100), "x1": fs(366), "z_bot": 0.70, "w": 0.65}


def wing_le(y):
    """Leading-edge x, chord and chord-line z at half span |y| (wing reference), with the root fillet ahead of it."""
    a = abs(y)
    le, c = WING_LE_X + WING_LE_SLOPE * a, WING_ROOT_C + WING_C_SLOPE * a
    f = min(max((FILLET[1] - a) / (FILLET[1] - FILLET[0]), 0.0), 1.0)
    g = FILLET[2] * f * f * (3 - 2 * f)
    return le - g, c + g, WING_ROOT_Z + a * math.tan(DIHEDRAL)


def _pchip(xs, ys, x):
    """Monotone cubic (Fritsch-Carlson) through (xs, ys) at x (array), clamped at the ends."""
    xs, ys = np.asarray(xs, float), np.asarray(ys, float)
    x = np.clip(np.asarray(x, float), xs[0], xs[-1])
    h = np.diff(xs)
    d = np.diff(ys) / h
    m = np.zeros_like(ys)
    m[0], m[-1] = d[0], d[-1]
    for k in range(1, len(xs) - 1):
        if d[k - 1] * d[k] > 0:
            w1, w2 = 2 * h[k] + h[k - 1], h[k] + 2 * h[k - 1]
            m[k] = (w1 + w2) / (w1 / d[k - 1] + w2 / d[k])
    i = np.clip(np.searchsorted(xs, x) - 1, 0, len(xs) - 2)
    t = (x - xs[i]) / h[i]
    t2, t3 = t * t, t * t * t
    return ((2 * t3 - 3 * t2 + 1) * ys[i] + (t3 - 2 * t2 + t) * h[i] * m[i]
            + (-2 * t3 + 3 * t2) * ys[i + 1] + (t3 - t2) * h[i] * m[i + 1])


def section(x):
    """Section values at x (scalar or array): dict of w, zb, zm, zt, nb, nt."""
    keys = ("w", "zb", "zm", "zt", "nb", "nt")
    x = np.asarray(x, float) + DX
    return {k: _pchip(SECTIONS[:, 0], SECTIONS[:, i + 1], x) for i, k in enumerate(keys)}


def fuse_point(x, t, side=1.0, inset=0.0):
    """Skin point(s) at station x, angle t (0 top .. pi bottom), side +1 right / -1 left; inset moves it inward (m)."""
    s = section(x)
    st, ct = np.sin(t), np.cos(t)
    y = (s["w"] - inset) * np.abs(st) ** (2.0 / s["nt"])
    up = ct >= 0
    zt = s["zm"] + (s["zt"] - s["zm"] - inset) * np.abs(ct) ** (2.0 / s["nt"])
    zb = s["zm"] - (s["zm"] - s["zb"] - inset) * np.abs(ct) ** (2.0 / s["nb"])
    return np.stack([np.broadcast_to(x, np.shape(y)), side * y, np.where(up, zt, zb)], axis=-1)


def theta_for_z(x, z):
    """Angle t (0..pi) of the side point at height z on station x (bisection; z clamped to the section)."""
    lo, hi = np.zeros(np.shape(z)), np.full(np.shape(z), math.pi)
    for _ in range(40):
        mid = 0.5 * (lo + hi)
        zz = fuse_point(x, mid)[..., 2]
        above = zz > z
        lo, hi = np.where(above, mid, lo), np.where(above, hi, mid)
    return 0.5 * (lo + hi)


def theta_for_y(x, y):
    """Angle t (0..pi/2) of the upper point at half width |y| on station x."""
    lo, hi = np.zeros(np.shape(y)), np.full(np.shape(y), math.pi / 2)
    for _ in range(40):
        mid = 0.5 * (lo + hi)
        yy = fuse_point(x, mid)[..., 1]
        inside = yy < np.abs(y)
        lo, hi = np.where(inside, mid, lo), np.where(inside, hi, mid)
    return 0.5 * (lo + hi)


def wing_twist(y):
    f = min(abs(y) / WING_SPAN_HALF, 1.0)
    return INCIDENCE_ROOT + f * (INCIDENCE_TIP - INCIDENCE_ROOT)


def wing_point(y, xc, zc_over_c):
    """Point on the wing at span y for chord fraction xc and thickness offset z/c (twist about the quarter chord)."""
    le, c, z0 = wing_le(y)
    a = wing_twist(y)
    dx, dz = (xc - 0.25) * c, zc_over_c * c
    x = le + 0.25 * c + dx * math.cos(a) + dz * math.sin(a)
    z = z0 + dz * math.cos(a) - dx * math.sin(a)
    return (x, y, z)


def wing_tc(y):
    """Thickness ratio: NACA 23017 at the root to 23012 at the tip (the fillet's longer chord keeps the wing's depth)."""
    a = abs(y)
    c0 = WING_ROOT_C + WING_C_SLOPE * a
    return (0.174 - 0.054 * min(a / WING_SPAN_HALF, 1.0)) * c0 / wing_le(y)[1]


def wing_z(y, xc, upper=True):
    """Upper or lower skin height z/c at chord fraction(s) xc."""
    camber, half = c208_foil.camber230(xc), c208_foil.thickness(xc, wing_tc(y))
    return camber + half if upper else camber - half


ARC_HALF = 1.80   # metres of skin either side of the widest line that the paint islands hold


def _arc_table():
    """Distance along the skin (m) from the widest line, up negative, on a grid of stations and angles."""
    q = 0.5 * (1 - np.cos(np.linspace(0, math.pi, 121)))            # close together where the section turns sharply
    t = np.concatenate([q * math.pi / 2, math.pi / 2 + q[1:] * math.pi / 2])
    x = np.linspace(FUSE_X0, FUSE_X1, 300)
    p = fuse_point(*np.meshgrid(x, t, indexing="ij"))
    d = np.concatenate([np.zeros((len(x), 1)), np.cumsum(np.linalg.norm(np.diff(p[..., 1:], axis=1), axis=-1), axis=1)], 1)
    return x, t, d - d[:, 120:121]


_ARC = []


def arc(x, t):
    """Skin distance v (m) of angle t from the widest line at station x; runs on past the centre lines."""
    if not _ARC:
        _ARC.extend(_arc_table())
    gx, gt, gv = _ARC
    x, t = np.broadcast_arrays(np.asarray(x, float), np.asarray(t, float))
    m = np.where(t < 0, -t, np.where(t > math.pi, 2 * math.pi - t, t))
    i = np.clip((x - gx[0]) / (gx[1] - gx[0]), 0, len(gx) - 1.001)
    j = np.clip(np.searchsorted(gt, m) - 1, 0, len(gt) - 2)
    a, b, i = i - i.astype(int), (m - gt[j]) / (gt[j + 1] - gt[j]), i.astype(int)

    def row(k):
        return gv[k, j] * (1 - b) + gv[k, j + 1] * b
    v = row(i) * (1 - a) + row(i + 1) * a
    top, bot = (gv[i, c] * (1 - a) + gv[i + 1, c] * a for c in (0, -1))
    return np.where(t < 0, 2 * top - v, np.where(t > math.pi, 2 * bot - v, v))


def angle_at(x, v):
    """Inverse of arc for a station x and an array of skin distances v (clamped to the section)."""
    if not _ARC:
        arc(FUSE_X0, 0.0)
    gx, gt, gv = _ARC
    k = min(max((float(x) - gx[0]) / (gx[1] - gx[0]), 0), len(gx) - 1.001)
    i, a = int(k), k - int(k)
    return np.interp(v, gv[i] * (1 - a) + gv[i + 1] * a, gt)


def even_angles(x, n):
    """n + 1 angles from top to bottom at station x, evenly spaced along the skin, a little closer at the corners."""
    t = angle_at(x, np.linspace(float(arc(x, 0.0)), float(arc(x, math.pi)), 400))
    p = fuse_point(np.full(400, float(x)), t)[:, 1:]
    e = np.diff(p, axis=0)
    d = np.linalg.norm(e, axis=1)
    h = np.unwrap(np.arctan2(e[:, 1], e[:, 0]))
    w = d / max(d.sum(), 1e-9) + 0.35 * np.abs(np.gradient(h)) / math.pi
    c = np.concatenate([[0], np.cumsum(w)])
    return np.interp(np.linspace(0, c[-1], n + 1), c, t)
