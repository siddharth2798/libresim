"""Researched landmarks (docs/BUILDINGS-PLAN.md B5): famous towers, domed buildings, temples, churches and stadiums
built procedurally from a recipe in tools/ref/landmarks_reference.json, on their own OSM footprint.

An entry: name, lat / lon (a point inside the main building), height_m (to the highest point), wall_height_m (the
main roof the domes sit on), max_area_m2 (optional: a bigger footprint is not this building), colours (walls, roof, domes, '#rrggbb'), features [{kind, at, ...}], confidence,
sources. Kinds (building/landmark_mesh.py): dome {d, top}, minaret {h, w}, spire {h, w}, shikhara {h, w},
gopuram {h, w}, bowl {stand_h, depth, roof},
lighthouse {h, w, band: "#rrggbb", bands}, statue {h, w, pedestal_h}, hip {h} (a hipped roof over the footprint, on its walls),
jetty {} (height_m = its deck above the sea, on piles),
fort {wall_h, thick, bastion_d, bastion_h} (needs no height above its walls; keeps the buildings inside it). 'at' places a feature in the footprint's own frame (the minimum
rotated rectangle): "centre", "point" (the researched point), "corners" (four, pulled in by 'inset' of the half
sizes, default 0.85), or [u, v] in half sizes (-1..1, u along the long side). 'from' is "roof" (default for
domes) or "ground" (default for towers); a dome's 'drum' is the height of its cylinder below the dome. A feature's h / top / d is clamped to the footprint and
to height_m. Unknown research values are null in the file and do not reach a recipe (its "model" block holds
the estimates used instead, with their basis).

The footprint that contains the landmark point is built as the recipe (walls in the researched colour, flat
roof at wall_height_m, features on top); the largest one wins when several contain it. One .col volume per
piece. Everything else about the tile is unchanged.

A place OSM draws as an area, not a building (most forts, some lighthouses and statues), carries its own outline: "ring"
[[lon, lat], ...], "size_m" (a circle that wide) or "line" [[lon, lat], ...] with "width_m" (a jetty along a way). It is used when no footprint holds the point; then the landmark stands
beside the ordinary buildings.
"""
import json
from dataclasses import dataclass
from functools import lru_cache
from pathlib import Path

import numpy as np
from shapely.geometry import LineString, Polygon
from shapely.geometry.polygon import orient

import common as c
from building import landmark_mesh as lm
from building import tags as BT

REF = Path(__file__).resolve().parent.parent / "ref" / "landmarks_reference.json"
KINDS = ("dome", "minaret", "spire", "shikhara", "gopuram", "bowl", "lighthouse", "statue", "hip", "fort", "jetty")
OPEN = ("bowl", "fort", "lighthouse", "statue", "jetty")  # these stand alone: no walls or roof on the footprint under them
MAX_H = 320.0


@dataclass
class Landmark:
    name: str
    x: float
    y: float
    height: float
    wall_h: float
    walls: tuple
    roof: tuple
    domes: tuple
    features: list
    max_area: float = float("inf")  # a bigger footprint is not this building (e.g. a station drawn with its sheds)
    ring: np.ndarray = None  # its own outline, CCW world metres, where OSM has no building


def hex_rgb(h, default):
    if not h:
        return default
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def _val(e, key):
    """Researched value, else the model estimate, else None."""
    v = e.get(key)
    return e.get("model", {}).get(key) if v is None else v


def own_ring(e, x, y, fwd):
    """The entry's own outline in world metres (CCW), or None."""
    if e.get("ring"):
        r = np.array([fwd(lon, lat) for lon, lat in e["ring"]])
        r = r[:-1] if np.allclose(r[0], r[-1]) else r
        area2 = np.dot(r[:, 0], np.roll(r[:, 1], -1)) - np.dot(r[:, 1], np.roll(r[:, 0], -1))
        return r if area2 > 0 else r[::-1]
    if e.get("line"):
        p = LineString([fwd(lon, lat) for lon, lat in e["line"]]).buffer(float(e["width_m"]) * 0.5, cap_style="flat", join_style="mitre")
        return np.asarray(orient(p).exterior.coords)[:-1]
    if e.get("size_m"):
        return np.asarray(lm.ring_pts(x, y, float(e["size_m"]) * 0.5, 12))
    return None


