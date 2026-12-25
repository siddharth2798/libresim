"""c208 exterior atlases: island rectangles (pixels, rows down) and the model-to-island mappings.

Geometry (c208_fuselage.py, c208_wing.py, c208_tail.py) and painting (c208_paint.py) use the same functions, so the
paint is placed by model position. Islands read like the aircraft seen from that side (registration text upright):
left side x grows to the right, right side x grows to the left; wing undersides root -> tip, leading edge on top.
"""
import math

import c208_shape as S

FUSE = (2048, 2048)
WING = (2048, 1024)
TAIL = (1024, 1024)

FUSE_RECT = {-1: [0, 0, 2048, 640], 1: [0, 640, 2048, 640]}         # skin and cowl (x, angle)
POD_RECT = {-1: [0, 1290, 1024, 290], 1: [1024, 1290, 1024, 290]}    # cargo pod (x, angle)
STRUT_RECT = {-1: [0, 1600, 1024, 200], 1: [1024, 1600, 1024, 200]}  # wing struts (along, around)
LEG_RECT = {-1: [0, 1820, 1024, 200], 1: [1024, 1820, 1024, 200]}    # main gear legs (along, around)
WING_RECT = {(-1, 1): [0, 0, 2048, 256], (-1, -1): [0, 256, 2048, 256],   # (side, top +1 / bottom -1)
             (1, 1): [0, 512, 2048, 256], (1, -1): [0, 768, 2048, 256]}
WING_X0, WING_X1 = 4.05, 6.55
SPARE = (0.80, 0.93, 6.24, 6.46)   # a corner of the lower islands behind the outer wing: y / half span, x: hidden faces
STAB_RECT = {(-1, 1): [0, 0, 512, 200], (1, 1): [512, 0, 512, 200], (-1, -1): [0, 200, 512, 200], (1, -1): [512, 200, 512, 200]}
STAB_X0, STAB_X1, STAB_Y1 = 11.33, 12.78, 3.25
FIN_RECT = {-1: [0, 420, 512, 400], 1: [512, 420, 512, 400]}
FIN_X0, FIN_X1, FIN_Z0, FIN_Z1 = 9.30, 12.98, 2.00, 4.76


def uv(rect, size, s, t):
    x, y, w, h = rect
    return ((x + s * w) / size[0], 1.0 - (y + t * h) / size[1])


def fuse_st(x, theta, side):
    """Fuselage skin (x, angle on this side; may run a little past 0 or pi) -> island (s, t) in 0..1. t follows the
    distance along the skin, so paint keeps its shape and sharpness on the flat sides and the roof alike."""
    f = (x - S.FUSE_X0) / (S.FUSE_X1 - S.FUSE_X0)
    return (f if side < 0 else 1.0 - f), 0.5 + float(S.arc(x, theta)) / (2 * S.ARC_HALF)


def fuse_param_uv(params):
    """UVs of face corners given as (x, signed angle): all on the island of the side of the face's centre."""
    side = -1 if params[:, 1].mean() < 0 else 1
    return [fuse_uv(p[0], p[1] * side, side) for p in params]


def fuse_uv(x, theta, side):
    s, t = fuse_st(x, theta, side)
    return uv(FUSE_RECT[side], FUSE, s, t)


def pod_st(x, theta, side):
    f = (x - S.POD["x0"]) / (S.POD["x1"] - S.POD["x0"])
    return (f if side < 0 else 1.0 - f), theta / math.pi


def wing_st(x, y):
    return min(abs(y) / S.WING_SPAN_HALF, 1.0), (x - WING_X0) / (WING_X1 - WING_X0)


def wing_uv(x, y, top):
    s, t = wing_st(x, y)
    return uv(WING_RECT[(-1 if y < 0 else 1, 1 if top else -1)], WING, s, t)


def stab_uv(x, y, top, side):
    s, t = min(abs(y) / STAB_Y1, 1.0), (x - STAB_X0) / (STAB_X1 - STAB_X0)
    return uv(STAB_RECT[(side, 1 if top else -1)], TAIL, s, t)


def fin_st(x, z, side):
    f = (x - FIN_X0) / (FIN_X1 - FIN_X0)
    return (f if side < 0 else 1.0 - f), (FIN_Z1 - z) / (FIN_Z1 - FIN_Z0)


def fin_uv(x, z, side):
    s, t = fin_st(x, z, side)
    return uv(FIN_RECT[side], TAIL, s, t)



def spare_uv(x, y):
    """Wing faces nobody sees with the flaps up (flap nose, cove): one small patch of body paint."""
    s0, s1, x0, x1 = SPARE
    a, b = (abs(y) * 0.37) % 1.0, (x * 1.9) % 1.0
    return uv(WING_RECT[(-1 if y < 0 else 1, -1)], WING, s0 + a * (s1 - s0), (x0 + b * (x1 - x0) - WING_X0) / (WING_X1 - WING_X0))
