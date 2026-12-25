"""Building mesh pieces for 10_buildings.py (BLD4 vertex layout; BLD2 is the same without classes).

Per vertex: position, CUSTOM0 = (roof rgb from imagery, style), CUSTOM1 = (height cm lo, hi, band, wall).
  style  = (pid << 2) | roof type (0 flat, 1 pitched roof or dome, 2 terminal, 3 flat in the tagged
           roof:colour, rgb in sRGB); pid 0..63 is a per-building hash the shader turns into wall colour,
           window style and so on (places of worship: religion x 8 + hash, B4).
  height = wall height incl. parapet in cm (16 bit); the shader lays floors out from the ground.
           BLD3: the low 4 bits hold the building class (building/classes.py, 0 = unclassified); BLD4 also
           the B4 colour set in bits 4-5 (0 city, 1 Konkan, 2 Kerala; only games before the regional looks
           read it, newer ones take the look from the file's LOOK trailer), so the shader reads the height in
           64 cm steps (+32 cm, off by at most 32 cm); class = byte 0 & 15 on every vertex.
  band   = 0..200 across a roof's parapet strip (0 outer edge, 200 inside), 250 rooftop box, 253 water tank;
           on pitched roof and dome vertices (roof type 1) the roof material: kind x 40 (building/roofs.py:
           0 clay tile, 40 metal sheet, 80 cement sheet, 120 dome / spire finish).
  wall   = 0 on the ground ring, 255 on every other ring (the shader interpolates height above ground).
Terminals (term = Term(...) from terminal/ref.py): roof type 2; walls get their own top ring, so on
wall vertices CUSTOM0.rgb = cladding colour (sRGB), band = glazing share x 200 (1..200), pid = glass
luminance x 63; the roof keeps the roof colour (sRGB). No hip roof, rooftop boxes or tanks.
Flat roofs of footprints >= PARAPET_MIN_AREA get a sloped parapet strip (outer edge raised by
PARAPET_H); pitched roofs (gable, hip, pyramid, skillion, barrel, saw-tooth) and domes come from
building/roofs.py / building/roof_mesh.py (B2); big flat roofs get a stairwell box and/or a (hexagonal)
water tank.
"""
import math

import mapbox_earcut as earcut
import numpy as np
from shapely.geometry import Polygon

from building import roof_mesh as rm
from building import roofs as br

KIND_BOX, KIND_TANK = 250, 253
CLASS_MASK = 15
LOOK_MASK = 63  # class (bits 0-3) and look region (bits 4-5) in the wall-height field (BLD4)
ROOF_TERMINAL, ROOF_TAGGED = 2, 3
BAND_IN = 200
PARAPET_W, PARAPET_H = 0.55, 0.45
PARAPET_MIN_AREA = 90.0
BOX_MIN_AREA, TANK_MIN_AREA = 250.0, 400.0


class Acc:
    """Vertex / index accumulator for one tile."""

    def __init__(self):
        self.pos, self.c0, self.c1, self.idx = [], [], [], []

    def vert(self, x, y, z, rgb, style, hcm, band, wall):
        self.pos.append((x, y, z))
        self.c0.append((*rgb, style))
        self.c1.append((hcm & 255, hcm >> 8, band, wall))
        return len(self.pos) - 1

    def ccw(self, a, b, c):
        """A triangle counter-clockwise seen from above in the world frame (Godot front = clockwise)."""
        self.idx.extend((a, c, b))

    def walls(self, lo, hi, n):
        for k in range(n):
            k2 = (k + 1) % n
            self.idx.extend((lo + k, hi + k, lo + k2, lo + k2, hi + k, hi + k2))


def inset_ring(ring, d):
    """The ring moved inwards by d with the same vertex count and order, or None."""
    n = len(ring)
    g = Polygon(ring).buffer(-d, join_style=2, mitre_limit=2.5)
    if g.is_empty or g.geom_type != "Polygon" or len(g.interiors) or len(g.exterior.coords) - 1 != n:
        return None
    c = np.asarray(g.exterior.coords)[:-1]
    if (np.dot(c[:, 0], np.roll(c[:, 1], -1)) - np.dot(c[:, 1], np.roll(c[:, 0], -1))) < 0:
        c = c[::-1]
    k = min(range(n), key=lambda s: float(np.abs(np.roll(c, -s, axis=0) - ring).sum()))
    c = np.roll(c, -k, axis=0)
    return c if float(np.abs(c - ring).max()) < d * 3.0 else None


def _rect(p, ang, w, dp):
    """Corners (CCW, world) of a w x dp metre rectangle centred on p, rotated by ang."""
    ca, sa = math.cos(ang), math.sin(ang)
    return [(p[0] + ca * a - sa * b, p[1] + sa * a + ca * b) for a, b in ((-w / 2, -dp / 2), (w / 2, -dp / 2), (w / 2, dp / 2), (-w / 2, dp / 2))]


