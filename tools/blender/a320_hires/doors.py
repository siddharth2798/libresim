"""Door gaps cut into the skin: passenger doors, overwing exits, cargo doors; flush handles and cargo hinge blisters.

Outlines (structural frame, metres). Passenger doors use exactly the opening of the working door (aircraft.json
ground.doors and doors.glb's portal: 0.90 x 1.85, corner radius 0.12), a little inside it, so the open door's portal
hides the gap and the shut handle. Exits and cargo doors follow the painted outlines, which agree with Airbus' airport
planning manual (exits 0.51 x 1.02 m, centred 14.43 m aft of the nose; cargo doors 1.82 m wide, 8.16 and 22.69 m aft).
Heights of exits and cargo doors run along the skin; z values below are where that falls on this skin.
"""
import numpy as np

import parts
from patch import Patch

INSET = 0.002      # the gap starts this far inside the portal of a working door
PASS = dict(kind="passenger", w=.90, h=1.85, r=.12, gap=.009, depth=.014)
EXIT = dict(kind="exit", w=.51, r=.11, z0=-.152, z1=.847, gap=.007, depth=.010)
CARGO = dict(kind="cargo", w=1.82, r=.13, z0=-2.150, z1=-.642, gap=.009, depth=.014)
DOORS = [dict(PASS, id="L1", x=-13.78, side=-1, z0=-.58), dict(PASS, id="R1", x=-13.76, side=1, z0=-.58),
         dict(PASS, id="L2", x=10.85, side=-1, z0=-.50), dict(PASS, id="R2", x=10.87, side=1, z0=-.50),
         dict(EXIT, id="EL1", x=-4.377, side=-1), dict(EXIT, id="ER1", x=-4.377, side=1),
         dict(EXIT, id="EL2", x=-3.524, side=-1), dict(EXIT, id="ER2", x=-3.524, side=1),
         dict(CARGO, id="CF", x=-10.637, side=1), dict(CARGO, id="CA", x=3.880, side=1)]
HANDLE = dict(a=.34, h=1.01, w=.14, hh=.34)   # where doors.glb paints the handle flap: aft of the forward edge, above the sill


class Outline:
    """A rounded rectangle on the skin in (x, h): h is height for a passenger door, skin length from the sill otherwise."""

    def __init__(self, d, skin):
        self.d, self.skin, self.side = d, skin, d["side"]
        z = np.linspace(d["z0"], d.get("z1", d["z0"] + d.get("h", 0)), 80)
        y = np.array([skin.at(d["x"], v, self.side)[0][1] for v in z])
        s = np.r_[0, np.cumsum(np.hypot(np.diff(y), np.diff(z)))]
        self.z, self.s = z, s
        self.plain = d["kind"] == "passenger"
        self.h = d["h"] if self.plain else float(s[-1])

    def to_z(self, h):
        if self.plain or h > self.h:
            return h + (self.d["z0"] if self.plain else self.z[-1] - self.h)
        return float(np.interp(h, self.s, self.z))

    def squash(self, z):
        """dz per metre of skin."""
        return float(np.interp(z, (self.z[1:] + self.z[:-1]) / 2, np.diff(self.z) / np.diff(self.s)))

    def rect(self, x, h, w, hh, r, off=0.0, n=7):
        """Points (x, z) anticlockwise round a rounded rectangle centred at (x, h), moved outward by off along the skin."""
        out = []
        for k, (sx, sy) in enumerate(((1, 1), (-1, 1), (-1, -1), (1, -1))):
            for t in np.linspace(0, np.pi / 2, n) + k * np.pi / 2:
                c, s = np.cos(t), np.sin(t)
                z = self.to_z(h + sy * (hh / 2 - r) + r * s)
                out.append((x + sx * (w / 2 - r) + (r + off) * c, z + off * s * self.squash(z)))
        return np.array(out)

    def edge(self, off=0.0):
        d = self.d
        return self.rect(d["x"], self.h / 2, d["w"], self.h, d["r"], off)

    def lift(self, poly, up, base=None, step=.09):
        """Skin points of an (x, z) loop raised by up along the normal, long sides divided. Loops that are to be joined
        share a base loop, which sets the number of divisions."""
        base, out = poly if base is None else base, []
        for a, b, c, d in zip(poly, np.roll(poly, -1, 0), base, np.roll(base, -1, 0)):
            n = max(1, int(np.ceil(np.hypot(*(d - c)) / step)))
            for k in range(n):
                p, nn, _ = self.skin.at(*(a + (b - a) * k / n), self.side)
                out.append(p + nn * up)
        return np.array(out)


def facing(part, want):
    """Turn a sheet over if it does not face want."""
    P, F = part
    n = np.cross(P[F[:, 1]] - P[F[:, 0]], P[F[:, 2]] - P[F[:, 0]])
    return (P, F) if (n @ want).sum() > 0 else (P, F[:, ::-1])


def capped(rings):
    """Rings closed over the last one."""
    P, F = parts.grid(rings, True)
    n, o = len(rings[0]), (len(rings) - 1) * len(rings[0])
    P = np.vstack([P, rings[-1].mean(0)])
    return P, np.vstack([F, [(o + j, o + (j + 1) % n, len(P) - 1) for j in range(n)]])