def parse(e, fwd):
    x, y = fwd(e["lon"], e["lat"])
    col = {**e.get("model", {}).get("colours", {}), **{k: v for k, v in e.get("colours", {}).items() if v}}
    h = float(_val(e, "height_m"))
    if not 2.0 <= h <= MAX_H:
        raise ValueError(f"{e['name']}: height {h} out of range")
    feats = _val(e, "features") or []
    for f in feats:
        if f["kind"] not in KINDS:
            raise ValueError(f"{e['name']}: unknown feature kind {f['kind']!r}")
    return Landmark(name=e["name"], x=x, y=y, height=h, wall_h=float(_val(e, "wall_height_m") or h),
                    walls=hex_rgb(col.get("walls"), (226, 220, 206)), roof=hex_rgb(col.get("roof"), (150, 146, 140)),
                    domes=hex_rgb(col.get("domes"), (232, 230, 224)), features=feats,
                    max_area=float(_val(e, "max_area_m2") or float("inf")), ring=own_ring(e, x, y, fwd))


@lru_cache(maxsize=1)
def load():
    if not REF.exists():
        return []
    fwd = c.transformer()
    return [parse(e, fwd) for e in json.loads(REF.read_text())["landmarks"]]


def in_tile(x0, y0):
    return [m for m in load() if x0 <= m.x < x0 + c.TILE_SIZE and y0 <= m.y < y0 + c.TILE_SIZE]


def match(landmarks, rings):
    """{footprint index: Landmark}: per landmark, the largest footprint whose ring contains its point and is no bigger
    than the landmark's max_area."""
    from matplotlib.path import Path as MPath
    out = {}
    for m in landmarks:
        best, area = None, 0.0
        for k, r in enumerate(rings):
            if MPath(r).contains_point((m.x, m.y)):
                a = Polygon(r).area
                if area < a <= m.max_area:
                    best, area = k, a
        if best is not None:
            out[best] = m
    return out


def clear(items, landmarks):
    """The footprints without the filled-in ones (not from OSM) that lie inside a landmark's own outline: a stadium or temple
    comes back from the satellite as scattered pieces. A fort keeps the houses inside its walls."""
    from matplotlib.path import Path as MPath
    own = [MPath(m.ring) for m in landmarks if m.ring is not None and not any(f["kind"] == "fort" for f in m.features)]
    return [f for f in items if f.b.id < BT.FILL_ID or not any(p.contains_point(f.c) for p in own)] if own else items


def standalone(landmarks, matched):
    """The landmarks with an outline of their own that no footprint took."""
    return [m for m in landmarks if m.ring is not None and not any(m is q for q in matched.values())]


def own_tiles():
    """File names of the tiles that hold a landmark with an outline of its own (OSM may have no building there)."""
    return {f"{int(m.x // c.TILE_SIZE)}_{int(m.y // c.TILE_SIZE)}.bin" for m in load() if m.ring is not None}


def build_standalone(acc, landmarks, matched, z_at, x0, y0, look):
    """Forts, lighthouses and statues that OSM draws without a building; adds them to `matched` and returns their volumes."""
    col = []
    for m in standalone(landmarks, matched):
        matched[f"own {m.name}"] = m
        base = float(np.min(z_at(m.ring[:, 0], m.ring[:, 1]))) - 0.3
        col += build_all(acc, m, m.ring, x0, y0, base, 4, look, lambda j: 0.5, z_at)
    return col


def frame(ring):
    """(centre, u axis, v axis, half length, half width) of the minimum rotated rectangle; u along the long side."""
    rect = np.asarray(Polygon(ring).minimum_rotated_rectangle.exterior.coords)[:4]
    e1, e2 = rect[1] - rect[0], rect[2] - rect[1]
    if np.hypot(*e2) > np.hypot(*e1):
        e1, e2 = e2, e1
    a, b = np.hypot(*e1) * 0.5, np.hypot(*e2) * 0.5
    return rect.mean(0), e1 / max(2 * a, 1e-9), e2 / max(2 * b, 1e-9), a, b


