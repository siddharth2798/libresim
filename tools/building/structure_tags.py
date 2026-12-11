"""Tagged structures (buildings plan B3b): chimneys, storage tanks, silos, cooling towers, water towers and
roof-only canopies (fuel station canopies are `building=roof`). Written by 04_osm_extract.py, read by
10_buildings.py (meshes in building/structure_mesh.py).

data/processed/osm/structures/<tx>_<ty>.bin: b"STR1", then per structure, little-endian:
    q   OSM id (node or area, stable, used for hashing)
    B   kind (KINDS)
    f   height (m, `height`; NaN if untagged)
    f   diameter (m, `diameter`; NaN if untagged)
    f   x, f y   centre, world metres (node position or footprint vertex mean)
    H   n, then n * (f x, f y): the open outer ring (n = 0 for a node)
Only tagged objects: no structure is guessed. A footprint that is also `building=*` goes here instead of
into the building footprints, so it is not drawn twice.
"""
import math
import struct
from dataclasses import dataclass, field

import numpy as np

MAGIC = b"STR1"
KINDS = ["chimney", "storage_tank", "silo", "cooling_tower", "water_tower", "canopy"]
CHIMNEY, TANK, SILO, COOLING, WATER, CANOPY = range(len(KINDS))
MAN_MADE = {"chimney": CHIMNEY, "storage_tank": TANK, "silo": SILO, "cooling_tower": COOLING,
            "water_tower": WATER}
BUILDING = {"storage_tank": TANK, "silo": SILO, "water_tower": WATER, "cooling_tower": COOLING,
            "roof": CANOPY, "canopy": CANOPY}
NODE_KINDS = (CHIMNEY, TANK, SILO, COOLING, WATER)  # a canopy needs its outline
_HEAD = struct.Struct("<qBffffH")


@dataclass
class Structure:
    id: int
    kind: int
    height: float = math.nan
    diameter: float = math.nan
    x: float = 0.0
    y: float = 0.0
    ring: list = field(default_factory=list)  # open outer ring, world metres; empty for a node


def _num(v):
    if not v:
        return math.nan
    v = v.strip().lower().replace(",", ".")
    for unit in (" m", "m"):
        if v.endswith(unit):
            v = v[: -len(unit)].strip()
            break
    try:
        f = float(v)
    except ValueError:
        return math.nan
    return f if math.isfinite(f) and f > 0 else math.nan


def kind_of(tags, node=False):
    """The structure kind of an OSM object's tags, or None. man_made wins over building; a node only for
    point-like kinds; a building:part is never a structure."""
    k = MAN_MADE.get(tags.get("man_made", ""))
    if k is None and not node and "building:part" not in tags:
        k = BUILDING.get(tags.get("building", ""))
    if k is None or (node and k not in NODE_KINDS):
        return None
    return k


def from_tags(oid, kind, tags, x, y, ring=()):
    return Structure(id=oid, kind=kind, height=_num(tags.get("height")), diameter=_num(tags.get("diameter")),
                     x=x, y=y, ring=list(ring))


def pack(s):
    return (_HEAD.pack(s.id, s.kind, s.height, s.diameter, s.x, s.y, len(s.ring))
            + np.asarray(s.ring, "<f4").reshape(-1, 2).tobytes())


def read_tile(path):
    """[Structure] of a structures tile, [] when the file is missing."""
    try:
        data = path.read_bytes()
    except FileNotFoundError:
        return []
    if data[:4] != MAGIC:
        raise ValueError(f"{path}: not a {MAGIC!r} file")
    out, o = [], 4
    while o < len(data):
        oid, kind, h, d, x, y, n = _HEAD.unpack_from(data, o)
        o += _HEAD.size
        ring = np.frombuffer(data, "<f4", n * 2, o).reshape(n, 2).astype(float).tolist()
        o += n * 8
        out.append(Structure(oid, kind, h, d, x, y, ring))
    return out
