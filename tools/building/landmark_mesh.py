"""Mesh pieces for researched landmarks (docs/BUILDINGS-PLAN.md B5; recipes in building/landmarks.py).

All pieces are built procedurally from a few numbers (no hand-made models) into the BLD4 base mesh, as plain
painted surfaces in band BAND_STRUCT (structure_mesh.Emit: the shader draws CUSTOM0.rgb, no windows).
Positions are world metres (x east, y north), heights metres above sea level.
  dome         drum, onion-free round dome and a finial (domes of stations, mosques, basilicas, pagodas)
  minaret      slender shaft, balcony, upper shaft and a small dome cap
  spire        square shaft and a pyramid top (clock towers, belfries, church spires), aligned to the footprint
  shikhara     curved North Indian temple tower with a kalash finial
  gopuram      stepped, tapering South Indian gate tower (rectangular, aligned to the footprint)
  lighthouse   tapered round tower with painted bands, a gallery and a lantern room
  statue       a standing robed figure on a stepped pedestal (Statue of Unity)
  hip          a hipped roof with a short ridge over the whole footprint (Kerala temples and palaces)
  fort         curtain walls with a wall walk along the outline and round bastions at its corners; the inside stays open
  jetty        a boat jetty: a flat concrete deck over its outline at a height above the sea, on rows of piles
  bowl         stadium: outer wall, raked stands from the pitch edge up to the rim, optional roof ring
Every piece returns its collision volume [(ring (n, 2), z bottom, z top)].
"""
import math

import numpy as np

from building.structure_mesh import Emit, BAND_STRUCT, slab  # noqa: F401  (re-exported for the tests)


def ring_pts(cx, cy, r, n, phase=0.0, ax=0.0):
    """n points on a circle (n = 4: a square of half-width r aligned to the axis angle ax)."""
    if n == 4:
        r, phase = r * math.sqrt(2.0), ax + math.pi / 4
    return [(cx + r * math.cos(phase + 2 * math.pi * k / n), cy + r * math.sin(phase + 2 * math.pi * k / n))
            for k in range(n)]


def lathe(em, cx, cy, prof, base, n, rgb, ax=0.0, apex=None):
    """Rings along prof [(radius, height above base)], walls between them (outward), closed by a fan to apex
    (default the centre of the last ring)."""
    acc = em.acc
    prev = None
    for j, (r, z) in enumerate(prof):
        lo = len(acc.pos)
        for x, y in ring_pts(cx, cy, max(r, 0.02), n, ax=ax):
            em.v(x, y, base + z, rgb, ground=j == 0 and z <= 0.0)
        if prev is not None:
            acc.walls(prev, lo, n)
        prev = lo
    top = em.v(cx, cy, base + (prof[-1][1] if apex is None else apex), rgb)
    for k in range(n):
        acc.ccw(prev + k, prev + (k + 1) % n, top)


def foot(cx, cy, r, z0, z1):
    return [(np.asarray(ring_pts(cx, cy, r, 8)), z0, z1)]


def dome(em, cx, cy, z0, d, top, rgb, drum=None, finial_rgb=(214, 178, 72)):
    """A drum then a dome of diameter d whose finial tip is at absolute height top. The dome rises at most a
    hemisphere (r); height beyond that goes into the finial, which becomes a spire (a stupa's pinnacle, a cross)."""
    r = d * 0.5
    fin = min(max(0.12 * d, 0.8), 4.0)
    drum = r * 0.45 if drum is None else drum
    hd = min(max(top - z0 - fin - drum, r * 0.5), r)  # dome rise above the drum, never taller than a hemisphere
    fin = max(top - z0 - drum - hd, fin)
    prof = [(r * 1.04, 0.0), (r * 1.04, drum * 0.92), (r, drum)]
    prof += [(r * math.cos(a), drum + hd * math.sin(a)) for a in (0.35, 0.7, 1.0, 1.25, 1.45)]
    n = 16 if d >= 6.0 else 10
    lathe(em, cx, cy, prof, z0, n, rgb, apex=drum + hd)
    lathe(em, cx, cy, [(fin * 0.18, drum + hd - 0.05), (fin * 0.1, drum + hd + fin * 0.6)], z0, 6, finial_rgb,
          apex=drum + hd + fin)
    return foot(cx, cy, r, z0, z0 + drum + hd + fin)