def _stack(acc, ring2d, y0, y1, x0, yy0, rgb, style, hcm, kind):
    """Vertical prism over a CCW ring (world x/y) from y0 to y1, flat top."""
    n = len(ring2d)
    base = len(acc.pos)
    for y in (y0, y1):
        for (x, yw) in ring2d:
            acc.vert(x - x0, y, -(yw - yy0), rgb, style, hcm, kind, 255)
    acc.walls(base, base + n, n)
    tri = earcut.triangulate_float64(np.asarray(ring2d, float), np.array([n], np.uint32))
    for t in range(0, len(tri), 3):
        acc.ccw(base + n + int(tri[t]), base + n + int(tri[t + 1]), base + n + int(tri[t + 2]))


def rooftop(acc, ring_in, y_roof, area, rnd, x0, y0, rgb, style, hcm):
    """A stairwell / lift box and a water tank on a big flat roof (when they fit inside it)."""
    poly = Polygon(ring_in).buffer(-1.6, join_style=2, mitre_limit=2.0)
    if poly.is_empty or poly.geom_type != "Polygon":
        return
    cen = np.array(poly.centroid.coords[0])
    e = ring_in[1] - ring_in[0]
    ang = math.atan2(e[1], e[0])
    n = len(ring_in)
    if rnd(2) < 0.65:
        w, d = 2.2 + 1.2 * rnd(3), 2.2 + 0.9 * rnd(4)
        k = int(rnd(5) * n)
        for t in (0.45, 0.25, 0.0):
            p = cen + (ring_in[k] - cen) * t
            corners = _rect(p, ang, w, d)
            if poly.contains(Polygon(corners)):
                _stack(acc, corners, y_roof, y_roof + 2.3 + 0.5 * rnd(6), x0, y0, rgb, style, hcm, KIND_BOX)
                break
    if area >= TANK_MIN_AREA and rnd(7) < 0.7:
        k = (int(rnd(8) * n) + 2) % n
        for t in (0.5, 0.3, 0.0):
            p = cen + (ring_in[k] - cen) * t
            r = 0.85 + 0.25 * rnd(9)
            pts = [(p[0] + r * math.cos(a * math.pi / 3), p[1] + r * math.sin(a * math.pi / 3)) for a in range(6)]
            if poly.contains(Polygon(pts)):
                _stack(acc, pts, y_roof, y_roof + 1.15 + 0.3 * rnd(10), x0, y0, rgb, style, hcm, KIND_TANK)
                break


