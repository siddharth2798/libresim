"""Building classes and class-driven heights (docs/BUILDINGS-PLAN.md B1), used by 10_buildings.py.

classify(b, f) -> class index from the OSM tags of b (building_tags.Bld) first, then from the footprint and
its land-use context f (Features: area, aspect, corners, land use, WorldCover built-up share, footprint
coverage, airfield, grid or corridor). height(cls, b, f) -> metres: the tagged height or levels when
present, else from the class table, placed in its range by a smooth neighbourhood noise field (blocks of
similar height) plus a per-building hash and a few outliers. Everything is deterministic: hashes come
from the OSM id (stable across runs) or, for old footprint files, from the centroid.
Tables: tools/ref/building_classes.json (tunable without code changes).
"""
import json
import math
from dataclasses import dataclass
from pathlib import Path

from building import styles as BS
from building import tags as BT

TABLE = json.loads((Path(__file__).resolve().parent.parent / "ref" / "building_classes.json").read_text())
CLASS_NAMES = TABLE["classes"]
CLS = {n: i for i, n in enumerate(CLASS_NAMES)}
CLASS_MASK = 15  # low 4 bits of the BLD3 wall-height field
RULES = TABLE["rules"]
MAX_TAGGED_H = 320.0  # tallest Mumbai towers are ~300 m; larger tags are OSM errors
assert len(CLASS_NAMES) <= CLASS_MASK + 1
# Look regions (B4) = shader palette sets, bits 4-5 of the BLD4 wall-height field (building_styles cards pick
# one per tile); twin of game/world/building_palette.gdshaderinc.
LOOK_REGIONS = BS.table()["palettes"]


def pid_of(hash_pid, crowd=0, religion=None):
    """The 6-bit per-building id (B4): crowding level 0..3 in bits 4-5 (lower walls darkened by how close the
    neighbours are, building_context.crowding), then 4 hash bits, or for a place of worship its religion
    (building_tags.RELIGIONS index) in bits 1-3 and one hash bit. Twin of building.gdshader."""
    low = ((religion & 7) << 1) | (hash_pid & 1) if religion is not None else hash_pid & 15
    return ((crowd & 3) << 4) | low


@dataclass
class Features:
    area: float
    aspect: float = 1.0      # long / short side of the footprint (principal axes)
    corners: int = 4
    landuse: int = 0         # building_tags.LANDUSE index at the centroid
    builtup: float = 0.5     # WorldCover built-up share within ~100 m (0.5 when unknown)
    cover: float = 0.0       # footprint area share within ~150 m
    airfield: bool = False
    grid: bool = True        # Mumbai-Pune grid (else Konkan-Kerala corridor)
    cx: float = 0.0
    cy: float = 0.0
    key: int = 0             # stable per-building hash seed (building_key)
    style: BS.Style | None = None  # region style card (tower share, height factors); None = city or konkan by grid

    def card(self):
        return self.style or BS.by_id("city" if self.grid else "konkan")


def _mix(x):
    """32-bit integer hash (lowbias32)."""
    x &= 0xFFFFFFFF
    x ^= x >> 16
    x = (x * 0x7FEB352D) & 0xFFFFFFFF
    x ^= x >> 15
    x = (x * 0x846CA68B) & 0xFFFFFFFF
    return x ^ (x >> 16)


def unit(key, k):
    """Deterministic 0..1 from a building key and a slot k."""
    return _mix(_mix(key) ^ _mix(k * 0x9E3779B1 + 0x51ED27)) / 4294967296.0


def building_key(osm_id, ring_index, cx, cy):
    """Hash seed: the OSM id and ring (stable across runs); old files without ids use the centroid (dm)."""
    if osm_id:
        return _mix(osm_id & 0xFFFFFFFF) ^ _mix((osm_id >> 32) + 0x632BE5AB) ^ _mix(ring_index + 0x1B873593)
    return _mix(int(round(cx * 10)) & 0xFFFFFFFF) ^ _mix((int(round(cy * 10)) & 0xFFFFFFFF) + 0x27D4EB2F)


def _lattice(i, j, seed):
    return _mix(_mix(i & 0xFFFFFFFF) ^ _mix((j & 0xFFFFFFFF) + seed)) / 4294967296.0


def _value_noise(x, y, cell, seed):
    gx, gy = x / cell, y / cell
    i, j = math.floor(gx), math.floor(gy)
    u, v = gx - i, gy - j
    u, v = u * u * (3 - 2 * u), v * v * (3 - 2 * v)
    a, b = _lattice(i, j, seed), _lattice(i + 1, j, seed)
    c, d = _lattice(i, j + 1, seed), _lattice(i + 1, j + 1, seed)
    return (a * (1 - u) + b * u) * (1 - v) + (c * (1 - u) + d * u) * v


