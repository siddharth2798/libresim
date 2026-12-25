"""C172S wheel fairings (main 0.90 x 0.32 m, nose 0.81 x 0.28 m: c172_exterior.md) as smooth shells, and the 6.00-6 main tyres."""
import numpy as np

import solids as S

N = 2.35  # section exponent: 2 = ellipse, more = fuller


def _smooth(s, xs, ys):
    """Monotone-looking smooth curve through a table (cosine-blended, then box-smoothed)."""
    q = np.linspace(0, 1, 401)
    y = np.interp(q, xs, ys)
    k = np.hanning(61)
    k /= k.sum()
    pad = np.concatenate([2 * y[0] - y[60:0:-1], y, 2 * y[-1] - y[-2:-62:-1]])
    return np.interp(s, q, np.convolve(pad, k, "same")[60:-60])


class Shell:
    """x0..x1 length; half width, top and bottom tables over s = 0 (nose) .. 1 (tail), relative to the middle line z0."""

    def __init__(self, x0, x1, y0, z0, w, top, bot, tail=0.10):
        self.x0, self.x1, self.y0, self.z0, self.w, self.top, self.bot, self.tail = x0, x1, y0, z0, w, top, bot, tail

    def at(self, s):
        e = np.sqrt(np.clip(1 - np.clip(1 - s / 0.33, 0, 1) ** 2.2, 0, 1))             # round nose
        g = np.sqrt(np.clip(1 - np.clip((s - (1 - self.tail)) / self.tail, 0, 1) ** 2, 0.0, 1)) ** 0.8  # rounded tail edge
        f = e * g
        return _smooth(s, *self.w) * f, _smooth(s, *self.top) * f, _smooth(s, *self.bot) * f, _smooth(s, (0, 0.35, 1), (-0.03, 0, 0.035))

    def solid(self, n=52, k=44):
        s = 0.5 * (1 - np.cos(np.linspace(0.0, np.pi, n)))
        t = np.linspace(0, 2 * np.pi, k, endpoint=False)
        cy, cz = np.sign(np.cos(t)) * np.abs(np.cos(t)) ** (2 / N), np.sign(np.sin(t)) * np.abs(np.sin(t)) ** (2 / N)
        R = []
        for si in s:
            w, u, d, c = [max(float(v), 1e-4) if i < 3 else float(v) for i, v in enumerate(self.at(si))]
            z = np.where(cz > 0, cz * u, cz * d)
            R.append(np.stack([np.full(k, self.x0 + si * (self.x1 - self.x0)), self.y0 + cy * w, self.z0 + c + z], 1))
        return S.outward(S.rings(R))

    def bottom(self, x, y):
        w, _, d, c = self.at((x - self.x0) / (self.x1 - self.x0))
        return self.z0 + c - d * np.clip(1 - np.clip(np.abs(y - self.y0) / np.maximum(w, 1e-4), 0, 1) ** N, 0, 1) ** (1 / N)

    def slot(self, xc, a, b, k=48, m=5, off=0.0015):
        """Dark opening round the tyre: a patch that follows the underside, half sizes a along and b across."""
        t = np.linspace(0, 2 * np.pi, k, endpoint=False)
        q = np.stack([np.sign(np.cos(t)) * np.abs(np.cos(t)) ** 0.45 * a, np.sign(np.sin(t)) * np.abs(np.sin(t)) ** 0.45 * b], 1)
        P = [np.array([[xc, self.y0, self.bottom(np.array(xc), np.array(self.y0)) - off]])]
        for f in np.linspace(0, 1, m + 1)[1:]:
            x, y = xc + q[:, 0] * f, self.y0 + q[:, 1] * f
            P.append(np.stack([x, y, self.bottom(x, y) - off], 1))
        F = [(0, 1 + (i + 1) % k, 1 + i) for i in range(k)]
        for r in range(m - 1):
            o, p = 1 + r * k, 1 + (r + 1) * k
            for i in range(k):
                j = (i + 1) % k
                F += [(o + i, o + j, p + j), (o + i, p + j, p + i)]
        P, F = np.vstack(P), np.array(F)
        nz = np.cross(P[F[:, 1]] - P[F[:, 0]], P[F[:, 2]] - P[F[:, 0]])[:, 2]
        F[nz > 0] = F[nz > 0][:, ::-1]
        return P, F


def main_shell(y, ax, az):
    return Shell(ax - 0.345, ax + 0.555, y, az + 0.072, ((0, 0.3, 0.55, 0.8, 1), (0.118, 0.128, 0.122, 0.088, 0.045)),
                 ((0, 0.3, 0.55, 0.8, 1), (0.150, 0.168, 0.158, 0.092, 0.040)), ((0, 0.3, 0.55, 0.8, 1), (0.140, 0.150, 0.140, 0.095, 0.045)))


def nose_shell(ax, az):
    return Shell(ax - 0.30, ax + 0.51, 0.0, az + 0.03, ((0, 0.3, 0.55, 0.8, 1), (0.100, 0.112, 0.105, 0.072, 0.035)),
                 ((0, 0.3, 0.55, 0.8, 1), (0.130, 0.150, 0.135, 0.080, 0.035)), ((0, 0.3, 0.55, 0.8, 1), (0.120, 0.130, 0.122, 0.085, 0.040)))


def tyre_wheel(y, ax, az, r=0.213, w=0.077, rim=0.085):
    """6.00-6: 16.8 to 17.5 in across, four grooves; hub inside the fairing."""
    out = [(-w * 0.82, rim), (-w * 0.98, rim + 0.02), (-w, r * 0.72), (-w * 0.93, r * 0.88), (-w * 0.74, r * 0.965)]
    for g in (-0.5, -0.17, 0.17, 0.5):
        out += [((g - 0.05) * w, r - 0.004 * abs(g)), ((g - 0.04) * w, r - 0.007), ((g + 0.04) * w, r - 0.007), ((g + 0.05) * w, r - 0.004 * abs(g))]
    out += [(-a, b) for a, b in out[4::-1]]
    c = (ax, y, az)
    return S.lathe(c, (0, 1, 0), out, 72), S.lathe(c, (0, 1, 0), [(-w * 0.8, 0.02), (-w * 0.8, rim), (w * 0.8, rim), (w * 0.8, 0.02)], 40)


def build(M, mk, uv, rubber, axle):
    ax, y, az = axle
    for s, n, wheel in ((-1, "fairing2", "LeftWheel"), (1, "fairing3", "RightWheel")):
        sh = main_shell(y * s, ax, az)
        mk(n, [(sh.solid(), M["paint"], uv), (sh.slot(ax, 0.185, 0.090), M["black"], None)])
        t, h = tyre_wheel(y * s, ax, az)
        mk(wheel, [(t, M["tyre"], rubber), (h, M["metal"], None)])
        disc = S.lathe((ax, (y - 0.103) * s, az), (0, 1, 0), [(-0.005, 0.03), (-0.005, 0.082), (0.005, 0.082), (0.005, 0.03)], 40)
        mk(n.replace("fairing2", "Left").replace("fairing3", "Right") + "WheelBrake", [(disc, M["metal"], None)])
    sh = nose_shell(-0.033, -0.211)
    mk("fairing1", [(sh.solid(), M["paint"], uv), (sh.slot(-0.033, 0.145, 0.068), M["black"], None)])
