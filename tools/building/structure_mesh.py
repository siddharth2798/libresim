"""Meshes for tagged structures (buildings plan B3b; tags in building/structure_tags.py), in the BLD3 base mesh.

Every vertex has band BAND_STRUCT: the building shader then draws CUSTOM0.rgb (sRGB) as a plain painted
or metal surface, no windows, no parapet (game/world/building.gdshader). Roof type 0, class 0.
  chimney        tapered round stack with a soot ring at the top
  storage tank   short cylinder with a shallow cone lid (the white tank farms of Trombay, Uran, Kochi)
  silo           tall cylinder with a cone top
  cooling tower  hyperboloid shell, dark inside showing at the rim
  water tower    shaft, flared bowl and lid (Indian overhead tank)
  canopy         `building=roof` outline as a 1 m slab on posts (fuel station forecourts, sheds)
Untagged sizes come from the footprint (diameter = circle of the same area) or a per-kind default;
tagged heights are honoured up to MAX_H.
"""
import math

import mapbox_earcut as earcut
import numpy as np

from building import structure_tags as ST

BAND_STRUCT = 246
MAX_H = 320.0
CANOPY_T = 1.0  # slab thickness (m)
DEFAULT_D = {ST.CHIMNEY: 4.0, ST.TANK: 15.0, ST.SILO: 6.0, ST.COOLING: 60.0, ST.WATER: 10.0}
FASCIA = [(196, 44, 40), (36, 84, 168), (236, 186, 44), (44, 136, 72), (232, 232, 228)]  # generic, no brands


def unit(oid, salt):
    """Stable 0..1 from an OSM id."""
    return ((oid * 2654435761 + salt * 40503) % 1000003) / 1000003.0


def ring_area(ring):
    r = np.asarray(ring, float)
    return 0.5 * float(np.dot(r[:, 0], np.roll(r[:, 1], -1)) - np.dot(r[:, 1], np.roll(r[:, 0], -1)))


def size(s):
    """(diameter, height) in metres."""
    if s.ring and s.kind != ST.CANOPY:
        d = 2.0 * math.sqrt(abs(ring_area(s.ring)) / math.pi)
    elif math.isfinite(s.diameter):
        d = s.diameter
    else:
        d = DEFAULT_D.get(s.kind, 10.0)
    d = min(max(d, 1.5), 150.0)
    defaults = {ST.CHIMNEY: min(max(d * 12.0, 25.0), 120.0), ST.TANK: min(max(0.55 * d, 5.0), 22.0),
                ST.SILO: min(max(2.2 * d, 8.0), 40.0), ST.COOLING: min(max(1.25 * d, 25.0), 160.0),
                ST.WATER: 18.0 if d <= 14.0 else min(d * 1.2, 40.0), ST.CANOPY: 5.5}
    h = s.height if math.isfinite(s.height) and 1.0 <= s.height <= MAX_H else defaults[s.kind]
    if s.kind == ST.CANOPY:
        h = min(max(h, 3.0), 12.0)
    return d, h


def profile(kind, r, h):
    """[(radius, height above ground)] bottom to top for the round kinds."""
    if kind == ST.CHIMNEY:
        return [(r, 0.0), (r * 0.6, h)]
    if kind == ST.TANK:
        lid = min(0.12 * r, 0.3 * h)
        return [(r, 0.0), (r, h - lid), (r * 0.05, h)]
    if kind == ST.SILO:
        return [(r, 0.0), (r, h - 0.35 * r), (r * 0.12, h)]
    if kind == ST.COOLING:  # hyperboloid: throat at ~3/4 of the height
        return [(r * f, h * t) for t, f in ((0, 1.0), (0.15, 0.86), (0.35, 0.71), (0.55, 0.61), (0.75, 0.57),
                                            (0.9, 0.59), (1.0, 0.63))]
    # water tower: bowl of diameter 2r on a shaft
    rs, hb = max(r * 0.3, 1.0), max(h - 1.1 * r, 0.45 * h)
    return [(rs, 0.0), (rs, hb), (r, hb + 0.45 * r), (r, h - 0.12 * r), (r * 0.2, h)]


def colours(s):
    """(wall rgb, top rgb) in sRGB."""
    u = unit(s.id, 1)
    if s.kind == ST.CHIMNEY:
        wall = (150, 82, 62) if u < 0.3 else (170, 165, 156)
        return wall, (42, 40, 38)
    if s.kind == ST.TANK:
        wall = (228, 226, 220) if u < 0.6 else (196, 199, 203) if u < 0.9 else (222, 212, 186)
        return wall, tuple(int(v * 0.92) for v in wall)
    if s.kind == ST.SILO:
        wall = (190, 194, 196) if u < 0.6 else (176, 170, 160)
        return wall, wall
    if s.kind == ST.COOLING:
        return (182, 178, 168), (58, 58, 56)
    wall = (198, 192, 178) if u < 0.7 else (204, 212, 222)
    return wall, wall


