"""Cessna 208B Grand Caravan EX: the shape numbers every c208_*.py script shares (no bpy; numpy only).

Frame (exterior.glb, interior.glb, aircraft.json lights / hull / ramp): metres, x aft from the POH datum (2.54 m = 100 in
ahead of the firewall front face), y right, z up from the ground with the aircraft standing on its gear. The flight
model (config.json) sits 0.58 m further forward, so aircraft.json model.origin_m = ORIGIN_M and the structural
positions in aircraft.json lights / hull.json / ramp are this frame + ORIGIN_M.
Public figures (docs/C208-PLAN.md): span 15.88, length 12.67, height 4.71, propeller about 2.54 m. The rest (stations,
heights, sections) is drawn from side and plan views and is approximate.
"""
import math

import numpy as np

SPINNER_TIP_X = 0.24          # length 12.67 -> rudder trailing edge at 12.91
PROP_X = 0.62                 # propeller disc
THRUST_Z = 1.80               # propeller axis height (tip clearance 0.53 m)
PROP_R = 1.27
FIREWALL_X = 2.54
TAIL_END_X = 12.91

# Fuselage sections: x, half width, z bottom, z of the widest line, z top, exponent bottom, exponent top.
# A side point at angle t (0 top .. pi bottom): y = w sin(t)^(2/n), z = zm + (zt - zm) cos(t)^(2/n) (bottom half mirrored).
SECTIONS = np.array([
    [0.66, 0.27, 1.38, 1.80, 2.06, 2.2, 2.1],
    [0.80, 0.36, 1.26, 1.78, 2.10, 2.4, 2.3],
    [1.05, 0.44, 1.14, 1.72, 2.11, 2.6, 2.5],
    [1.60, 0.54, 1.04, 1.68, 2.12, 2.9, 2.6],
    [2.30, 0.62, 0.99, 1.66, 2.15, 3.1, 2.7],
    [2.95, 0.72, 0.96, 1.68, 2.21, 3.3, 2.8],
    [3.40, 0.81, 0.95, 1.72, 2.47, 3.5, 3.0],
    [3.85, 0.86, 0.95, 1.78, 2.64, 3.6, 3.8],
    [4.40, 0.875, 0.95, 1.80, 2.68, 3.6, 5.0],
    [7.40, 0.875, 0.95, 1.80, 2.68, 3.6, 5.0],
    [8.10, 0.83, 1.01, 1.84, 2.66, 3.4, 4.0],
    [9.00, 0.70, 1.22, 1.92, 2.60, 3.0, 2.8],
    [10.0, 0.54, 1.52, 2.03, 2.52, 2.7, 2.6],
    [11.0, 0.38, 1.82, 2.13, 2.45, 2.5, 2.5],
    [12.0, 0.23, 2.05, 2.22, 2.39, 2.4, 2.4],
    [12.62, 0.12, 2.18, 2.27, 2.35, 2.3, 2.3],
    [12.74, 0.06, 2.24, 2.29, 2.33, 2.2, 2.2],
])
FUSE_X0, FUSE_X1 = float(SECTIONS[0, 0]), float(SECTIONS[-1, 0])

# Wing: root chord constant out to the taper break, LE straight, TE moving forward outboard; 3 deg dihedral.
WING_LE_X = 4.51              # POH MAC leading edge FS 177.6 in
WING_ROOT_C = 1.90
WING_TIP_C = 1.15
WING_BREAK_Y = 3.20
WING_TIP_Y = 7.70             # tip cap out to 7.94 (span 15.88)
WING_SPAN_HALF = 7.94
WING_ROOT_Z = 2.62            # chord line at the centreline (lower skin sits on the cabin roof)
DIHEDRAL = math.radians(3.0)
INCIDENCE_ROOT, INCIDENCE_TIP = math.radians(2.6), math.radians(-0.6)
FLAP_Y = (0.92, 5.55)         # Fowler flap span
AIL_Y = (5.62, 7.62)          # aileron span
FLAP_CF, AIL_CF = 0.30, 0.26  # control chord fractions
STRUT_WING_Y = 4.30           # strut on the wing (and the fuselage end below)
STRUT_FUSE = (5.05, 0.80, 1.08)

# Tail.
STAB_Z = 2.42
STAB_HALF = 3.12
STAB_ROOT = (11.12, 1.42)     # LE x, chord at the centreline
STAB_TIP = (11.52, 0.92)
ELEV_CF = 0.40
FIN = {"root": (10.85, 2.36, 1.80), "tip": (12.05, 4.66, 0.92)}  # (LE x, z, chord)
RUDDER_CF = 0.38
RUDDER_Z0 = 2.08              # rudder bottom (below the tail cone top)
FIN_TOP_Z = 4.71

# Gear (static: tyres on the ground).
NOSE_WHEEL = (1.93, 0.0, 0.26)   # axle; tyre radius 0.26, width 0.18
# config.json (flight model) uses x 0.58 m further forward: its main contacts are at x 5.0, ours at 5.58
ORIGIN_M = (-0.58, 0.0, 0.0)     # aircraft.json model.origin_m: structural position of this frame's origin
EYE = (4.30, -0.42, 2.28)        # pilot eye (cockpit.eye)
MAIN_WHEEL_X, MAIN_TRACK_Y = 5.58, 1.78
MAIN_R, MAIN_W, NOSE_R, NOSE_W = 0.33, 0.23, 0.26, 0.17

# Cargo pod (belly): x range, bottom z, half width.
POD = {"x0": 2.80, "x1": 8.70, "z_bot": 0.50, "z_top": 0.97, "w": 0.62}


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


def airfoil(n, t_c, camber=0.02):
    """Closed airfoil (upper TE -> LE -> lower TE): arrays (x/c, z/c), cosine spaced, n points per side."""
    b = 0.5 * (1 - np.cos(np.linspace(0, math.pi, n)))
    yt = 5 * t_c * (0.2969 * np.sqrt(b) - 0.126 * b - 0.3516 * b ** 2 + 0.2843 * b ** 3 - 0.1036 * b ** 4)
    p = 0.3
    yc = np.where(b < p, camber / p ** 2 * (2 * p * b - b ** 2), camber / (1 - p) ** 2 * (1 - 2 * p + 2 * p * b - b ** 2))
    up = np.stack([b, yc + yt], 1)[::-1]
    lo = np.stack([b, yc - yt], 1)[1:]
    return np.vstack([up, lo])


def wing_le(y):
    """Leading-edge x, chord and chord-line z at half span |y| (wing reference)."""
    a = abs(y)
    if a <= WING_BREAK_Y:
        c, le = WING_ROOT_C, WING_LE_X
    else:
        f = (a - WING_BREAK_Y) / (WING_TIP_Y - WING_BREAK_Y)
        c = WING_ROOT_C + f * (WING_TIP_C - WING_ROOT_C)
        le = WING_LE_X + f * 0.40
    return le, c, WING_ROOT_Z + a * math.tan(DIHEDRAL)


def wing_twist(y):
    f = min(abs(y) / WING_TIP_Y, 1.0)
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
    return 0.170 + (0.120 - 0.170) * min(abs(y) / WING_TIP_Y, 1.0)
