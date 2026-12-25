"""New parts for the high-poly A320: cabin windows, exhaust plug and guide vanes, blade antennas (numpy)."""
import numpy as np
import shape


def grid(rings, closed=True, flip=False):
    """Quads between equal-length rings, as triangles. rings (r, n, 3)."""
    r, n = len(rings), len(rings[0])
    P = np.concatenate(rings)
    F = []
    for i in range(r - 1):
        for j in range(n if closed else n - 1):
            a, b = i * n + j, i * n + (j + 1) % n
            q = [(a, b, b + n), (a, b + n, a + n)]
            F += [t[::-1] for t in q] if flip else q
    return P, np.array(F)


def merge(parts):
    P, F, o = [], [], 0
    for p, f in parts:
        P.append(p), F.append(np.asarray(f) + o)
        o += len(p)
    return np.vstack(P), np.vstack(F)


def revolve(profile, cx, cy, cz, n=72, flip=False):
    """profile [(x, r)] about the x axis through (cy, cz)."""
    a = np.linspace(0, 2 * np.pi, n, endpoint=False)
    return grid([np.stack([np.full(n, cx + x), cy + r * np.cos(a), cz + r * np.sin(a)], 1) for x, r in profile], True, flip)


def smooth_profile(pts, n):
    q, _, _ = shape.curve(np.array(pts, float), n)
    return q


def exhaust(side):
    """Core nozzle inner wall and lip, turbine rear frame, centre plug; fan-duct hub and outlet guide vanes."""
    d = shape.engine_shift(side)
    y, z = side * shape.ENGINE_Y0 + d[1], -2.266 + d[2]
    out = [revolve([(-2.543, .314), (-2.541, .311), (-2.545, .306), (-2.75, .322), (-3.1, .375), (-3.12, .375)], 0, y, z),
           revolve([(-3.1, .376), (-3.1, .20)], 0, y, z)]
    out.append(revolve(smooth_profile([(-3.12, .235), (-2.85, .232), (-2.6, .205), (-2.35, .150), (-2.12, .078), (-2.04, .035)], 26), 0, y, z, flip=True))
    out.append(revolve([(-2.04, .035), (-2.028, .02), (-2.025, .0005)], 0, y, z, 72, True))
    for k in range(12):      # struts of the turbine rear frame
        out.append(blade_row(k * 2 * np.pi / 12, y, z, (-3.09, -2.98), (.225, .355), .012, 0.0))
    return merge(out)


def fan_duct(side):
    d = shape.engine_shift(side)
    y, z = side * shape.ENGINE_Y0 + d[1], -2.268 + d[2]
    hub = smooth_profile([(-6.24, .305), (-6.1, .40), (-5.9, .475), (-5.5, .56), (-4.9, .635), (-4.15, .668)], 24)
    out = [revolve(hub, 0, y, z, 72, True)]
    n = 34
    for k in range(n):
        out.append(blade_row(k * 2 * np.pi / n, y, z, (-5.92, -5.74), (.46, .85), .014, np.radians(12)))
    return merge(out)


def section(n=9, t=1.0):
    """Closed aerofoil outline, chord 0..1, half thickness about t/2."""
    u = (1 - np.cos(np.linspace(0, np.pi, n))) / 2
    h = t * 2.6 * (.2969 * np.sqrt(u) - .126 * u - .3516 * u ** 2 + .2843 * u ** 3 - .1036 * u ** 4)
    return np.r_[np.stack([u, h], 1), np.stack([u, -h], 1)[-2:0:-1]]


def blade_row(ang, cy, cz, xs, rs, thick, lean):
    s = section(7)
    c = xs[1] - xs[0]
    rings = []
    for r in rs:
        x = xs[0] + s[:, 0] * c
        w = s[:, 1] * thick + (s[:, 0] - .5) * c * np.tan(lean) * 0.6
        rings.append(np.stack([x, cy + r * np.cos(ang) - w * np.sin(ang), cz + r * np.sin(ang) + w * np.cos(ang)], 1))
    return grid(rings, True, True)


