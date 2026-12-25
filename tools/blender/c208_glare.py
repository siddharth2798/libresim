"""c208 cockpit: the padded glareshield, the windshield centre post and the wet compass (object "glareshield").

The rim is a low padded lip (RIM_R) over the panel's top edge, about 5 cm above the display bezels (P.GLARE_Z): level
across the displays, then a quarter ellipse at each end down to RIM_ZEND close to the panel's ends (the panel's top
edge, c208_panel.top_z, follows it). The glareshield top runs nearly flat from the lip forward to the windshield's lower
edge (2.19 m on the centreline, about 6 cm above the lip), so no gap opens under the glass and the pilot sees it almost
edge-on, as in the real cockpit; before, the lip stood 11 cm lower and the top rose to the glass as a tall black arch.
The centre post is a thin black strip up the windshield's centreline from the glareshield to the overhead console; the
compass stands on the glareshield at its foot.
"""
import math

import numpy as np

import c208_panel as P
import c208_shape as S
import c208_text as T
from c208_fuselage import tube
from c208_lib import lathe

RIM_R = 0.025
RIM_Y0 = 0.50          # the lip is level for |y| < RIM_Y0
RIM_ZEND = 1.84        # and curves down to this height at the panel's ends
WS_BASE_X = 3.04       # glareshield's front edge, at the windshield's lower edge
POST_INSET = 0.052     # centre post: in from the outer skin (inner skin 0.035 + the post)
POST_TOP_X = 3.72      # where the post meets the overhead console's front strip
ANGS = np.linspace(-0.45, 1.5 * math.pi, 15)


def _skin(x, y, inset):
    """Inner-skin point above (x, y): the windshield's lower edge at the glareshield's front."""
    t = S.theta_for_y(np.array(x), np.array(min(abs(y), 0.70)))
    p = S.fuse_point(np.array(x), t, 1.0, inset)
    return np.array((x, math.copysign(min(abs(y), float(p[1])), y), float(p[2])))


def rim_yz():
    """Rim centreline (y, z) samples, left wall to right wall, with the outward normal in the y-z plane."""
    zc, hw = P.GLARE_Z, P.HALF_W
    pts = [(-(RIM_Y0 + (hw - RIM_Y0) * math.sin(f)), RIM_ZEND + (zc - RIM_ZEND) * math.cos(f))
           for f in np.linspace(math.pi / 2, 0.0, 11)[:-1]]
    pts += [(y, zc) for y in np.linspace(-RIM_Y0, RIM_Y0, 21)]
    pts += [(-y, z) for y, z in reversed(pts[:10])]
    out = []
    for i, (y, z) in enumerate(pts):
        a, b = pts[max(i - 1, 0)], pts[min(i + 1, len(pts) - 1)]
        ty, tz = b[0] - a[0], b[1] - a[1]
        n = math.hypot(ty, tz)
        out.append((y, z, np.array((0.0, -tz / n, ty / n))))
    return out


def rim_z(y):
    """Height of the rim's centreline over the panel column y (the panel's top edge sits there)."""
    a, zc, hw = abs(y), P.GLARE_Z, P.HALF_W
    if a <= RIM_Y0:
        return zc
    k = min((a - RIM_Y0) / (hw - RIM_Y0), 1.0)
    return RIM_ZEND + (zc - RIM_ZEND) * math.sqrt(max(1.0 - k * k, 0.0))


def _column(y, z, nout):
    """One rim sample: the roll's cross-section and the top surface from the windshield's edge back to the roll."""
    e1 = np.array((1.0, 0.0, 0.0))
    c = np.array((P.face(y, z)[0] + RIM_R + 0.01, y, z))
    roll = [c + RIM_R * (math.cos(a) * nout + math.sin(a) * e1) for a in ANGS]
    f0 = _skin(WS_BASE_X, y, 0.039)
    f0[2] = min(f0[2], roll[0][2] + 0.07)          # low: just under the skin's seal
    top = [f0 + (roll[0] - f0) * f + np.array((0, 0, -0.012 * math.sin(math.pi * f))) for f in np.linspace(0, 1, 7)]
    return roll, top


def glareshield(md, mat):
    cols = [_column(y, z, n) for y, z, n in rim_yz()]
    md.grid([c[0] for c in cols], None, mat, flip=True)                       # the roll, outward
    md.grid([[c[1][i] for c in cols] for i in range(len(cols[0][1]))], None, mat)   # the top, upward


def post(md, mat):
    """The windshield centre post, up the glass from the glareshield to the overhead console."""
    pts = [np.asarray(S.fuse_point(np.array(x), np.array(0.0), 1.0, POST_INSET), float)
           for x in np.linspace(WS_BASE_X + 0.01, POST_TOP_X, 9)]
    tube(md, pts, 0.011, mat, n=8)


def compass(md, mat_case, mat_face, mat_lbl):
    """Wet compass standing on the glareshield at the centre post's foot, its card facing the pilots."""
    top = _column(0.0, P.GLARE_Z, np.array((0.0, 0.0, 1.0)))[1]
    x = 3.17
    k = next(i for i in range(len(top) - 1) if top[i + 1][0] >= x)
    f = (x - top[k][0]) / (top[k + 1][0] - top[k][0])
    c = np.array((x, 0.0, top[k][2] + (top[k + 1][2] - top[k][2]) * f))      # on the top surface
    P.box(md, c + (0.0, 0, 0.012), (0.03, 0.02, 0.03), mat_case)
    T.roundbox(md, c + (0.0, 0, 0.055), (0.065, 0.075, 0.06), 0.014, mat_case)
    lathe(md, c + (0.033, 0, 0.055), (1, 0, 0), [(0.024, 0.0), (0.024, 0.002), (0.001, 0.002)], 16, mat_face)
    md.merge(T.labels([("N  3  6  E", c + (0.036, 0, 0.056), 0.0065)], mat_lbl, (0, 1.0, 0), (0, 0, 1.0), (1.0, 0, 0)))


def build(md, GL, BZ, LB, BL):
    glareshield(md, GL)
    post(md, BL)
    compass(md, BZ, LB, BZ)
