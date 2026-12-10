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
WING_X0, WING_X1 = 4.38, 6.78
STAB_RECT = {(-1, 1): [0, 0, 512, 200], (1, 1): [512, 0, 512, 200], (-1, -1): [0, 200, 512, 200], (1, -1): [512, 200, 512, 200]}
STAB_X0, STAB_X1, STAB_Y1 = 11.02, 12.55, 3.25
FIN_RECT = {-1: [0, 420, 512, 400], 1: [512, 420, 512, 400]}
FIN_X0, FIN_X1, FIN_Z0, FIN_Z1 = 9.30, 12.98, 2.00, 4.76
VENT_RECT = {-1: [0, 840, 512, 170], 1: [512, 840, 512, 170]}
VENT_X0, VENT_X1, VENT_Z0, VENT_Z1 = 10.9, 12.7, 1.55, 2.35


def uv(rect, size, s, t):
    x, y, w, h = rect
    return ((x + s * w) / size[0], 1.0 - (y + t * h) / size[1])


T_PAD = 0.15  # the islands cover angles -0.15 .. pi + 0.15: a face across the top or bottom centre line stays on one


def fuse_st(x, theta, side):
    """Fuselage skin (x, angle on this side; may run T_PAD past 0 or pi) -> island (s, t) in 0..1."""
    f = (x - S.FUSE_X0) / (S.FUSE_X1 - S.FUSE_X0)
    return (f if side < 0 else 1.0 - f), (theta + T_PAD) / (math.pi + 2 * T_PAD)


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


def stab_uv(x, y, top):
    s, t = min(abs(y) / STAB_Y1, 1.0), (x - STAB_X0) / (STAB_X1 - STAB_X0)
    return uv(STAB_RECT[(-1 if y < 0 else 1, 1 if top else -1)], TAIL, s, t)


def fin_st(x, z, side):
    f = (x - FIN_X0) / (FIN_X1 - FIN_X0)
    return (f if side < 0 else 1.0 - f), (FIN_Z1 - z) / (FIN_Z1 - FIN_Z0)


def fin_uv(x, z, side):
    s, t = fin_st(x, z, side)
    return uv(FIN_RECT[side], TAIL, s, t)


def vent_uv(x, z, side):
    f = (x - VENT_X0) / (VENT_X1 - VENT_X0)
    return uv(VENT_RECT[side], TAIL, f if side < 0 else 1.0 - f, (VENT_Z1 - z) / (VENT_Z1 - VENT_Z0))