def antenna(lo, hi):
    """Swept blade antenna with an aerofoil section and a rounded tip in the box of the coarse one."""
    up = 1.0 if hi[2] > 0 else -1.0
    z0, z1 = (lo[2] - .01, hi[2]) if up > 0 else (hi[2] + .01, lo[2])
    root, tip = (lo[0], lo[0] + .33), (lo[0] + .317 * min(1, (hi[2] - lo[2]) / .38), hi[0])
    s = section(13)
    rings = []
    for f in (0, .1, .25, .45, .65, .8, .9, .95, .98, 1.0):
        k = np.sqrt(max(0.0, 1 - ((f - .8) / .2) ** 2)) if f > .8 else 1.0
        a, b = root[0] + (tip[0] - root[0]) * f, root[1] + (tip[1] - root[1]) * f
        mid, half = (a + b) / 2, (b - a) / 2 * (.55 + .45 * k)
        th = (.05 + (.013 - .05) * f) * max(k, .05)
        rings.append(np.stack([mid - half + 2 * half * s[:, 0], s[:, 1] * th, np.full(len(s), z0 + (z1 - z0) * f)], 1))
    P, F = grid(rings, True, up < 0)
    n = len(s)
    P = np.vstack([P, rings[-1].mean(0)])
    cap = np.array([(len(P) - 1, (len(rings) - 1) * n + j, (len(rings) - 1) * n + (j + 1) % n) for j in range(n)])
    return P, np.vstack([F, cap if up > 0 else cap[:, ::-1]])


# Cabin windows ------------------------------------------------------------------------------------------------------
WIN_W, WIN_H, WIN_Z = .262, .345, .413
WIN_X = [-12.735, -12.195, -11.657, -11.118, -10.58, -10.047, -9.507, -8.967, -8.427, -7.892, -7.354, -6.814, -6.275,
         -5.738, -5.202, -4.377, -3.524, -2.920, -2.360, -1.795, -1.238, -.677, -.114, .448, 1.012, 1.572, 2.130, 2.690,
         3.252, 3.817, 4.374, 4.940, 5.500, 6.062, 6.622, 7.184, 7.747, 8.305, 8.870]


def outline(w, h, n=40):
    a = np.linspace(0, 2 * np.pi, n, endpoint=False)
    c, s = np.cos(a), np.sin(a)
    e = 2 / 3.2
    return np.stack([np.sign(c) * np.abs(c) ** e * w / 2, np.sign(s) * np.abs(s) ** e * h / 2], 1)


def windows(hit):
    """hit(x, z, side) -> (point, outward normal) on the skin. Returns (rims, panes) meshes; cabin.py builds what is behind."""
    rims, panes = [], []
    for side in (-1, 1):
        for x in WIN_X:
            def ring(w, h, up):
                o = []
                for u, v in outline(w, h):
                    p, n = hit(x + u, WIN_Z + v, side)
                    o.append(np.array(p) + np.array(n) * up)
                return np.array(o)
            fl = side > 0
            rims.append(grid([ring(WIN_W + .034, WIN_H + .034, .0005), ring(WIN_W + .024, WIN_H + .024, .0055),
                              ring(WIN_W + .008, WIN_H + .008, .0055), ring(WIN_W - .004, WIN_H - .004, .0025)], True, not fl))
            r = ring(WIN_W - .002, WIN_H - .002, .0035)
            mid = ring((WIN_W) * .55, (WIN_H) * .55, .0045)
            p, f = grid([r, mid], True, not fl)
            n = len(r)
            c, nn = hit(x, WIN_Z, side)
            p = np.vstack([p, np.array(c) + np.array(nn) * .0048])
            t = np.array([(n + j, n + (j + 1) % n, 2 * n) for j in range(n)])
            t = t[:, ::-1] if not fl else t
            panes.append((p, np.vstack([f, t])))
    return merge(rims), merge(panes)
