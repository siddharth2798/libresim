"""Anti-aliased drawing on a float RGB canvas from exact curves (numpy). Coordinates are 4096 px atlas pixels, edges at
whole numbers; the canvas is K times larger. An edge is one canvas pixel wide whatever its slope: no stair-steps."""
import numpy as np
from scipy.interpolate import PchipInterpolator
from scipy.ndimage import gaussian_filter1d


def curve(pts, step=1.0, soft=0.0):
    """A smooth curve through the points (monotone cubic over the chord length); soft evens out measuring noise (pixels)."""
    p = np.asarray(pts, float)
    s = np.r_[0, np.cumsum(np.hypot(*np.diff(p, axis=0).T))]
    q = np.arange(0, s[-1] + step, step).clip(max=s[-1])
    c = np.stack([PchipInterpolator(s, p[:, i])(q) for i in (0, 1)], 1)
    if soft:
        line = np.linspace(c[0], c[-1], len(c))  # the ends stay where they are
        c = line + gaussian_filter1d(c - line, soft / step, axis=0, mode="mirror") * np.minimum(1, np.minimum(q, s[-1] - q) / soft)[:, None]
    return c


def rrect(x0, y0, x1, y1, r, n=12):
    """Closed rounded rectangle, clockwise from the top left."""
    a = np.linspace(0, np.pi / 2, n)
    c, s = np.cos(a), np.sin(a)
    return np.vstack([np.stack([x0 + r - r * c, y0 + r - r * s], 1), np.stack([x1 - r + r * s, y0 + r - r * c], 1),
                      np.stack([x1 - r + r * c, y1 - r + r * s], 1), np.stack([x0 + r - r * s, y1 - r + r * c], 1)])


def circle(x, y, r, n=64):
    a = np.linspace(0, 2 * np.pi, n, endpoint=False)
    return np.stack([x + r * np.cos(a), y + r * np.sin(a)], 1)


class Canvas:
    def __init__(self, rgb, k):
        self.a, self.k = rgb, k

    def _box(self, p, m):
        h, w = self.a.shape[:2]
        x0, y0 = np.floor(p.min(0) - m).astype(int).clip(0)
        x1, y1 = np.ceil(p.max(0) + m).astype(int) + 1
        return x0, y0, min(x1, w), min(y1, h)

    def _dist(self, p, closed, reach):
        """Distance to the polyline inside its box (inf beyond reach), and even-odd inside when closed."""
        x0, y0, x1, y1 = self._box(p, reach)
        d = np.full((y1 - y0, x1 - x0), np.inf, np.float32)
        inside = np.zeros(d.shape, bool)
        q = np.vstack([p, p[:1]]) if closed else p
        for a, b in zip(q[:-1], q[1:]):
            u0, v0, u1, v1 = self._box(np.stack([a, b]), reach)
            u1, v1 = min(u1, x1), min(v1, y1)
            if u1 > u0 and v1 > v0:
                X, Y = np.arange(u0, u1) + .5 - a[0], (np.arange(v0, v1) + .5 - a[1])[:, None]
                e = b - a
                t = np.clip((X * e[0] + Y * e[1]) / max(e @ e, 1e-9), 0, 1)
                s = (slice(v0 - y0, v1 - y0), slice(u0 - x0, u1 - x0))
                d[s] = np.minimum(d[s], np.hypot(X - t * e[0], Y - t * e[1]))
            if closed and a[1] != b[1]:
                yc = np.arange(y0, y1) + .5
                r = np.flatnonzero((yc >= min(a[1], b[1])) & (yc < max(a[1], b[1])))
                if len(r):
                    xc = a[0] + (yc[r] - a[1]) * (b[0] - a[0]) / (b[1] - a[1])
                    inside[r] ^= (np.arange(x0, x1) + .5)[None] > xc[:, None]
        return (slice(y0, y1), slice(x0, x1)), d, inside

    def _blend(self, s, cov, col):
        cov = np.clip(cov, 0, 1)[..., None]
        self.a[s] = self.a[s] * (1 - cov) + np.asarray(col, np.float32) * cov

    def stroke(self, pts, width, col, closed=False, alpha=1.0):
        w = width * self.k / 2
        s, d, _ = self._dist(np.asarray(pts, float) * self.k, closed, w + 2)
        self._blend(s, np.minimum(w - d + .5, 2 * w) * alpha, col)

    def fill(self, pts, col, alpha=1.0):
        s, d, ins = self._dist(np.asarray(pts, float) * self.k, True, 2)
        self._blend(s, np.where(ins, d + .5, .5 - d) * alpha, col)

    def rect(self, x0, y0, x1, y1, col):
        self.fill([(x0, y0), (x1, y0), (x1, y1), (x0, y1)], col)