def minaret(em, cx, cy, z0, h, w, rgb, cap_rgb=None):
    """A minaret of width w from z0 to the tip at z0 + h."""
    r = w * 0.5
    cap = min(max(1.4 * w, 1.5), 0.2 * h)
    hb = 0.7 * (h - cap)
    prof = [(r, 0.0), (r, hb), (r * 1.6, hb + 0.2), (r * 1.6, hb + 1.0), (r * 0.8, hb + 1.1), (r * 0.8, h - cap)]
    prof += [(r * 0.8 * math.cos(a), h - cap + cap * 0.75 * math.sin(a)) for a in (0.6, 1.1, 1.45)]
    lathe(em, cx, cy, prof, z0, 8, rgb, apex=h)
    return foot(cx, cy, r * 1.6, z0, z0 + h)


def spire(em, cx, cy, z0, h, w, rgb, roof_rgb, ax=0.0, top_share=0.25):
    """A square tower (half-width w / 2, aligned to ax) with a pyramid roof: its tip at z0 + h."""
    r = w * 0.5
    hs = h * (1.0 - top_share)
    lathe(em, cx, cy, [(r, 0.0), (r, hs - 0.6), (r * 1.12, hs - 0.5), (r * 1.12, hs)], z0, 4, rgb, ax=ax)
    lathe(em, cx, cy, [(r * 1.05, hs), (r * 0.08, h - 0.2)], z0, 4, roof_rgb, ax=ax, apex=h)
    return [(np.asarray(ring_pts(cx, cy, r * 1.12, 4, ax=ax)), z0, z0 + h)]


def shikhara(em, cx, cy, z0, h, w, rgb, kalash_rgb=(214, 178, 72)):
    """A curved temple tower of base width w, its kalash tip at z0 + h."""
    r = w * 0.5
    k = min(max(0.06 * h, 0.8), 3.0)
    hh = h - k
    prof = [(r, 0.0), (r, 0.18 * hh), (r * 0.92, 0.4 * hh), (r * 0.78, 0.6 * hh), (r * 0.56, 0.8 * hh),
            (r * 0.3, 0.94 * hh), (r * 0.12, hh)]
    lathe(em, cx, cy, prof, z0, 8, rgb)
    lathe(em, cx, cy, [(r * 0.14, hh), (k * 0.35, hh + k * 0.45), (k * 0.1, hh + k * 0.8)], z0, 6, kalash_rgb,
          apex=h)
    return foot(cx, cy, r, z0, z0 + h)


def gopuram(em, cx, cy, z0, h, w, rgb, ax=0.0, tiers=6, top_rgb=(196, 150, 70)):
    """A stepped gate tower: square tiers of base half-width w / 2 shrinking to 30 %, a barrel crest to z0 + h."""
    r = w * 0.5
    crest = 0.1 * h
    prof = []
    for t in range(tiers):
        f = 1.0 - 0.7 * t / tiers
        z = (h - crest) * t / tiers
        prof += [(r * f, z), (r * f, z + (h - crest) / tiers * 0.8)]
    lathe(em, cx, cy, prof, z0, 4, rgb, ax=ax)
    lathe(em, cx, cy, [(r * 0.3, h - crest), (r * 0.08, h - 0.1)], z0, 4, top_rgb, ax=ax, apex=h)
    return [(np.asarray(ring_pts(cx, cy, r, 4, ax=ax)), z0, z0 + h)]


def scaled(ring, c, s):
    return c + (ring - c) * s


