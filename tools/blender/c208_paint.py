"""c208 exterior paint: the fuselage, wing and tail atlases (white with a blue accent band and a red pin stripe, panel
lines, door outlines, exhaust soot) and the livery masks livery/<atlas>_<region>.png (8-bit grey, soft edges).

Painted by model position through c208_atlas, so the masks line up with the geometry. paint() returns
{atlas: (rgba float array, {region: mask array})}; registration boxes (pixels) are in REG_BOXES.
"""
import math

import numpy as np

import c208_atlas as A
import c208_shape as S

WHITE = np.array([0.93, 0.93, 0.925])
ACCENT = np.array([0.05, 0.16, 0.38])
STRIPE = np.array([0.70, 0.12, 0.10])
REG_X, REG_Z = (8.30, 10.20), (1.95, 2.27)


def accent_z(x):
    """Top of the accent band along the fuselage side (it rises along the tail cone)."""
    return np.where(x < 8.2, 1.62, 1.62 + (np.minimum(x, 11.8) - 8.2) / 3.6 * 0.43)


def _band(z, z0, z1, dz):
    """Soft 0..1 membership of z in [z0, z1]; dz = metres per pixel (edge width)."""
    dz = np.maximum(dz, 1e-4)
    return np.clip((z - z0) / dz + 0.5, 0, 1) * np.clip((z1 - z) / dz + 0.5, 0, 1)


def _line(v, at, half, dv):
    return np.clip(1.0 - (np.abs(v - at) - half) / np.maximum(dv, 1e-4), 0, 1)


def _rect_lines(x, z, dx, dz, x0, x1, z0, z1, w=0.008):
    """Outline of a rectangle in (x, z), soft lines of half width w."""
    inx = _band(x, x0 - w, x1 + w, dx)
    inz = _band(z, z0 - w, z1 + w, dz)
    l = np.maximum(_line(x, x0, w, dx), _line(x, x1, w, dx)) * inz
    return np.maximum(l, np.maximum(_line(z, z0, w, dz), _line(z, z1, w, dz)) * inx)


def _fuse_grid(side):
    _, _, w, h = A.FUSE_RECT[side]
    s = (np.arange(w) + 0.5) / w
    t = (np.arange(h) + 0.5) / h
    f = s if side < 0 else 1.0 - s
    x = S.FUSE_X0 + f * (S.FUSE_X1 - S.FUSE_X0)
    th = t * (math.pi + 2 * A.T_PAD) - A.T_PAD
    th = np.abs(th)
    th = np.where(th > math.pi, 2 * math.pi - th, th)
    X, TH = np.meshgrid(x, th)
    P = S.fuse_point(X, TH)
    return X, P[..., 1], P[..., 2]


