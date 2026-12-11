"""Pitched roof meshes on a wall top (docs/BUILDINGS-PLAN.md B2; forms chosen by building_roofs.choose()).

build_quad(acc, roof, q, top, y_e, ctx, rnd) builds a roof over a convex CCW quad q (world x/y) whose wall-top
vertices are acc indices top[0..3] at height y_e, and returns the rise above y_e. dome(acc, ring, y, ctx, rnd)
adds a dome on a flat roof. ctx = (x0, y0, rgb, style, hcm, band): tile origin and the vertex attributes.
Roof slopes are two-sided (the eave underside is closed); gable, skillion, barrel and saw-tooth ends are wall
triangles (outward winding, as building_geom.Acc.walls). Vertex cost per building: hip / gable 6, pyramid 5,
skillion 4, barrel 14, saw-tooth 4n + 2, dome 49.
"""
import math

import numpy as np

from building import roofs as br

TILE_CAP, SHEET_CAP, SPIRE_CAP = 4.5, 3.0, 12.0


def _v(acc, p, y, ctx):
    x0, y0, rgb, style, hcm, band = ctx
    return acc.vert(p[0] - x0, y, -(p[1] - y0), rgb, style, hcm, band, 255)


def _tri2(acc, a, b, c):
    """A two-sided roof triangle (CCW from above, plus its underside)."""
    acc.ccw(a, b, c)
    acc.idx.extend((a, b, c))


def _quad2(acc, a, b, c, d):
    _tri2(acc, a, b, c)
    _tri2(acc, a, c, d)


def _end_fan(acc, A, B, tops):
    """Wall under a roof end: bottom edge A -> B (CCW along the footprint), tops ordered from above A to above B."""
    for j in range(len(tops) - 1):
        acc.idx.extend((A, tops[j], tops[j + 1]))
    acc.idx.extend((A, tops[-1], B))


def _cap(kind, form):
    return SPIRE_CAP if kind == br.KIND_DOME else TILE_CAP if kind == br.KIND_TILE else SHEET_CAP


def build_quad(acc, roof, q, top, y_e, ctx, rnd):
    form = "hipped" if roof.form == "half-hipped" else roof.form
    q, k = br.long_first(np.asarray(q, float))
    T = [top[(i + k) % 4] for i in range(4)]
    eave = 0.0 if form == "sawtooth" else 0.3 + 0.3 * rnd(34)
    Q = br.outset(q, eave) if eave > 0 else q
    half = float(np.hypot(*(Q[2] - Q[1]))) / 2.0  # half the short span
    slope = br.pitch(roof.kind, form, rnd)
    cap = _cap(roof.kind, form)
    if form == "skillion":
        rise = min(2 * half * slope, cap)
        E = [_v(acc, Q[0], y_e, ctx), _v(acc, Q[1], y_e, ctx), _v(acc, Q[2], y_e + rise, ctx), _v(acc, Q[3], y_e + rise, ctx)]
        _quad2(acc, *E)
        acc.idx.extend((T[2], E[2], T[3], T[3], E[2], E[3]))  # high wall on edge 2-3
        _end_fan(acc, T[1], T[2], [E[1], E[2]])
        _end_fan(acc, T[3], T[0], [E[3], E[0]])
        return rise
    if form == "round":
        rise = min(half * 0.7, cap)
        L, R = [], []
        for j in range(7):
            th = math.pi * j / 6
            f, y = (1 - math.cos(th)) / 2, y_e + rise * math.sin(th)
            L.append(_v(acc, Q[0] + f * (Q[3] - Q[0]), y, ctx))
            R.append(_v(acc, Q[1] + f * (Q[2] - Q[1]), y, ctx))
        for j in range(6):
            _quad2(acc, L[j], R[j], R[j + 1], L[j + 1])
        _end_fan(acc, T[1], T[2], R)
        _end_fan(acc, T[3], T[0], L[::-1])
        return rise
    if form == "sawtooth":
        n = max(2, int(round(np.hypot(*(q[1] - q[0])) / 8.0)))
        rise = min(2.5 + 1.0 * rnd(35), cap)  # tooth height
        lo0 = [_v(acc, q[0] + (i / n) * (q[1] - q[0]), y_e, ctx) for i in range(n + 1)]
        lo3 = [_v(acc, q[3] + (i / n) * (q[2] - q[3]), y_e, ctx) for i in range(n + 1)]
        for i in range(n):
            s = (i + 1) / n
            h0 = _v(acc, q[0] + s * (q[1] - q[0]), y_e + rise, ctx)
            h3 = _v(acc, q[3] + s * (q[2] - q[3]), y_e + rise, ctx)
            _quad2(acc, lo0[i], h0, h3, lo3[i])  # slope rising towards s
            _quad2(acc, lo0[i + 1], lo3[i + 1], h3, h0)  # north-light glazing (vertical)
            acc.idx.extend((lo0[i], h0, lo0[i + 1]))  # side walls under the tooth
            acc.idx.extend((lo3[i + 1], h3, lo3[i]))
        return rise
    rise = min(half * slope, cap)
    E = [_v(acc, p, y_e, ctx) for p in Q]
    if form == "pyramidal":
        a = _v(acc, Q.mean(0), y_e + rise, ctx)
        for i in range(4):
            _tri2(acc, E[i], E[(i + 1) % 4], a)
        return rise
    m12, m30 = (Q[1] + Q[2]) / 2, (Q[3] + Q[0]) / 2
    t = 0.0 if form == "gabled" else (0.08 if roof.form == "half-hipped" else 0.12 + 0.3 * rnd(12))
    r1 = _v(acc, m12 + (m30 - m12) * t, y_e + rise, ctx)
    r0 = _v(acc, m30 + (m12 - m30) * t, y_e + rise, ctx)
    _quad2(acc, E[0], E[1], r1, r0)
    _quad2(acc, E[2], E[3], r0, r1)
    if form == "gabled":
        _end_fan(acc, T[1], T[2], [E[1], r1, E[2]])
        _end_fan(acc, T[3], T[0], [E[3], r0, E[0]])
    else:
        _tri2(acc, E[1], E[2], r1)
        _tri2(acc, E[3], E[0], r0)
    return rise


def dome(acc, ring, y, ctx, rnd):
    """A dome on a flat roof, centred on the footprint's vertex mean; returns its height (0 when it does not fit)."""
    c = ring.mean(0)
    e = np.roll(ring, -1, 0) - ring
    L = np.hypot(e[:, 0], e[:, 1])
    d = np.abs(e[:, 0] * (c[1] - ring[:, 1]) - e[:, 1] * (c[0] - ring[:, 0])) / np.maximum(L, 1e-9)
    r = min(float(d.min()) * 0.75, 12.0)
    if r < 1.2:
        return 0.0
    hgt = r * (1.0 + 0.3 * rnd(36))
    rings = []
    for j in range(4):
        a = math.pi / 2 * j / 4
        rr, yy = r * math.cos(a), y + hgt * math.sin(a)
        rings.append([_v(acc, c + rr * np.array([math.cos(2 * math.pi * i / 12), math.sin(2 * math.pi * i / 12)]), yy, ctx)
                      for i in range(12)])
    top = _v(acc, c, y + hgt, ctx)
    for j in range(3):
        for i in range(12):
            i2 = (i + 1) % 12
            acc.ccw(rings[j][i], rings[j][i2], rings[j + 1][i2])
            acc.ccw(rings[j][i], rings[j + 1][i2], rings[j + 1][i])
    for i in range(12):
        acc.ccw(rings[3][i], rings[3][(i + 1) % 12], top)
    return hgt
