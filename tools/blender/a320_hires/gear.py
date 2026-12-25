"""Pipes, clamps and placards on the landing gear legs. Every part hangs on the leg node that carries it."""
import numpy as np

import parts
import solids

# Leg axes, x at height z (measured on the model): the main leg leans aft at the top, the nose leg forward at the foot.
MAIN_AXIS = (lambda z: -1.253 - (z + 3.0) * .136, 3.871)
NOSE_AXIS = (lambda z: -13.432 + (z + 2.4) * .147, 0.0)
STEER_AXIS = (lambda z: -13.545 + (z + 3.2) * .147, 0.0)


class Leg:
    """Polar coordinates round a leg: angle 0 = forward, 90 = right."""

    def __init__(self, ctx, nodes, axis, y):
        self.ctx, self.nodes, self.x, self.y = ctx, nodes, axis, y

    def dir(self, deg):
        a = np.radians(deg)
        return np.array([-np.cos(a), np.sin(a), 0.0])

    def centre(self, z):
        return np.array([self.x(z), self.y, z])

    def radius(self, deg, z):
        c, d = self.centre(z), self.dir(deg)
        h = [self.ctx.reach(n, c + d * .45, -d, .45) for n in self.nodes]
        r = [np.linalg.norm(p - c) for p in h if p is not None]
        return max(r) if r else 0.0

    def at(self, deg, z, off):
        return self.centre(z) + self.dir(deg) * (self.radius(deg, z) + off)

    def pipe(self, deg, z0, z1, r, gap=.004, n=8, limit=.17):
        """A pipe lying along the leg; it bridges hollows and is kept off at steps."""
        z = np.linspace(z0, z1, max(4, int(abs(z1 - z0) / .05)))
        q = np.array([min(self.radius(deg, v), limit) for v in z])
        k = np.array([q[max(i - 1, 0):i + 2].max() for i in range(len(q))])
        k = np.convolve(np.r_[k[0], k, k[-1]], (.25, .5, .25), "valid")
        path = np.array([self.centre(v) + self.dir(deg) * (m + gap + r) for v, m in zip(z, np.maximum(k, q))])
        return path, solids.tube(solids.smooth(path, .05), r, n)

    def clamp(self, p, deg, w):
        """A clamp block over pipes at p with a bolt head."""
        d = self.dir(deg)
        t = np.cross(d, (0, 0, 1))
        return parts.merge([solids.block(p, d, t, (0, 0, 1), (.020, w, .016)), solids.block(p + d * .012, d, t, (0, 0, 1), (.006, .009, .009))])

    def plate(self, deg, z, w, h, off=.002):
        """(plate, dark lines) of a small placard."""
        d = self.dir(deg)
        t, u = np.cross((0, 0, 1), d), np.array([0, 0, 1.0])
        r = max(self.radius(deg + e, z + f) for e in (-8, 0, 8) for f in (-h / 2, 0, h / 2))
        c = self.centre(z) + d * (r + off)
        lines = [solids.block(c + d * .0013 + u * h * (.28 - .19 * k) - t * w * (0, .05, .12, .02)[k], d, t, u, (.0006, w * (.78, .66, .52, .72)[k], h * .07)) for k in range(4)]
        return solids.block(c, d, t, u, (.002, w, h)), parts.merge(lines)


def hang(ctx, name, leg, mats):
    for key, (tag, mat) in mats.items():
        if leg[key]:
            ctx.new_object("detail_%s_%s" % (tag, name), parts.merge(leg[key]), ctx.materials[mat], 40, ctx.node(leg["node"]))


KIT = {"pipe": ("lines", "a320_pipe"), "clamp": ("clamps", "a320_trim"), "hose": ("hoses", "a320_hose"), "plate": ("placards", "a320_placard"), "ink": ("placard_ink", "a320_seal")}