def bowl(em, ring, z0, stand_h, depth, rgb, seat_rgb, roof="none", roof_rgb=(232, 232, 228)):
    """A stadium on a CCW outline: outer wall to the rim, stands raked from the pitch edge (2.5 m) up to the
    rim, an inner pitch wall, and a roof ring over the upper stands ('partial' half way, 'full' to the edge)."""
    acc = em.acc
    ring = np.asarray(ring, float)
    c = ring.mean(0)
    size = math.sqrt(abs(0.5 * float(np.dot(ring[:, 0], np.roll(ring[:, 1], -1))
                                     - np.dot(ring[:, 1], np.roll(ring[:, 0], -1)))))
    s_in = max(1.0 - depth / max(size * 0.5, depth * 1.5), 0.35)
    inner = scaled(ring, c, s_in)
    n = len(ring)
    rim, edge = z0 + stand_h, z0 + 2.5
    lo = len(acc.pos)
    for zz, pts, g in ((z0, ring, True), (rim, ring, False)):
        for x, y in pts:
            em.v(x, y, zz, rgb, ground=g)
    acc.walls(lo, lo + n, n)  # outer wall, facing out
    top = len(acc.pos)
    for x, y in ring:
        em.v(x, y, rim, seat_rgb)
    seat = len(acc.pos)
    for x, y in inner:
        em.v(x, y, edge, seat_rgb)
    acc.walls(top, seat, n)  # raked stands: rim down to the pitch edge, facing up and in
    pw = len(acc.pos)
    for zz, g in ((edge, False), (z0, True)):
        for x, y in inner:
            em.v(x, y, zz, rgb, ground=g)
    acc.walls(pw, pw + n, n)  # pitch wall, facing the pitch
    if roof != "none":
        reach = 0.5 if roof == "partial" else 0.95
        r_in = scaled(ring, c, 1.0 - (1.0 - s_in) * reach)
        zr = rim + max(3.0, 0.15 * stand_h)
        a = len(acc.pos)
        for pts in (ring, r_in):
            for x, y in pts:
                em.v(x, y, zr, roof_rgb)
        acc.walls(a + n, a, n)  # top face, facing up
        b = len(acc.pos)
        for pts in (ring, r_in):
            for x, y in pts:
                em.v(x, y, zr - 0.8, roof_rgb)
        acc.walls(b, b + n, n)  # underside, facing down
    return [(ring, z0, rim + (max(3.0, 0.15 * stand_h) if roof != "none" else 0.0))]


def lighthouse(em, cx, cy, z0, h, w, rgb, band_rgb=None, bands=0, top_rgb=(200, 60, 45)):
    """A round tower of base width w tapering to 60 %, `bands` painted bands, gallery and lantern; tip at z0 + h."""
    r, lantern = w * 0.5, min(max(0.14 * h, 2.5), 6.0)
    hs = h - lantern
    n = max(2 * bands + 1, 1) if bands and band_rgb else 1
    at = lambda z: r * (1.0 - 0.4 * z / hs)
    for k in range(n):
        lo, hi = hs * k / n, hs * (k + 1) / n
        lathe(em, cx, cy, [(at(lo), lo), (at(hi), hi)], z0, 12, band_rgb if k % 2 else rgb)
    g = at(hs) * 1.45
    lathe(em, cx, cy, [(g, hs - 0.3), (g, hs + 0.9)], z0, 12, rgb)
    lathe(em, cx, cy, [(g * 0.6, hs + 0.9), (g * 0.6, h - lantern * 0.35), (g * 0.35, h - lantern * 0.12)], z0, 10, top_rgb, apex=h)
    return foot(cx, cy, max(r, g), z0, z0 + h)


def statue(em, cx, cy, z0, h, w, rgb, base_rgb, pedestal_h=0.0):
    """A standing figure in a long robe: feet, robe, shoulders, neck and head as one turned shape of width w, on a stepped
    pedestal; the top of the head at z0 + h."""
    if pedestal_h > 0.5:
        lathe(em, cx, cy, [(w * 1.1, 0.0), (w * 1.1, pedestal_h * 0.3), (w * 0.85, pedestal_h * 0.32), (w * 0.8, pedestal_h)], z0, 8, base_rgb)
    f, r = h - pedestal_h, w * 0.5
    prof = [(0.62, 0.0), (0.66, 0.05), (0.72, 0.3), (0.80, 0.55), (1.0, 0.76), (0.94, 0.81), (0.40, 0.845), (0.32, 0.865),
            (0.44, 0.90), (0.46, 0.94), (0.34, 0.98)]
    lathe(em, cx, cy, [(r * a, pedestal_h + f * z) for a, z in prof], z0, 12, rgb, apex=h)
    return foot(cx, cy, w * 1.1 if pedestal_h > 0.5 else r, z0, z0 + h)


