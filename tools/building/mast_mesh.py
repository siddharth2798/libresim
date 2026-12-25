"""Meshes of the thin AIP obstacles (building/aip_tops.py): masts and antennas, high-voltage pylons, light and electric
poles, in the building tiles with the plain painted band of building/structure_mesh.py (no windows, no new draw calls).

  mast   a tapered six-sided tube; banded orange and white when `banded` (seven bands, or 30 m ones on a tall mast, dark
         at both ends: A14 6.2.3, docs/knowledge/airports/obstacle_marking_lighting.md), else galvanised grey
  pylon  four legs, a cross-braced lower part and three cross arms at right angles to `azimuth` (the line's direction)
  pole   a thin four-sided tube
The AIP gives a position and a top only: every width here is a typical one, not data.
"""
import math
from dataclasses import dataclass

import numpy as np

from building import structure_mesh as sm

ORANGE, WHITE = (206, 78, 30), (232, 232, 228)
GREY, POLE_GREY = (150, 154, 158), (128, 130, 130)
BAND_MAX = 30.0


@dataclass
class Thin:
    kind: str  # mast | pylon | pole
    x: float
    y: float
    z0: float  # foot (ground or roof), m AMSL
    z1: float  # top, m AMSL
    banded: bool = False
    azimuth: float = 0.0  # rad, mathematical (from +east, counter-clockwise): the power line's direction


def bands(h):
    """Number of colour bands of a mast h metres high: 1/7 of it, or 30 m; an odd number, so both ends are orange."""
    n = 7 if h <= 7 * BAND_MAX else math.ceil(h / BAND_MAX)
    return n if n % 2 else n + 1


def mast_radius(h):
    return min(max(0.015 * h, 0.2), 1.2)


def _bar(em, p, q, w, rgb):
    """A square bar of width w from p to q (world x, y, z), four sides."""
    p, q = np.asarray(p, float), np.asarray(q, float)
    d = (q - p) / np.linalg.norm(q - p)
    u = np.cross((0.0, 0.0, 1.0) if abs(d[2]) < 0.9 else (1.0, 0.0, 0.0), d)
    u /= np.linalg.norm(u)
    v = np.cross(d, u)  # u x v = d: the ring is counter-clockwise seen from q
    lo = len(em.acc.pos)
    for end in (p, q):
        for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
            em.v(*(end + (u * a + v * b) * w * 0.5), rgb)
    em.acc.walls(lo, lo + 4, 4)


def _square(cx, cy, half, az):
    c, s = math.cos(az) * half, math.sin(az) * half
    return [(cx + c - s, cy + s + c), (cx - c - s, cy - s + c), (cx - c + s, cy - s - c), (cx + c + s, cy + s - c)]


def _pylon(em, t, h):
    foot, waist = _square(t.x, t.y, 0.08 * h, t.azimuth), _square(t.x, t.y, 0.022 * h, t.azimuth)
    top = _square(t.x, t.y, 0.008 * h, t.azimuth)
    zw = t.z0 + 0.62 * h
    w = max(0.007 * h, 0.18)
    for k in range(4):
        n = (k + 1) % 4
        _bar(em, (*foot[k], t.z0), (*waist[k], zw), w, GREY)
        _bar(em, (*waist[k], zw), (*top[k], t.z1), w, GREY)
        _bar(em, (*foot[k], t.z0), (*waist[n], zw), w * 0.6, GREY)
        _bar(em, (*foot[n], t.z0), (*waist[k], zw), w * 0.6, GREY)
    ax, ay = -math.sin(t.azimuth), math.cos(t.azimuth)
    for f, reach in ((0.66, 0.13), (0.79, 0.15), (0.91, 0.12)):
        r, z = reach * h, t.z0 + f * h
        _bar(em, (t.x - ax * r, t.y - ay * r, z), (t.x + ax * r, t.y + ay * r, z), w * 1.2, GREY)


def build(acc, t, x0, y0):
    """Mesh one Thin into acc; returns its collision volumes [(ring ndarray, z bottom, z top)]."""
    h = t.z1 - t.z0
    if h < 1.0:
        return []
    em = sm.Emit(acc, x0, y0, int(sm.unit(int(t.x * 10) ^ int(t.y * 10), 7) * 64),
                 (min(65535, int(round(h * 100))) & ~63) & 0xFFFF)
    if t.kind == "pylon":
        _pylon(em, t, h)
        return [(np.asarray(sm.circle(t.x, t.y, 0.05 * h, 4)), t.z0, t.z1)]
    if t.kind == "pole":
        sm.lathe(em, t.x, t.y, [(0.14, 0.0), (0.08, h)], t.z0, 4, POLE_GREY, POLE_GREY)
        return [(np.asarray(sm.circle(t.x, t.y, 0.2, 4)), t.z0, t.z1)]
    r = mast_radius(h)
    n = bands(h) if t.banded else 1
    for k in range(n):
        lo, hi = k / n, (k + 1) / n
        rgb = GREY if not t.banded else WHITE if k % 2 else ORANGE
        sm.lathe(em, t.x, t.y, [(r * (1 - 0.6 * lo), lo * h), (r * (1 - 0.6 * hi), hi * h)], t.z0, 6, rgb, rgb, k == 0)
    return [(np.asarray(sm.circle(t.x, t.y, max(r, 0.3), 6)), t.z0, t.z1)]