def clip(p, faces, poly):
    """Cut faces along a convex anticlockwise (x, z) loop; returns the pieces (inside, outside)."""
    rest = set()
    for a, b in zip(poly, np.roll(poly, -1, 0)):
        no = np.array([b[1] - a[1], 0, a[0] - b[0]])
        no /= np.linalg.norm(no)
        co = np.array([a[0], 0, a[1]])
        faces = p.split(faces, co, no)
        inside = {f for f in faces if (np.array(f.calc_center_median()) - co) @ no < 0}
        rest |= faces - inside
        faces = inside
    return faces, rest


def recess(o, off=0.0):
    """Loop of the handle recess, moved out by off; None for the exits."""
    d = o.d
    if d["kind"] == "exit":
        return None
    if o.plain:
        return o.rect(d["x"] - d["w"] / 2 + HANDLE["a"], HANDLE["h"], HANDLE["w"], HANDLE["hh"], .03, off, 5)
    return o.rect(d["x"], .22, .26, .11, .03, off, 5)


def cut(m, N, outlines):
    """Remove the gap ring and the handle recess of every door from the skin; returns (mesh, corner normals)."""
    c = m.P[m.F]
    lo, hi = c.min(1), c.max(1)
    ny = np.cross(c[:, 1] - c[:, 0], c[:, 2] - c[:, 0])[:, 1]
    near, box = np.zeros(len(m.F), bool), []
    for o in outlines:
        a, b = o.edge().min(0), o.edge().max(0)
        box.append((a, b))
        near |= (hi[:, 0] > a[0]) & (lo[:, 0] < b[0]) & (hi[:, 2] > a[1]) & (lo[:, 2] < b[1]) & (ny * o.side > 0) & (c[:, :, 1] * o.side > .3).all(1)
    near &= (m.M == 0) & (np.abs(c[:, :, 1]).max(1) < 2.2)
    p = Patch(m, N, near)
    for o, (a, b) in zip(outlines, box):
        g = set()
        for f in p.bm.faces:
            v = np.array([q.co[:] for q in f.verts])
            if f.material_index or f.normal.y * o.side <= 0 or (v[:, 1] * o.side).min() < .3 or (v[:, [0, 2]].max(0) < a).any() or (v[:, [0, 2]].min(0) > b).any():
                continue
            s = o.skin.at(*v.mean(0)[[0, 2]], o.side)
            if s is not None and abs(s[0][1] - v[:, 1].mean()) < .06:
                g.add(f)
        door, _ = clip(p, g, o.edge(-INSET))
        door, ring = clip(p, door, o.edge(-INSET - o.d["gap"]))
        p.delete(ring)
        if recess(o) is not None:
            p.delete(clip(p, door, recess(o))[0])
    return p.finish("DOOR GAPS")


def channel(o):
    """The gap's walls and floor, with a flange under the skin on both sides so that no crack opens."""
    g, d = o.d["gap"], o.d["depth"]
    rings = [o.lift(o.edge(-INSET + a), b, o.edge()) for a, b in ((.006, -.003), (0, -.0004), (0, -d), (-g, -d), (-g, -.0004), (-g - .006, -.003))]
    P, F = parts.grid(rings, True)
    return facing((P, F), (0, o.side, 0))


def pan(o):
    rings = [o.lift(recess(o, a), b, recess(o)) for a, b in ((.006, -.003), (0, -.0004), (-.004, -.020))]
    return facing(capped(rings), (0, o.side, 0))


def handle(o):
    """The lever lies flush in its recess: an upright bar with a wide foot, or a flat bar on a cargo door."""
    d = o.d
    if o.plain:
        x = d["x"] - d["w"] / 2 + HANDLE["a"]
        bars = [(x, HANDLE["h"] + .015, .042, .25, .018), (x, HANDLE["h"] - .115, .10, .045, .014)]
    else:
        bars = [(d["x"], .22, .20, .042, .018)]
    out = []
    for x, h, w, hh, r in bars:
        rings = [o.lift(o.rect(x, h, w, hh, r, a, 4), b, o.rect(x, h, w, hh, r, 0, 4)) for a, b in ((0, -.0195), (0, -.0055), (-.003, -.0025))]
        out.append(facing(capped(rings), (0, o.side, 0)))
    return parts.merge(out)


def blisters(o, n=6):
    """Low fairings over the hinges, just above a cargo door's top edge."""
    out, d = [], o.d
    for x in d["x"] + np.linspace(-.5, .5, n) * (d["w"] - .42):
        rings = [o.lift(o.rect(x, o.h + .055, .16 * k, .075 * k, .03 * k, 0, 4), up, step=1) for k, up in ((1, -.001), (.95, .007), (.82, .013), (.55, .016))]
        out.append(facing(capped(rings), (0, o.side, 0)))
    return parts.merge(out)


def add(ctx, outlines):
    """Objects of the gaps, recesses, handles and blisters."""
    ctx.new_object("detail_door_gaps", parts.merge([channel(o) for o in outlines]), ctx.materials["a320_seal"], 50)
    r = [o for o in outlines if recess(o) is not None]
    ctx.new_object("detail_door_recesses", parts.merge([pan(o) for o in r]), ctx.materials["a320_recess"], 50)
    ctx.new_object("detail_door_handles", parts.merge([handle(o) for o in r]), ctx.materials["a320_trim"], 35)
    ctx.painted("detail_cargo_hinges", parts.merge([blisters(o) for o in r if not o.plain]))