def fuselage():
    W, H = A.FUSE
    rgb = np.ones((H, W, 3)) * WHITE
    masks = {k: np.zeros((H, W)) for k in ("body", "accent", "stripe", "struts")}
    for side in (-1, 1):
        x0, y0, w, h = A.FUSE_RECT[side]
        X, Y, Z = _fuse_grid(side)
        dx = (S.FUSE_X1 - S.FUSE_X0) / w
        dz = np.abs(np.gradient(Z, axis=0)) + 1e-4
        za = accent_z(X)
        acc = _band(Z, za - 0.22, za, dz) * (X > 0.95)
        pin = _band(Z, za + 0.03, za + 0.065, dz) * (X > 1.10)
        col = WHITE * (1 - acc - pin)[..., None] + ACCENT * acc[..., None] + STRIPE * pin[..., None]
        shade = np.ones_like(Z)
        lines = np.zeros_like(Z)
        upper = Z > 1.3
        lines = np.maximum(lines, _line(X, S.FIREWALL_X, 0.006, dx))                       # cowl to firewall
        lines = np.maximum(lines, _line(X, 1.58, 0.006, dx) * (Z > 1.2))                    # cowl panels
        lines = np.maximum(lines, _line(Z, 1.72, 0.005, dz) * (X < S.FIREWALL_X) * (X > 0.9))
        lines = np.maximum(lines, _rect_lines(X, Z, dx, dz, 1.75, 2.30, 2.02, 2.20) * upper)  # oil access door
        lines = np.maximum(lines, _rect_lines(X, Z, dx, dz, 3.74, 4.86, 1.12, 2.52))         # crew door
        if side < 0:
            lines = np.maximum(lines, _rect_lines(X, Z, dx, dz, 6.95, 8.32, 1.04, 2.48))     # cargo door (two leaves)
            lines = np.maximum(lines, _line(X, 7.62, 0.006, dx) * _band(Z, 1.04, 2.48, dz))
        else:
            lines = np.maximum(lines, _rect_lines(X, Z, dx, dz, 7.05, 7.86, 1.04, 2.48))     # airstair door
            lines = np.maximum(lines, _line(Z, 1.84, 0.006, dz) * _band(X, 7.05, 7.86, dx))
        for fx in np.arange(3.0, 12.5, 0.55):                                               # frame rivet lines
            shade *= 1.0 - 0.05 * _line(X, fx, 0.003, dx)
        soot = np.clip(1 - np.abs(Z - 1.92) / 0.16, 0, 1) * np.clip(1 - (X - 1.55) / 1.3, 0, 1) * (X > 1.5)
        shade *= 1.0 - 0.28 * soot ** 1.5
        shade *= 1.0 - 0.45 * lines
        reg = _band(X, *REG_X, dx) * _band(Z, *REG_Z, dz)
        rgb[y0:y0 + h, x0:x0 + w] = col * shade[..., None]
        masks["accent"][y0:y0 + h, x0:x0 + w] = acc
        masks["stripe"][y0:y0 + h, x0:x0 + w] = pin
        masks["body"][y0:y0 + h, x0:x0 + w] = np.clip(1 - acc - pin, 0, 1)
        del reg
    for side in (-1, 1):  # cargo pod: white, panel lines of its four doors
        x0, y0, w, h = A.POD_RECT[side]
        s = (np.arange(w) + 0.5) / w
        xs = S.POD["x0"] + (s if side < 0 else 1 - s) * (S.POD["x1"] - S.POD["x0"])
        t = (np.arange(h) + 0.5) / h
        X, T = np.meshgrid(xs, t)
        dx = (S.POD["x1"] - S.POD["x0"]) / w
        lines = np.zeros_like(X)
        for a, b in ((3.35, 4.45), (4.65, 5.75), (6.05, 7.05), (7.25, 8.05)):
            lines = np.maximum(lines, (_line(X, a, 0.006, dx) + _line(X, b, 0.006, dx)) * (T > 0.25) * (T < 0.62))
            lines = np.maximum(lines, (_line(T, 0.25, 0.004, 1 / h) + _line(T, 0.62, 0.004, 1 / h)) * (X > a) * (X < b))
        rgb[y0:y0 + h, x0:x0 + w] = WHITE * (1 - 0.45 * np.clip(lines, 0, 1))[..., None]
        masks["body"][y0:y0 + h, x0:x0 + w] = 1.0
    for rects in (A.STRUT_RECT, A.LEG_RECT):
        for x0, y0, w, h in rects.values():
            rgb[y0:y0 + h, x0:x0 + w] = WHITE * 0.97
            masks["struts"][y0:y0 + h, x0:x0 + w] = 1.0
    return rgb, masks


def wing():
    W, H = A.WING
    rgb = np.ones((H, W, 3)) * WHITE
    masks = {k: np.zeros((H, W)) for k in ("body", "accent")}
    for (side, top), (x0, y0, w, h) in A.WING_RECT.items():
        s = (np.arange(w) + 0.5) / w
        t = (np.arange(h) + 0.5) / h
        Y, X = np.meshgrid(s * S.WING_SPAN_HALF, A.WING_X0 + t * (A.WING_X1 - A.WING_X0))
        dy, dx = S.WING_SPAN_HALF / w, (A.WING_X1 - A.WING_X0) / h
        tip = _band(Y, 7.64, 9.0, dy)
        le = np.vectorize(lambda yy: S.wing_le(yy)[0])(Y[0])[None, :]
        c = np.vectorize(lambda yy: S.wing_le(yy)[1])(Y[0])[None, :]
        lines = np.maximum(_line(X, le + 0.25 * c, 0.004, dx), _line(X, le + 0.62 * c, 0.004, dx)) * 0.4
        for ry in (0.9, 2.2, 3.2, 4.3, 5.55, 6.6):
            lines = np.maximum(lines, _line(Y, ry, 0.004, dy) * 0.5)
        col = WHITE * (1 - tip)[..., None] + ACCENT * tip[..., None]
        rgb[y0:y0 + h, x0:x0 + w] = col * (1 - 0.35 * lines)[..., None]
        masks["accent"][y0:y0 + h, x0:x0 + w] = tip
        masks["body"][y0:y0 + h, x0:x0 + w] = 1 - tip
    return rgb, masks


