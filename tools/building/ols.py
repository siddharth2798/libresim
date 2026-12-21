"""Obstacle limitation surfaces (ICAO Annex 14 Chapter 4, old Table 4-1, docs/knowledge/airports/obstacle_surfaces.md)
of the runways in runways.json (tools/09_runways.py), used to cap the heights the class rules invent for untagged
buildings (building/classes.py): a generated block may not stand through a runway's approach or transitional surface
(A14 4.2; FINDINGS_visual.md V10). Tagged heights (height, building:levels) are real and are left alone.

Per runway of an ICAO airport (not IN-xxxx strips), by length: 1200 m and up = code 3-4 instrument (non-precision and
CAT I share the numbers): strip 140 m each side and 60 m past the ends, approach from 60 m before the landing threshold,
inner edge 280 m, 15 % divergence, 3000 m at 2 % then 3600 m at 2.5 %, transitional 14.3 %; shorter = code 2
non-instrument: strip 40 m, inner edge 80 m, 10 %, 2500 m at 4 %, transitional 20 %. The transitional surface rises from
the strip edge (on the runway's height abeam) and from the approach surface's sides, up to the inner horizontal surface
45 m above the runway; the inner horizontal surface itself is not applied (it would flatten the cities round Mumbai and
Pune, whose real towers stand through it with NOCs; india_height_rules.md)."""
import json
import math

import numpy as np

INNER_H = 45.0
_CACHE = {}


def _params(length):
    if length >= 1200.0:
        return {"strip": 140.0, "ext": 60.0, "app0": 140.0, "div": 0.15, "sections": [(3000.0, 0.02), (3600.0, 0.025)],
                "trans": 1.0 / 7.0}
    return {"strip": 40.0, "ext": 60.0, "app0": 40.0, "div": 0.10, "sections": [(2500.0, 0.04)], "trans": 0.2}


def load(path):
    """Runway records [{a, b, u, n, len, ha, hb, thr: [m, m], p (params)}] of runways.json at path ([] when absent)."""
    if not path.exists():
        return []
    out = []
    for r in json.loads(path.read_text())["runways"]:
        if str(r["airport"]).startswith("IN-"):
            continue
        e0, e1 = r["ends"]
        a, b = np.array([e0["x"], e0["y"]], float), np.array([e1["x"], e1["y"]], float)
        L = float(np.linalg.norm(b - a))
        if L < 1.0:
            continue
        u = (b - a) / L
        out.append({"airport": r["airport"], "a": a, "b": b, "u": u, "n": np.array([-u[1], u[0]]), "len": L, "ha": float(e0.get("h", 0.0)),
                    "hb": float(e1.get("h", 0.0)), "thr": [float(e0.get("thr", 0.0)), float(e1.get("thr", 0.0))],
                    "p": _params(L)})
    return out


def cached(path):
    """load(path), once per process (10_buildings.py's workers)."""
    if path not in _CACHE:
        _CACHE[path] = load(path)
    return _CACHE[path]


def reach(rw):
    """Metres around the runway segment beyond which none of its capped surfaces lies."""
    p = rw["p"]
    total = sum(s[0] for s in p["sections"])
    return 60.0 + total + p["app0"] + p["div"] * total


def _approach(rw, i, along_out, across):
    """Approach surface height of end i at along_out m out from its threshold (before it: negative), or None outside it."""
    p = rw["p"]
    d = along_out - 60.0  # the surface starts 60 m before the threshold
    if d < 0.0:
        return None
    half = p["app0"] + p["div"] * d
    h0 = rw["ha"] if i == 0 else rw["hb"]
    z, rest = h0, d
    for length, slope in p["sections"]:
        step = min(rest, length)
        z += step * slope
        rest -= step
        if rest <= 0.0:
            break
    if rest > 0.0:
        return None  # past the capped sections
    return z, half


def limit(rw, x, y):
    """Lowest approach / transitional surface height (m AMSL) of runway rw over (x, y), or None where neither lies."""
    p = rw["p"]
    rel = np.array([x, y]) - rw["a"]
    along = float(rel @ rw["u"])
    across = abs(float(rel @ rw["n"]))
    top = max(rw["ha"], rw["hb"]) + INNER_H
    best = None
    if -p["ext"] <= along <= rw["len"] + p["ext"]:  # beside the strip
        hc = rw["ha"] + (rw["hb"] - rw["ha"]) * min(max(along / rw["len"], 0.0), 1.0)
        if across >= p["strip"]:
            z = hc + p["trans"] * (across - p["strip"])
            if z <= top:
                best = z
    for i in (0, 1):
        out = rw["thr"][0] - along if i == 0 else along - (rw["len"] - rw["thr"][1])  # m out from threshold i
        app = _approach(rw, i, out, across)
        if app is None:
            continue
        z, half = app
        if across > half:
            z += p["trans"] * (across - half)
            if z > top:
                continue
        best = z if best is None else min(best, z)
    return best


def tile_runways(runways, x0, y0, size):
    """The runways whose surfaces can reach the tile [x0, x0 + size] x [y0, y0 + size]."""
    cx, cy, half = x0 + size * 0.5, y0 + size * 0.5, size * 0.70711
    out = []
    for rw in runways:
        ab = rw["b"] - rw["a"]
        t = min(max(((cx - rw["a"][0]) * ab[0] + (cy - rw["a"][1]) * ab[1]) / (ab @ ab), 0.0), 1.0)
        q = rw["a"] + ab * t
        if math.hypot(cx - q[0], cy - q[1]) < reach(rw) + half:
            out.append(rw)
    return out


def ring_limit(runways, ring):
    """Lowest surface height over any vertex of ring (N x 2) among runways, or None."""
    best = None
    for rw in runways:
        for x, y in ring:
            z = limit(rw, float(x), float(y))
            if z is not None and (best is None or z < best):
                best = z
    return best


def cap(h, base, lim, margin=2.0, floor_h=3.0):
    """A generated wall height h on ground base (m AMSL) under the surface lim (None: no cap): at most lim - base -
    margin (roof and parapet), never below one storey."""
    if lim is None:
        return h
    return max(min(h, lim - base - margin), floor_h) if base + h + margin > lim else h