def places(f, fr, m):
    """World (x, y) points of a feature's 'at'."""
    cen, u, v, a, b = fr
    at = f.get("at", "centre")
    if at == "centre":
        return [cen]
    if at == "point":  # the researched point itself (a tower that is not at the footprint's centre)
        return [np.array([m.x, m.y])]
    if at == "corners":
        k = f.get("inset", 0.85)
        return [cen + su * k * a * u + sv * k * b * v for su, sv in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    return [cen + at[0] * a * u + at[1] * b * v]


def build_all(acc, m, ring, x0, y0, base, pid, look, rnd, z_at=None):
    """The whole landmark into the tile accumulator: walls to wall_height_m in the researched colours (none for a
    stadium bowl) with a flat roof, then the features. Returns its collision volumes."""
    from building import geom as bg
    ring = np.asarray(ring, float)
    col = []
    if not any(f["kind"] in OPEN for f in m.features):
        area = Polygon(ring).area
        bg.add_building(acc, ring, x0, y0, base, m.wall_h, m.roof, pid, rnd, None, area, None, look,
                        clutter=False, roof_rgb=m.roof, wall_rgb=m.walls)
        col.append((ring, base, base + m.wall_h + bg.PARAPET_H))
    top_cm = min(65535, int(round(m.height * 100)))
    em = lm.Emit(acc, x0, y0, pid, (top_cm & ~bg.LOOK_MASK) | (look & bg.LOOK_MASK))
    return col + build(em, m, ring, base, z_at)


def build(em, m, ring, base, z_at=None):
    """Features of landmark m on its footprint (CCW ring, world metres) whose walls stand on base. Returns the
    collision volumes of the features (the walls are built by the caller with add_building)."""
    fr = frame(ring)
    _, u, _, a, b = fr
    ax = float(np.arctan2(u[1], u[0]))
    roof_z, top_z = base + m.wall_h, base + m.height
    col = []
    for f in m.features:
        k = f["kind"]
        if k == "bowl":
            col += lm.bowl(em, ring, base, min(f["stand_h"], m.height), f.get("depth", 0.3 * min(a, b)),
                           m.walls, m.roof, f.get("roof", "none"), m.domes)
            continue
        if k == "fort":
            wh = min(f["wall_h"], m.height)
            col += lm.fort(em, ring, z_at or (lambda x, y: np.full(np.shape(x), base)), wh, f.get("thick", 2.5), f.get("bastion_d", 0.0),
                           min(f.get("bastion_h", wh), m.height), m.walls)
            continue
        if k == "jetty":
            col += lm.jetty(em, ring, m.height, m.roof, m.walls)
            continue
        if k == "hip":
            col += lm.hip(em, fr[0], fr[1], fr[2], a, b, roof_z, min(f["h"], top_z - roof_z), m.roof)
            continue
        for p in places(f, fr, m):
            on_roof = f.get("from", "roof" if k == "dome" else "ground") == "roof"
            z0 = roof_z if on_roof else base
            w = min(f.get("w", 0.2 * min(a, b)), 2.0 * min(a, b))
            h = min(f.get("h", m.height - (z0 - base)), top_z - z0)
            if h <= 0.5:
                continue
            if k == "dome":
                d = min(f["d"], 2.0 * min(a, b))
                col += lm.dome(em, p[0], p[1], z0, d, min(base + f.get("top", m.height), top_z), m.domes,
                               drum=f.get("drum"))
            elif k == "minaret":
                col += lm.minaret(em, p[0], p[1], z0, h, w, m.walls)
            elif k == "spire":
                col += lm.spire(em, p[0], p[1], z0, h, w, m.walls, m.roof, ax=ax, top_share=f.get("top_share", 0.25))
            elif k == "shikhara":
                col += lm.shikhara(em, p[0], p[1], z0, h, w, m.domes)
            elif k == "gopuram":
                col += lm.gopuram(em, p[0], p[1], z0, h, w, m.walls, ax=ax)
            elif k == "lighthouse":
                col += lm.lighthouse(em, p[0], p[1], z0, h, f.get("w", 2.0 * min(a, b)), m.walls, hex_rgb(f.get("band"), None),
                                     int(f.get("bands", 0)), m.domes)
            elif k == "statue":
                col += lm.statue(em, p[0], p[1], z0, h, f.get("w", 0.22 * h), m.walls, m.roof, f.get("pedestal_h", 0.0))
    return col