def tail():
    W, H = A.TAIL
    rgb = np.ones((H, W, 3)) * WHITE
    masks = {k: np.zeros((H, W)) for k in ("body", "accent", "stripe")}
    for (side, top), (x0, y0, w, h) in A.STAB_RECT.items():
        s = (np.arange(w) + 0.5) / w
        Y = np.tile(s * A.STAB_Y1, (h, 1))
        tip = _band(Y, S.STAB_HALF - 0.25, 9.0, A.STAB_Y1 / w)
        rgb[y0:y0 + h, x0:x0 + w] = WHITE * (1 - tip)[..., None] + ACCENT * tip[..., None]
        masks["accent"][y0:y0 + h, x0:x0 + w] = tip
        masks["body"][y0:y0 + h, x0:x0 + w] = 1 - tip
    for side, (x0, y0, w, h) in A.FIN_RECT.items():
        s = (np.arange(w) + 0.5) / w
        t = (np.arange(h) + 0.5) / h
        xs = A.FIN_X0 + (s if side < 0 else 1 - s) * (A.FIN_X1 - A.FIN_X0)
        X, Z = np.meshgrid(xs, A.FIN_Z1 - t * (A.FIN_Z1 - A.FIN_Z0))
        dz = (A.FIN_Z1 - A.FIN_Z0) / h
        tilt = (X - 11.0) * 0.32  # the bands climb aft with the fin's sweep
        acc = _band(Z, 3.30 + tilt, 3.78 + tilt, dz)
        pin = _band(Z, 3.84 + tilt, 3.90 + tilt, dz)
        rgb[y0:y0 + h, x0:x0 + w] = WHITE * (1 - acc - pin)[..., None] + ACCENT * acc[..., None] + STRIPE * pin[..., None]
        masks["accent"][y0:y0 + h, x0:x0 + w] = acc
        masks["stripe"][y0:y0 + h, x0:x0 + w] = pin
        masks["body"][y0:y0 + h, x0:x0 + w] = np.clip(1 - acc - pin, 0, 1)
    for x0, y0, w, h in A.VENT_RECT.values():
        rgb[y0:y0 + h, x0:x0 + w] = WHITE
        masks["body"][y0:y0 + h, x0:x0 + w] = 1.0
    return rgb, masks


def luma(rgb, mask):
    m = mask >= 242 / 255
    if not m.any():
        return 0.0
    l = 0.2126 * rgb[..., 0] + 0.7152 * rgb[..., 1] + 0.0722 * rgb[..., 2]
    return round(float(l[m].mean()), 3)


def reg_boxes():
    """Registration text boxes in atlas pixels: both fuselage sides (x, z box) and under the left wing."""
    out = []
    xm = 0.5 * (REG_X[0] + REG_X[1])
    t0, t1 = (float(S.theta_for_z(np.array(xm), np.array(z))) for z in (REG_Z[1], REG_Z[0]))
    for side in (-1, 1):
        r = A.FUSE_RECT[side]
        cols = sorted(A.fuse_st(x, 0.0, side)[0] * r[2] + r[0] for x in REG_X)
        rows = [A.fuse_st(xm, t, side)[1] * r[3] + r[1] for t in (t0, t1)]
        out.append({"text": [int(cols[0]), int(rows[0]), int(cols[1] - cols[0]), int(rows[1] - rows[0])]})
    r = A.WING_RECT[(-1, -1)]
    c0, c1 = 1.5 / S.WING_SPAN_HALF * r[2], 5.3 / S.WING_SPAN_HALF * r[2]
    t0, t1 = ((4.80 - A.WING_X0) / (A.WING_X1 - A.WING_X0) * r[3] + r[1], (5.78 - A.WING_X0) / (A.WING_X1 - A.WING_X0) * r[3] + r[1])
    out.append({"text": [int(c0), int(t0), int(c1 - c0), int(t1 - t0)], "texture": "models/exterior_wing.png"})
    return out


def paint():
    return {"fuselage": fuselage(), "wing": wing(), "tail": tail()}