def noise(x, y):
    """Smooth 0..1 neighbourhood field in world metres (two octaves, world-fixed, region independent)."""
    w = RULES["noise_detail_weight"]
    n = ((1 - w) * _value_noise(x, y, RULES["noise_cell_m"], 0x3C6EF372)
         + w * _value_noise(x, y, RULES["noise_detail_cell_m"], 0x0A5F1D2B))
    return min(max((n - 0.5) * 1.6 + 0.5, 0.0), 1.0)  # value noise bunches near 0.5: stretch it


def _tall_tags(b):
    return ((math.isfinite(b.levels) and b.levels >= RULES["tower_tag_min_levels"])
            or (math.isfinite(b.height) and RULES["tower_tag_min_height_m"] <= b.height <= MAX_TAGGED_H))


def _from_tags(b):
    """Class name from the tags, 'residential' (residential, use footprint rules), or None."""
    am = BT.AMENITIES[b.amenity]
    if b.religion > 0 or am == "place_of_worship":
        return "worship"
    by_type = TABLE["btype"].get(BT.BTYPES[b.btype])
    if by_type in ("worship", "institution"):
        return by_type
    return TABLE["amenity"].get(am) or by_type


def _residential(b, f):
    """house / informal / apartment / tower for residential or untyped footprints."""
    r = RULES
    if _tall_tags(b):
        return "tower"
    if f.area < r["informal_max_area"] and f.cover >= r["informal_min_cover"]:
        return "informal"
    if BT.LANDUSE[f.landuse] == "slum" and f.area < r["slum_max_area"]:
        return "informal"
    if f.area < r["house_max_area"]:
        return "house"
    if not f.grid and f.builtup < r["corridor_apartment_builtup"]:
        return "house" if f.area < 2 * r["house_max_area"] else "commercial"
    share = f.card().tower_share
    if (r["tower_min_area"] <= f.area <= r["tower_max_area"] and f.aspect <= r["tower_max_aspect"]
            and f.builtup >= r["tower_min_builtup"] and BT.LANDUSE[f.landuse] in ("", "residential", "commercial")
            and noise(f.cx, f.cy) >= r["tower_noise_min"] and unit(f.key, 20) < share * 2.0):
        return "tower"
    return "apartment"


def classify_name(b, f):
    r = RULES
    t = _from_tags(b)
    if t is not None and t != "residential":
        if t in ("apartment", "commercial") and _tall_tags(b):
            return "tower"
        return t
    if t == "residential":
        return _residential(b, f)
    if _tall_tags(b):
        return "tower"
    if f.airfield:
        return "airport"
    if f.area < r["shed_max_area"]:
        return "shed"
    lu = TABLE["landuse"].get(BT.LANDUSE[f.landuse])
    if lu is not None and f.area >= r["landuse_min_area"]:
        if lu == "industrial" and f.area >= r["warehouse_min_area"] and f.aspect <= r["warehouse_max_aspect"] \
                and f.corners <= 6:
            return "warehouse"
        if lu == "worship":
            return "worship" if f.area >= r["worship_min_area"] else "shed"
        if lu == "institution":
            return "institution" if f.area >= r["institution_min_area"] else "shed"
        return lu
    if f.area >= r["rural_large_area"] and f.builtup < r["rural_builtup"]:
        return "warehouse" if f.corners <= 6 and f.aspect <= r["warehouse_max_aspect"] else "industrial"
    if f.area >= r["big_block_area"]:
        return "commercial" if f.builtup >= r["rural_builtup"] else "industrial"
    return _residential(b, f)


def classify(b, f):
    return CLS[classify_name(b, f)]


def height(cls, b, f):
    """Building height in metres (walls, without parapet or roof rise): the tag, else the class table times the
    region style card's height factor for the class, at most the card's published local limit."""
    t = b.tagged_height()
    if t is not None and 2.0 <= t <= MAX_TAGGED_H:
        return t
    return min(_class_height(cls, f) * f.card().scale(CLASS_NAMES[cls]), f.card().cap(CLASS_NAMES[cls]))


def _class_height(cls, f):
    spec = TABLE["heights"][CLASS_NAMES[cls]]
    nw = spec["noise_weight"]
    if unit(f.key, 2) < spec["outlier"]:
        u = unit(f.key, 3)
    else:
        u = nw * noise(f.cx, f.cy) + (1 - nw) * unit(f.key, 1)
    u = min(max(u, 0.0), 0.999999)
    if "metres_by_area" in spec:
        lo, hi = next((lo, hi) for a, lo, hi in spec["metres_by_area"] if f.area < a)
        return lo + u * (hi - lo)
    if "metres" in spec:
        lo, hi = spec["metres"]
        return lo + u * (hi - lo)
    lo, hi = spec["floors"]
    for a, cap in spec.get("area_cap", []):
        if f.area < a:
            hi = max(lo, min(hi, cap)) if cap >= lo else cap
            lo = min(lo, hi)
            break
    floors = lo + int(u * (hi - lo + 1))
    return floors * spec["floor_h"] + spec["base"]