class Emit:
    """Vertices of one structure: tile-local render axes, band BAND_STRUCT."""

    def __init__(self, acc, x0, y0, pid, hcm):
        self.acc, self.x0, self.y0, self.style, self.hcm = acc, x0, y0, (pid & 63) << 2, hcm

    def v(self, x, y, z, rgb, ground=False):
        return self.acc.vert(x - self.x0, z, -(y - self.y0), rgb, self.style, self.hcm, BAND_STRUCT,
                             0 if ground else 255)


def circle(cx, cy, r, n):
    return [(cx + r * math.cos(2 * math.pi * k / n), cy + r * math.sin(2 * math.pi * k / n)) for k in range(n)]


def lathe(em, cx, cy, prof, base, n, rgb, top_rgb, on_ground=True):
    """Rings along the profile, walls between them, a fan over the last ring (CCW, facing up). on_ground: the first
    ring stands on the ground (contact shadow); false for a colour band higher up."""
    acc = em.acc
    first = None
    for j, (r, z) in enumerate(prof):
        lo = len(acc.pos)
        for x, y in circle(cx, cy, r, n):
            em.v(x, y, base + z, rgb, ground=on_ground and j == 0)
        if first is not None:
            acc.walls(first, lo, n)
        first = lo
    rt, zt = prof[-1]
    c = em.v(cx, cy, base + zt - (0.5 if top_rgb[0] < 80 else 0.0), top_rgb)
    rim = len(acc.pos)
    for x, y in circle(cx, cy, rt, n):
        em.v(x, y, base + zt, top_rgb)
    for k in range(n):
        acc.ccw(c, rim + k, rim + (k + 1) % n)


def slab(em, ring, z0, z1, side_rgb, top_rgb, under_rgb, on_ground=False):
    """A prism over a CCW ring with top and underside caps."""
    acc, n = em.acc, len(ring)
    lo = len(acc.pos)
    for j, z in enumerate((z0, z1)):
        for x, y in ring:
            em.v(x, y, z, side_rgb, ground=on_ground and j == 0)
    acc.walls(lo, lo + n, n)
    tri = earcut.triangulate_float64(np.asarray(ring, float), np.array([n], np.uint32))
    for z, rgb, up in ((z1, top_rgb, True), (z0, under_rgb, False)):
        cap = len(acc.pos)
        for x, y in ring:
            em.v(x, y, z, rgb)
        for t in range(0, len(tri), 3):
            a, b, c = cap + int(tri[t]), cap + int(tri[t + 1]), cap + int(tri[t + 2])
            acc.ccw(a, b, c) if up else acc.idx.extend((a, b, c))


def segments(d):
    return 8 if d < 3.0 else 12 if d < 10.0 else 16 if d < 30.0 else 24


def build(acc, s, ground, x0, y0):
    """Mesh one structure into acc; ground(xs, ys) -> terrain heights. Returns its collision volumes
    [(ring ndarray, z bottom, z top)] in world metres."""
    d, h = size(s)
    pid = int(unit(s.id, 7) * 64)
    if s.kind == ST.CANOPY:
        ring = np.asarray(s.ring, float)
        if len(ring) < 3 or abs(ring_area(ring)) < 4.0:
            return []
        if ring_area(ring) < 0:
            ring = ring[::-1]
        base = float(np.min(ground(ring[:, 0], ring[:, 1]))) - 0.3
        em = Emit(acc, x0, y0, pid, (int(round(h * 100)) & ~63) & 0xFFFF)  # class 0, region 0 (BLD4)
        fascia = FASCIA[int(unit(s.id, 3) * len(FASCIA)) % len(FASCIA)]
        slab(em, ring.tolist(), base + h - CANOPY_T, base + h, fascia, (236, 236, 234), (214, 214, 210))
        for px, py in posts(ring):
            sq = [(px - 0.25, py - 0.25), (px + 0.25, py - 0.25), (px + 0.25, py + 0.25), (px - 0.25, py + 0.25)]
            slab(em, sq, base, base + h - CANOPY_T, (200, 200, 198), (200, 200, 198), (200, 200, 198), True)
        return [(ring, base + h - CANOPY_T, base + h)]
    r = d * 0.5
    prof = profile(s.kind, r, h)
    n = 24 if s.kind == ST.COOLING else segments(d)
    rmax = max(p[0] for p in prof)
    foot = np.asarray(circle(s.x, s.y, rmax, 12))
    base = float(np.min(ground(foot[:, 0], foot[:, 1]))) - 0.3
    top = max(z for _, z in prof)
    em = Emit(acc, x0, y0, pid, (min(65535, int(round(top * 100))) & ~63) & 0xFFFF)
    wall, cap = colours(s)
    lathe(em, s.x, s.y, prof, base, n, wall, cap)
    return [(foot, base, base + top)]


def posts(ring, inset=1.2, max_posts=6):
    """Post positions: corners of the outline pulled 1.2 m inwards, at most six of them."""
    c = ring.mean(axis=0)
    pts = []
    for p in ring:
        v = c - p
        L = float(np.hypot(*v))
        if L > inset * 2:
            pts.append(p + v / L * inset)
    step = max(1, math.ceil(len(pts) / max_posts))
    return pts[::step][:max_posts]
