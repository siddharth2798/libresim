"""c208 cockpit: the pilot's side-wall group at the left knee, forward of the door: a black plate on the cream wall with
three rows of circuit breakers and their labels (static; no system behind them). Part of the panel mesh (its materials).
"""
import numpy as np

import c208_shape as S
import c208_text as T
from c208_gear import lathe

X, Z = 3.71, 1.615            # plate centre (aft of the panel face, forward of the crew door)
W, H, D = 0.20, 0.13, 0.01    # along x, up, off the wall
ROWS = [["BUS 1", "BUS 2", "STBY", "AVN 1", "AVN 2", "PFD"], ["MFD", "AHRS", "ADC", "COM 1", "NAV 1", "XPDR"],
        ["AP", "TRIM", "FLAP", "START", "IGN", "PITOT"]]
INSET = 0.035


def _wall(x, z, off):
    """Left inner-skin point at (x, z), `off` metres in from it."""
    t = S.theta_for_z(np.array(x), np.array(z))
    p = S.fuse_point(np.array(x), t, 1.0, INSET + off)
    return np.array((x, -float(p[1]), z))


def build(md, BZ, KY, LB, CB, MT):
    nrm = np.array((0.0, 1.0, 0.0))                                           # into the cabin
    ex, ey = np.array((-1.0, 0, 0)), np.array((0, 0, 1.0))                   # read from the pilot's seat: forward is right
    c = _wall(X, Z, D / 2 + 0.002)
    T.roundbox(md, c, (W, D, H), 0.004, BZ)
    face_y = c[1] + D / 2
    lbl = [("CIRCUIT BREAKERS", (X, face_y + 0.0004, Z + 0.054), 0.0048)]
    for r, names in enumerate(ROWS):
        z = Z + 0.026 - r * 0.036
        for i, name in enumerate(names):
            x = X + 0.075 - i * 0.03
            b = np.array((x, face_y, z - 0.004))
            lathe(md, b, nrm, [(0.0058, 0.0), (0.0058, 0.002), (0.0042, 0.003), (0.0042, 0.009), (0.0036, 0.0105),
                               (0.001, 0.0105)], 8, CB)
            lathe(md, b + nrm * 0.0065, nrm, [(0.0044, 0.0), (0.0044, 0.0018), (0.001, 0.0018)], 8, MT)  # white collar
            lbl.append((name, (x, face_y + 0.0004, z + 0.0115), 0.0034))
    md.merge(T.labels(lbl, LB, ex, ey, nrm))