def add_building(acc, ring, x0, y0, base, h, rgb, pid, rnd, roof, area, term=None, cls=0, z0=None, holes=(),
                 clutter=True, roof_rgb=None, wall_rgb=None):
    """Walls + roof of one CCW footprint; returns extra height above base + h (pitched roof rise or dome height).
    roof: building_roofs.Roof (pitched form on a valid quad, or a dome on the flat roof) or None (flat roof).
    term: None, or (cladding rgb 0..255, glazing share 0..1, glass luminance 0..1) of a terminal building.
    cls: building class (building/classes.py) | look region << 4 (building_class.look_bits), stored in the low
        6 bits of the wall-height field (BLD4).
    roof_rgb: the OSM roof:colour (sRGB 0..255) for a flat roof: roof type 3, drawn as is (B4).
    wall_rgb: the OSM building:colour (sRGB 0..255): the walls get their own rings with roof type 3 (B4b). With
        either tag the walls have their own rings, so a tagged roof never colours the walls and vice versa.
    z0: the street level the facade counts floors from when this section starts higher (a tower on its podium:
        base = podium top, z0 = ground); the wall-height field is then the full height from z0.
    holes: CW inner rings (courtyards): walls facing into them, the roof triangulated around them (no parapet).
    clutter: False leaves the stairwell box and tank off (a podium roof under a tower)."""
    n = len(ring)
    z0 = base if z0 is None else z0
    if holes:
        roof = None
    if roof is not None and (term is not None or (roof.form in br.QUAD_FORMS and not br.quad_ok(ring))):
        roof = None  # never a broken mesh: invalid input keeps the flat roof
    pitched = roof is not None and roof.form in br.QUAD_FORMS
    inner = None if pitched or holes or area < PARAPET_MIN_AREA else inset_ring(ring, PARAPET_W)
    ph = PARAPET_H if inner is not None else 0.0
    full = base + h + ph - z0
    hcm = (min(65535, int(round(full * 100))) & ~LOOK_MASK & 0xFFFF) | (cls & LOOK_MASK)
    tagged_roof = roof_rgb is not None and term is None and (roof is None or holes)
    if tagged_roof:
        rgb = roof_rgb
    w0 = int(round(255 * min(max((base - z0) / max(full, 1e-6), 0.0), 1.0)))  # wall byte at this section's foot
    if term is not None:
        pid = int(round(min(max(term[2], 0.0), 1.0) * 63))
        style = (pid << 2) | ROOF_TERMINAL
        gb = int(round(min(max(term[1], 0.005), 1.0) * BAND_IN))
        g = len(acc.pos)
        for z in (base, base + h + ph):  # walls with their own rings: cladding colour, glazing share
            for p in ring:
                acc.vert(p[0] - x0, z, -(p[1] - y0), term[0], style, hcm, gb, 0 if z == base else 255)
        acc.walls(g, g + n, n)
        wstyle, wrgb = style, rgb
    own_walls = term is None and (tagged_roof or wall_rgb is not None)
    if term is None:
        style = (pid << 2) | (1 if pitched else ROOF_TAGGED if tagged_roof else 0)
        # walls: the roof's style, or (a tagged colour on roof or walls) their own rings, type 3 = wall_rgb
        wstyle = (pid << 2) | (ROOF_TAGGED if wall_rgb is not None else 0) if own_walls else style
        wrgb = wall_rgb if wall_rgb is not None else rgb
        g = len(acc.pos)
        for p in ring:
            acc.vert(p[0] - x0, base, -(p[1] - y0), wrgb, wstyle, hcm, 0, w0)
        if own_walls:
            for p in ring:
                acc.vert(p[0] - x0, base + h + ph, -(p[1] - y0), wrgb, wstyle, hcm, 0, 255)
            acc.walls(g, g + n, n)
    t0 = len(acc.pos)
    for p in ring:
        acc.vert(p[0] - x0, base + h + ph, -(p[1] - y0), rgb, style, hcm, 0 if inner is not None or pitched else BAND_IN, 255)
    if term is None and not own_walls:
        acc.walls(g, t0, n)
    if pitched:
        ctx = (x0, y0, rgb, style, hcm, roof.kind * br.KIND_STEP)
        return rm.build_quad(acc, roof, ring, list(range(t0, t0 + n)), base + h, ctx, rnd)
    roof_ring, roof0 = ring, t0
    if inner is not None:
        i0 = len(acc.pos)
        for p in inner:
            acc.vert(p[0] - x0, base + h, -(p[1] - y0), rgb, style, hcm, BAND_IN, 255)
        for k in range(n):
            k2 = (k + 1) % n
            acc.ccw(t0 + k, t0 + k2, i0 + k2)
            acc.ccw(t0 + k, i0 + k2, i0 + k)
        roof_ring, roof0 = inner, i0
    if holes:
        verts, ends, tops = [roof_ring], [n], list(range(roof0, roof0 + n))
        for hr in holes:  # courtyard walls (CW ring: faces point into the courtyard) and their top ring
            m = len(hr)
            hb = len(acc.pos)
            for p in hr:
                acc.vert(p[0] - x0, base, -(p[1] - y0), wrgb, wstyle, hcm, 0, w0)
            for p in hr:
                acc.vert(p[0] - x0, base + h, -(p[1] - y0), wrgb, wstyle, hcm, BAND_IN, 255)
            acc.walls(hb, hb + m, m)
            rt = hb + m
            if own_walls:  # the roof keeps its own (tagged colour) ring around the courtyard
                rt = len(acc.pos)
                for p in hr:
                    acc.vert(p[0] - x0, base + h, -(p[1] - y0), rgb, style, hcm, BAND_IN, 255)
            verts.append(np.asarray(hr, float))
            ends.append(ends[-1] + m)
            tops.extend(range(rt, rt + m))
        tri = earcut.triangulate_float64(np.vstack(verts), np.array(ends, np.uint32))
        for t in range(0, len(tri), 3):
            acc.ccw(tops[int(tri[t])], tops[int(tri[t + 1])], tops[int(tri[t + 2])])
        return 0.0
    tri = earcut.triangulate_float64(roof_ring, np.array([n], np.uint32))
    for t in range(0, len(tri), 3):
        acc.ccw(roof0 + int(tri[t]), roof0 + int(tri[t + 1]), roof0 + int(tri[t + 2]))
    if roof is not None and roof.form == "dome":  # on the flat roof, instead of a stairwell box and tank
        ctx = (x0, y0, rgb, (pid << 2) | 1, hcm, roof.kind * br.KIND_STEP)
        return rm.dome(acc, roof_ring, base + h, ctx, rnd)
    if inner is not None and area >= BOX_MIN_AREA and term is None and clutter:
        rooftop(acc, inner, base + h, area, rnd, x0, y0, rgb, style, hcm)
    return 0.0
