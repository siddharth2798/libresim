"""The raised edge of the wing-body fairing: a low lip along the whole outline, left, right and across the belly."""
import numpy as np

import parts

AXIS_Z = -.2       # the outline is handled as (x, angle from straight down) round this axis
# Half outline from the belly's front centre round the side to its rear centre: the painted fairing line, read back to
# the skin through the UV map (x, y, z).
HALF = [(-6.867, 0, -2.281), (-6.895, .219, -2.256), (-7.109, .445, -2.231), (-7.341, .665, -2.150), (-7.667, .918, -2.055),
        (-7.863, 1.028, -1.982), (-8.038, 1.214, -1.850), (-8.118, 1.388, -1.700), (-8.237, 1.609, -1.420), (-8.233, 1.711, -1.234),
        (-8.131, 1.814, -.984), (-7.945, 1.871, -.817), (-7.713, 1.908, -.686), (-7.480, 1.919, -.640), (-7.109, 1.930, -.594),
        (-6.523, 1.945, -.538), (-5.455, 1.954, -.463), (-4.786, 1.952, -.457), (-4.043, 1.947, -.472), (-3.299, 1.928, -.561),
        (-2.371, 1.915, -.656), (-1.164, 1.907, -.730), (.045, 1.866, -.852), (.604, 1.845, -.900), (.974, 1.831, -.965),
        (1.394, 1.793, -1.062), (1.812, 1.757, -1.176), (2.462, 1.612, -1.420), (2.882, 1.419, -1.649), (3.020, 1.307, -1.791),
        (3.139, 1.170, -1.890), (3.151, 1.082, -1.934), (2.981, .860, -2.083), (2.740, .702, -2.139), (2.275, .460, -2.228),
        (1.950, .219, -2.261), (1.866, 0, -2.282)]
PROFILE = [(-.017, -.0012), (-.015, .0030), (-.009, .0042), (.006, .0036), (.018, -.0012)]   # (outward from the outline, height)


def angle(P):
    return np.arctan2(np.abs(P[..., 1]), -(P[..., 2] - AXIS_Z))


def loop(step=.07):
    """The right half as (x, angle, distance from the axis), smoothed and evenly spaced."""
    h = np.array(HALF)
    q = np.stack([h[:, 0], angle(h) * 2.0, np.hypot(h[:, 1], h[:, 2] - AXIS_Z)], 1)
    e = np.vstack([q[1] * (1, -1, 1), q, q[-2] * (1, -1, 1)])
    out = []
    for i in range(1, len(e) - 2):                         # centripetal enough: Catmull-Rom with chord-scaled tangents
        a, b, c, d = e[i - 1:i + 3]
        L = np.linalg.norm(c - b)
        t0 = (b - a) / max(np.linalg.norm(b - a), 1e-9) + (c - b) / L
        t1 = (c - b) / L + (d - c) / max(np.linalg.norm(d - c), 1e-9)
        t = np.linspace(0, 1, max(2, int(np.ceil(L / step)) + 1))[:-1, None]
        out.append((2 * t ** 3 - 3 * t ** 2 + 1) * b + (t ** 3 - 2 * t ** 2 + t) * t0 * L / 2 + (3 * t ** 2 - 2 * t ** 3) * c + (t ** 3 - t ** 2) * t1 * L / 2)
    q = np.vstack(out + [e[-2:-1]])
    return q / (1, 2.0, 1)


def inside(P, margin=0.0):
    """Points of the skin within the fairing outline (grown by margin metres)."""
    q = loop(.2)[:, :2] * (1, 2.0)
    p = np.stack([P[:, 0], angle(P) * 2.0], 1)
    odd, near = np.zeros(len(p), bool), np.full(len(p), 1e9)
    for a, b in zip(q, np.roll(q, -1, 0)):
        c = (a[1] > p[:, 1]) != (b[1] > p[:, 1])
        with np.errstate(divide="ignore", invalid="ignore"):
            odd ^= c & (p[:, 0] < (b[0] - a[0]) * (p[:, 1] - a[1]) / (b[1] - a[1]) + a[0])
        t = np.clip(((p - a) @ (b - a)) / max((b - a) @ (b - a), 1e-12), 0, 1)
        near = np.minimum(near, np.linalg.norm(p - a - t[:, None] * (b - a), axis=1))
    return odd | (near < margin)


def lip(skin, skip):
    """skip(point) leaves the strip out, where a door opens through it."""
    q = loop()
    out = []
    for side in (-1, 1):
        rows = []
        for i, (x, a, r) in enumerate(q):
            t = (q[min(i + 1, len(q) - 1)] - q[max(i - 1, 0)])[:2]
            t = t * (1, 2.0) / np.linalg.norm(t * (1, 2.0))
            row = []
            for off, up in PROFILE:                        # the outline runs so that (t_a, -t_x) points into the fairing
                xx, aa = x - t[1] * off, a + t[0] * off / 2.0
                d = np.array([0, side * np.sin(aa), -np.cos(aa)])
                h = skin.ray(np.array([xx, 0, AXIS_Z]) + (r + .06) * d, -d)      # from close by: the wing is not far
                row.append(h[0] + h[1] * up)
            row = np.array(row)
            if skip(row[2]):
                if len(rows) > 1:
                    out.append(parts.grid(rows, False, side < 0))
                rows = []
                continue
            rows.append(row)
        out.append(parts.grid(rows, False, side < 0))
    return parts.merge(out)
