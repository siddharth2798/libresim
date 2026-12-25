"""c208 exterior paint: the fuselage, wing and tail atlases (white with a blue accent band and a red pin stripe, panel
lines, door outlines, exhaust soot) and the livery masks livery/<atlas>_<region>.png (8-bit grey, soft edges).

Painted by model position through c208_atlas, so the masks line up with the geometry. paint() returns
{atlas: (rgba float array, {region: mask array})}; registration boxes (pixels) are in REG_BOXES.
"""
import math

import numpy as np

import c208_atlas as A
import c208_shape as S
from c208_fuselage import POD_DOORS, pod_point

WHITE = np.array([0.93, 0.93, 0.925])
ACCENT = np.array([0.05, 0.16, 0.38])
STRIPE = np.array([0.70, 0.12, 0.10])
RIBS = (0.9, 1.5, 2.1, 2.7, 3.15, 3.8, 4.4, 5.0, 5.78, 6.4, 7.0)
REG_X, REG_Z = (9.35, 10.95), (2.02, 2.28)       # behind the last cabin window


def accent_z(x):
    """Top of the accent band along the fuselage side (it rises along the tail cone)."""
    return np.where(x < 8.2, 1.62, 1.62 + (np.minimum(x, 12.4) - 8.2) / 4.2 * 0.42)


def _band(z, z0, z1, dz):
    """Soft 0..1 membership of z in [z0, z1]; dz = metres per pixel (edge width)."""
    dz = np.maximum(dz, 1e-4)
    return np.clip((z - z0) / dz + 0.5, 0, 1) * np.clip((z1 - z) / dz + 0.5, 0, 1)


def _line(v, at, half, dv):
    return np.clip(1.0 - (np.abs(v - at) - half) / np.maximum(dv, 1e-4), 0, 1)