def hip(em, cen, u, v, a, b, z0, h, rgb, over=1.06):
    """A hipped roof on the rectangle (half sizes a >= b along u, v) with its eaves at z0 and its ridge at z0 + h."""
    a, b = a * over, b * over
    ridge = max(a - b, 0.02 * a)
    eaves = [cen + sa * a * u + sb * b * v for sa, sb in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    tops = [cen + s * ridge * u for s in (-1, 1)]
    for face in ((eaves[0], eaves[1], tops[1], tops[0]), (eaves[1], eaves[2], tops[1]), (eaves[2], eaves[3], tops[0], tops[1]),
                 (eaves[3], eaves[0], tops[0])):
        i = [em.v(p[0], p[1], z0 + (h if any(p is t for t in tops) else 0.0), rgb) for p in face]
        for k in range(1, len(i) - 1):
            em.acc.ccw(i[0], i[k], i[k + 1])
    return [(np.asarray(eaves), z0, z0 + h * 0.6)]


def fort(em, ring, z_at, wall_h, thick, bastion_d, bastion_h, rgb, corner_deg=28.0):
    """Curtain walls `thick` wide along a CCW outline, each piece standing on its own ground, and a round bastion at every
    corner turning more than corner_deg (at most one per 1.5 diameters)."""
    acc, ring, col = em.acc, np.asarray(ring, float), []
    n, last = len(ring), None
    for k in range(n):
        p, q = ring[k], ring[(k + 1) % n]
        d = float(np.hypot(*(q - p)))
        if d < 0.5:
            continue
        t = (q - p) / d
        inn = np.array([-t[1], t[0]]) * thick
        parts = max(1, math.ceil(d / 20.0))  # short pieces: a long wall steps down a slope
        for j in range(parts):
            s0, s1 = p + t * d * j / parts, p + t * d * (j + 1) / parts
            quad = np.array([s0, s1, s1 + inn, s0 + inn])
            zs = z_at(quad[:, 0], quad[:, 1])
            lo, hi = float(np.min(zs)) - 0.5, float(np.max(zs)) + wall_h
            i0 = len(acc.pos)
            for z, g in ((lo, True), (hi, False)):
                for x, y in quad:
                    em.v(x, y, z, rgb, ground=g)
            acc.walls(i0, i0 + 4, 4)
            acc.ccw(i0 + 4, i0 + 5, i0 + 6)
            acc.ccw(i0 + 4, i0 + 6, i0 + 7)
            col.append((quad, lo, hi))
        o = p - ring[k - 1]
        turn = abs(math.degrees(math.atan2(o[0] * t[1] - o[1] * t[0], o[0] * t[0] + o[1] * t[1])))
        if bastion_d > 0.5 and turn > corner_deg and (last is None or np.hypot(*(p - last)) > 1.5 * bastion_d):
            z = float(np.min(z_at(p[:1], p[1:2]))) - 0.5
            r = bastion_d * 0.5
            lathe(em, p[0], p[1], [(r * 1.08, 0.0), (r, bastion_h * 0.9), (r * 1.06, bastion_h * 0.92), (r * 1.06, bastion_h + 0.5)], z, 12, rgb)
            col += foot(p[0], p[1], r, z, z + bastion_h + 0.5)
            last = p
    return col


JETTY_DECK_M, JETTY_PILE_M, JETTY_STEP_M, SEABED_M = 0.6, 0.5, 12.0, -4.0


def jetty(em, ring, top, rgb, side_rgb):
    """A deck of JETTY_DECK_M over a CCW outline with its top at `top` m above the sea (not above the ground: the shore end
    runs into the beach), and square piles down to the seabed about every JETTY_STEP_M along the edge."""
    ring, lo = np.asarray(ring, float), top - JETTY_DECK_M
    slab(em, ring.tolist(), lo, top, side_rgb, rgb, side_rgb)
    h = JETTY_PILE_M * 0.5
    for p, q in zip(ring, np.roll(ring, -1, axis=0)):
        d = float(np.hypot(*(q - p)))
        inn = np.array([p[1] - q[1], q[0] - p[0]]) / max(d, 1e-9) * (h + 0.3)  # under the deck, not at its edge
        for j in range(int(d // JETTY_STEP_M)):
            x, y = p + (q - p) * (j + 0.5) / (d // JETTY_STEP_M) + inn
            i0 = len(em.acc.pos)
            for z in (SEABED_M, lo):
                for px, py in ((x - h, y - h), (x + h, y - h), (x + h, y + h), (x - h, y + h)):
                    em.v(px, py, z, side_rgb)
            em.acc.walls(i0, i0 + 4, 4)
    return [(ring, lo, top)]