def bundle(leg, out, degs, z0, z1, r, every=.24, hose=False):
    """Parallel pipes with common clamps."""
    paths = []
    for a in degs:
        path, t = leg.pipe(a, z0, z1, r)
        paths.append(path)
        out["hose" if hose else "pipe"].append(t)
    mid = float(np.mean(degs))
    for f in np.arange(.06, .97, every / abs(z1 - z0)):
        p = np.mean([solids.smooth(q, .02)[int(f * (len(solids.smooth(q, .02)) - 1))] for q in paths], 0)
        out["clamp"].append(leg.clamp(p, mid, .030 + (len(degs) - 1) * .036))
    return paths


def kit(node):
    return dict(node=node, pipe=[], clamp=[], hose=[], plate=[], ink=[])


def main_leg(ctx, side, tag):
    leg = Leg(ctx, ["MLGFitting" + tag], MAIN_AXIS[0], side * MAIN_AXIS[1])
    out = kit("pivot_gear_main_" + tag)
    s = 1 if side > 0 else -1
    bundle(leg, out, [s * 62, s * 76], -2.05, -3.02, .0062)        # outboard: brake pressure, two systems
    bundle(leg, out, [-s * 64], -2.00, -3.05, .0085, .30, True)    # inboard: electrical conduit
    tube = Leg(ctx, ["MLGSlidingTubeAxle" + tag], MAIN_AXIS[0], side * MAIN_AXIS[1])
    for z in (-3.30,):                                             # collar with a drain boss below the cylinder
        a = [tube.at(d, z, .004) for d in np.arange(0, 361, 15)]
        out["clamp"].append(solids.tube(np.array(a), .006, 6))
    for deg, z, w, h in ((s * 34, -2.62, .075, .050), (s * 30, -2.86, .055, .070), (-s * 34, -2.86, .070, .042)):
        p, i = leg.plate(deg, z, w, h)
        out["plate"].append(p), out["ink"].append(i)
    hang(ctx, "main_" + tag, out, KIT)


def nose_leg(ctx):
    leg = Leg(ctx, ["NLGFitting"], *NOSE_AXIS)
    out = kit("pivot_gear_nose")
    for s in (-1, 1):
        paths = bundle(leg, out, [s * 44, s * 58], -2.14, -2.70, .0058, .16)
        for k, q in enumerate(paths):                               # on to the steering actuators beside the leg
            e = np.array([q[-1][0] - .012 - .014 * k, s * (.175 + .018 * k), -2.845])
            m = (q[-1] + e) / 2 + np.array([-.018, s * .012, -.03])
            out["pipe"].append(solids.tube(solids.smooth([q[-2], q[-1], m, e], .02), .0058))
            out["clamp"].append(solids.tube(np.array([e + (0, 0, .012), e, e - (0, 0, .022)]), .0092, 6))
    bundle(leg, out, [8], -2.44, -2.66, .008, .12, True)            # light harness
    for deg, z, w, h in ((-28, -2.60, .050, .034), (28, -2.60, .040, .055)):
        p, i = leg.plate(deg, z, w, h)
        out["plate"].append(p), out["ink"].append(i)
    hang(ctx, "nose", out, KIT)
    low = Leg(ctx, ["NLGFittingLower", "NLGSlidingTubeAxle"], *STEER_AXIS)
    out = kit("pivot_nose_steer")
    for s in (-1, 1):                                               # sensor leads down the torque links
        a = low.at(s * 118, -3.36, .010)
        pts = [low.at(s * 118, -3.20, .010), a, (-13.375, s * .098, -3.47), (-13.285, s * .064, -3.62), (-13.262, s * .050, -3.68),
               (-13.300, s * .064, -3.75), (-13.420, s * .092, -3.86), (-13.520, s * .100, -3.93)]
        out["hose"].append(solids.tube(solids.smooth(pts, .025), .0052))
        for i in (1, 3, 5):
            out["clamp"].append(solids.block(pts[i], (1, 0, 0), (0, 1, 0), (0, 0, 1), (.018, .016, .014)))
    p, i = low.plate(0, -3.36, .060, .036)
    out["plate"].append(p), out["ink"].append(i)
    hang(ctx, "nose_steer", out, KIT)