def _dots(x, z, pitch, rad, dx, dz, column=False):
    """A row of rivets along x at z = 0, or a column along z at x = 0 (soft dots)."""
    a, b = ((x + 0.5 * pitch) % pitch - 0.5 * pitch, z) if not column else (x, (z + 0.5 * pitch) % pitch - 0.5 * pitch)
    return np.clip(1.0 - (np.hypot(a, b) - rad) / np.maximum(np.maximum(dx, dz), 1e-4), 0, 1)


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
    v = (t - 0.5) * 2 * S.ARC_HALF
    X = np.repeat(x[None, :], h, 0)
    TH = np.empty((h, w))
    for i, xx in enumerate(x):
        top, bot = float(S.arc(xx, 0.0)), float(S.arc(xx, math.pi))
        m = np.where(v < top, 2 * top - v, np.where(v > bot, 2 * bot - v, v))      # past a centre line: mirrored
        TH[:, i] = S.angle_at(xx, m)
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
        acc = _band(Z, za - 0.22, za, dz) * (X > 0.99)
        pin = _band(Z, za + 0.03, za + 0.065, dz) * (X > 1.10)
        col = WHITE * (1 - acc - pin)[..., None] + ACCENT * acc[..., None] + STRIPE * pin[..., None]
        shade = np.ones_like(Z)
        lines = np.zeros_like(Z)
        jz = 1.74 - 0.10 * (X - S.FUSE_X0)                                                    # as c208_cowl.joint_z
        cowl = _band(X, 0, S.FIREWALL_X, dx)
        def box(x0, x1, z0, z1, w=0.005):
            return _rect_lines(X, Z, dx, dz, x0, x1, z0, z1, w)
        for l in (_line(X, S.FIREWALL_X, 0.006, dx), _line(X, 1.09, 0.005, dx), _line(Z, jz, 0.005, dz) * cowl,
                  _line(X, 1.62, 0.004, dx) * (Z < jz) * 0.7, box(1.95, 2.18, 1.90, 2.06, 0.004), box(2.02, 2.42, 1.16, 1.36, 0.004)):
            lines = np.maximum(lines, l)
        shade *= 1.0 - 0.30 * _dots(X, Z - jz, 0.055, 0.0045, dx, dz) * cowl                    # fasteners by the joint
        f0 = S.fs(126) + np.clip((Z - 1.60) / 0.85, 0, 1) * 0.30                               # crew door: raked front edge
        zr = np.where(X > S.fs(154), 1.18 + (X - S.fs(154)) * 0.9, 1.18)                       # and a cut lower rear corner
        zb, zt, x1 = zr, 2.46, S.fs(163)
        inx, inz = (X > f0) * (X < x1), (Z > zb) * (Z < zt)
        for l in (_line(X, f0, 0.007, dx) * inz, _line(X, x1, 0.007, dx) * inz, _line(Z, zb, 0.007, dz) * inx, _line(Z, zt, 0.007, dz) * inx):
            lines = np.maximum(lines, l)
        if side < 0:                                                                            # cargo door, two leaves
            lines = np.maximum(lines, box(S.fs(282), S.fs(332), 1.18, 2.45, 0.007))
            lines = np.maximum(lines, _line(Z, 1.79, 0.007, dz) * _band(X, S.fs(282), S.fs(332), dx))
        else:                                                                                   # passenger door, airstair below
            lines = np.maximum(lines, box(S.fs(306), S.fs(331.5), 1.18, 2.45, 0.007))
            lines = np.maximum(lines, _line(Z, 1.76, 0.007, dz) * _band(X, S.fs(306), S.fs(331.5), dx))
        for st in (143, 163, 187, 217, 233, 251, 268, 294, 319, 332, 356, 376, 396, 416, 436, 456, 476, 494):   # frames
            shade *= 1.0 - 0.10 * _dots(X - S.fs(st), Z, 0.045, 0.004, dx, dz, column=True)
        for zz in (1.55, 2.38):                                                                 # skin laps
            shade *= 1.0 - 0.08 * _dots(X, Z - zz, 0.045, 0.004, dx, dz) * (X > S.FIREWALL_X) * (X < 9.2)
        if side > 0:                                                                            # soot behind the exhaust duct
            soot = np.clip(1 - np.abs(Z - 1.12) / 0.16, 0, 1) * np.clip(1 - (X - 1.75) / 1.6, 0, 1) * (X > 1.6)
            shade *= 1.0 - 0.30 * soot ** 1.5
        shade *= 1.0 - 0.45 * lines
        rgb[y0:y0 + h, x0:x0 + w] = col * shade[..., None]
        masks["accent"][y0:y0 + h, x0:x0 + w] = acc
        masks["stripe"][y0:y0 + h, x0:x0 + w] = pin
        masks["body"][y0:y0 + h, x0:x0 + w] = np.clip(1 - acc - pin, 0, 1)
    for side in (-1, 1):  # cargo pod: white, panel lines of its four doors
        x0, y0, w, h = A.POD_RECT[side]
        s = (np.arange(w) + 0.5) / w
        xs = S.POD["x0"] + (s if side < 0 else 1 - s) * (S.POD["x1"] - S.POD["x0"])
        t = (np.arange(h) + 0.5) / h
        X, T = np.meshgrid(xs, t)
        dx = (S.POD["x1"] - S.POD["x0"]) / w
        lines = np.zeros_like(X)
        if side < 0:                                                                            # four doors, left side only
            Z = np.stack([pod_point(np.array(xx), t * math.pi, -1)[..., 2] for xx in xs], 1)
            dz = np.abs(np.gradient(Z, axis=0)) + 1e-4
            for a, b, h0, h1 in POD_DOORS:
                f = np.clip((X - a) / (b - a), 0, 1)
                z0 = 0.765 + 0.09 * np.clip(f, 0, 1) * (h1 < h0)
                z1 = z0 + (h0 + (h1 - h0) * f) * 0.70                                            # the opening on a round side
                inx, inz = (X > a) * (X < b), (Z > z0) * (Z < z1)
                for l in (_line(X, a, 0.005, dx) * inz, _line(X, b, 0.005, dx) * inz, _line(Z, z0, 0.005, dz) * inx, _line(Z, z1, 0.005, dz) * inx):
                    lines = np.maximum(lines, l)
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
        tip = _band(Y, S.WING_TIP_Y + 0.004, 9.0, dy)
        le = np.vectorize(lambda yy: S.wing_le(yy)[0])(Y[0])[None, :]
        c = np.vectorize(lambda yy: S.wing_le(yy)[1])(Y[0])[None, :]
        q = (X - le) / c
        rows = [_dots(Y, (q - f) * c, 0.05, 0.004, dy, dx) for f in (0.10, 0.25, 0.45, 0.62)]
        rows += [_dots(Y - ry, X, 0.05, 0.004, dy, dx, column=True) for ry in RIBS]
        lines = 0.45 * np.max(rows, axis=0)
        lines = np.maximum(lines, _line(Y, S.WING_TIP_Y, 0.004, dy))
        if top > 0:                                                                            # spoiler ahead of the flap
            sp = 1 - S.FLAP_SHROUD - 0.012
            inx, iny = _band((q - sp) * c, -0.20, 0.0, dx), _band(Y, 4.318, 5.76, dy)
            for l in (_line(Y, 4.318, 0.005, dy) * inx, _line(Y, 5.76, 0.005, dy) * inx, _line((q - sp) * c, -0.20, 0.005, dx) * iny):
                lines = np.maximum(lines, l)
        tab = _band(Y, 6.70, 7.48, dy)                                                         # aileron tab
        lines = np.maximum(lines, np.maximum(_line((q - 1) * c, -0.14, 0.004, dx) * tab, _line(Y, 6.70, 0.004, dy) * (q > 1 - 0.14 / c)))
        if top < 0:                                                                            # inspection plates
            for ry in RIBS:
                lines = np.maximum(lines, 0.8 * np.clip(1 - np.abs(np.hypot(Y - ry - 0.25, (q - 0.45) * c) - 0.055) / dx, 0, 1))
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
        tip = _band(Y, S.STAB_HORN_Y, 9.0, A.STAB_Y1 / w)
        X = np.repeat((A.STAB_X0 + (np.arange(h) + 0.5) / h * (A.STAB_X1 - A.STAB_X0))[:, None], w, 1)
        d = A.STAB_Y1 / w, (A.STAB_X1 - A.STAB_X0) / h
        riv = np.max([_dots(Y - v, X, 0.05, 0.004, *d, column=True) for v in (0.45, 0.95, 1.45, 1.95, 2.45)], axis=0)
        rgb[y0:y0 + h, x0:x0 + w] = (WHITE * (1 - tip)[..., None] + ACCENT * tip[..., None]) * (1 - 0.14 * riv)[..., None]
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
    t0, t1 = ((4.78 - A.WING_X0) / (A.WING_X1 - A.WING_X0) * r[3] + r[1], (5.66 - A.WING_X0) / (A.WING_X1 - A.WING_X0) * r[3] + r[1])
    out.append({"text": [int(c0), int(t0), int(c1 - c0), int(t1 - t0)], "texture": "models/exterior_wing.png"})
    return out


def paint():
    return {"fuselage": fuselage(), "wing": wing(), "tail": tail()}
