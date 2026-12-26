"""OSM building tags and the footprint file (buildings plan B0): written by 04_osm_extract.py, read by
10_buildings.py and building/stats.py.

data/processed/osm/buildings/<tx>_<ty>.bin
  BFP2 (this file):  b"BFP2", then per building or building:part, little-endian:
      q   OSM area id (stable, used for hashing)
      f   height (m, `height` or `building:height`; NaN if untagged)
      f   building:levels (NaN if untagged)
      f   roof:levels (NaN)
      f   min_height (m, `min_height`, else building:min_level x LEVEL_H; NaN)
      6B  btype, roof shape, material, amenity, religion, flags (bit 0 = building:part)
      2I  building:colour, roof:colour as 0xAARRGGBB (A = 255 when tagged, else 0)
      H   outer ring count; per outer: H n, H inner count, n * (f x, f y); per inner: H n, n * (f x, f y)
      Rings are open (first point not repeated), world metres.
  Old (no magic): repeated [u16 n][f32 height][n * (f32 x, f32 y)]; height 9.0 means untagged.
  read_tile() reads both and returns Bld records.
data/processed/osm/landuse/<tx>_<ty>.bin: b"LUS1", then per polygon [u8 class][u32 n][n * (f x, f y)]
  for every OSM landuse / amenity area (classes LANDUSE) whose bounding box touches the tile.
"""
import math
import struct
from dataclasses import dataclass, field

import numpy as np

LEVEL_H = 3.2
MAGIC, LU_MAGIC = b"BFP2", b"LUS1"
OLD_DEFAULT_H = 9.0

# Small enums: index 0 = untagged / unknown, last-but-one "other" for unlisted values.
BTYPES = ["yes", "other", "house", "detached", "semidetached_house", "terrace", "bungalow", "villa", "hut",
          "cabin", "apartments", "residential", "dormitory", "flats", "commercial", "retail", "office",
          "supermarket", "kiosk", "shop", "hotel", "industrial", "factory", "manufacture", "warehouse",
          "hangar", "school", "university", "college", "hospital", "public", "civic", "government",
          "kindergarten", "train_station", "transportation", "stadium", "sports_hall", "temple", "mosque",
          "church", "chapel", "cathedral", "shrine", "religious", "gurudwara", "monastery", "farm", "barn",
          "farm_auxiliary", "cowshed", "stable", "greenhouse", "sty", "garage", "garages", "shed", "carport",
          "roof", "toilets", "service", "construction", "ruins", "slum", "terminal", "control_tower"]
ROOFS = ["", "other", "flat", "gabled", "hipped", "half-hipped", "pyramidal", "skillion", "dome", "onion",
         "round", "gambrel", "mansard", "sawtooth", "saltbox", "cone"]
MATERIALS = ["", "other", "concrete", "brick", "glass", "metal", "wood", "stone", "plaster", "cement_block",
             "steel", "tin", "mud", "bamboo"]
AMENITIES = ["", "other", "place_of_worship", "school", "college", "university", "hospital", "clinic",
             "kindergarten", "fuel", "marketplace", "community_centre", "townhall", "police", "fire_station"]
RELIGIONS = ["", "other", "hindu", "muslim", "christian", "sikh", "buddhist", "jain"]
# land use classes (landuse=* and amenity grounds), index = class code in the landuse file
LANDUSE = ["", "residential", "industrial", "commercial", "retail", "farm", "institution", "religious",
           "military", "railway", "garages", "slum"]
SLUM_TAGS = (("residential", "slum"), ("residential", "informal"), ("informal", "yes"), ("place", "slum"))
LU_OF = {"residential": 1, "industrial": 2, "commercial": 3, "retail": 4, "farmyard": 5, "farmland": 5,
         "orchard": 5, "plantation": 5, "education": 6, "institutional": 6, "religious": 7, "military": 8,
         "railway": 9, "garages": 10, "construction": 0}
LU_AMENITY = {"school": 6, "college": 6, "university": 6, "hospital": 6, "kindergarten": 6, "place_of_worship": 7}
NAMED = {"white": 0xFFFFFF, "black": 0x000000, "grey": 0x808080, "gray": 0x808080, "red": 0xB03A2E,
         "yellow": 0xE8C547, "orange": 0xE07B39, "blue": 0x3A6EA5, "green": 0x4F8A4B, "brown": 0x7B5534,
         "beige": 0xE3D6B5, "cream": 0xF2E8C9, "pink": 0xE8A0B0, "maroon": 0x7A2430, "silver": 0xC0C0C0,
         "saffron": 0xF4A340, "tan": 0xD2B48C}
FLAG_PART = 1
FILL_ID = 1 << 60  # ids from here on are Google Open Buildings outlines (open_buildings.py), not OSM
_HEAD = struct.Struct("<q4f6B2IH")


@dataclass
class Bld:
    id: int = 0
    height: float = math.nan
    levels: float = math.nan
    roof_levels: float = math.nan
    min_height: float = math.nan
    btype: int = 0
    roof: int = 0
    material: int = 0
    amenity: int = 0
    religion: int = 0
    flags: int = 0
    bcol: int = 0
    rcol: int = 0
    rings: list = field(default_factory=list)  # [(outer (n, 2) array, [inner arrays])]

    @property
    def part(self):
        return bool(self.flags & FLAG_PART)

    def tagged_height(self):
        """Real height from the tags (height, else levels), or None."""
        if math.isfinite(self.height):
            return self.height
        if math.isfinite(self.levels):
            return self.levels * LEVEL_H + (self.roof_levels * LEVEL_H * 0.5 if math.isfinite(self.roof_levels) else 0.0) + 1.0
        return None


def _num(s):
    if not s:
        return math.nan
    s = s.strip().lower().replace(",", ".")
    feet = s.endswith(("ft", "'"))
    for u in ("meters", "metres", "m", "ft", "'"):
        if s.endswith(u):
            s = s[: -len(u)].strip()
            break
    try:
        v = float(s)
    except ValueError:
        return math.nan
    return v * 0.3048 if feet else v if math.isfinite(v) else math.nan


def _enum(table, v):
    if not v:
        return 0
    v = v.strip().lower()
    return table.index(v) if v in table else 1


def colour(v):
    """0xFFRRGGBB for '#rgb', '#rrggbb' or a basic colour name, else 0."""
    if not v:
        return 0
    v = v.strip().lower()
    if v.startswith("#") and len(v) in (4, 7):
        h = v[1:] if len(v) == 7 else "".join(ch * 2 for ch in v[1:])
        try:
            return 0xFF000000 | int(h, 16)
        except ValueError:
            return 0
    return 0xFF000000 | NAMED[v] if v in NAMED else 0


def from_tags(oid, tags, rings, part=False):
    """A Bld from an osmium tag list (dict-like) and [(outer, [inners])] rings."""
    b = Bld(id=oid, rings=rings, flags=FLAG_PART if part else 0)
    b.height = _num(tags.get("height") or tags.get("building:height"))
    b.levels = _num(tags.get("building:levels"))
    b.roof_levels = _num(tags.get("roof:levels"))
    mh = _num(tags.get("min_height"))
    b.min_height = mh if math.isfinite(mh) else _num(tags.get("building:min_level")) * LEVEL_H
    bt = tags.get("building:part") if part else tags.get("building")
    b.btype = _enum(BTYPES, bt)
    b.roof = _enum(ROOFS, tags.get("roof:shape"))
    b.material = _enum(MATERIALS, tags.get("building:material"))
    b.amenity = _enum(AMENITIES, tags.get("amenity"))
    b.religion = _enum(RELIGIONS, tags.get("religion"))
    b.bcol = colour(tags.get("building:colour"))
    b.rcol = colour(tags.get("roof:colour"))
    return b


def _ring_bytes(r):
    return struct.pack("<H", len(r)) + np.asarray(r, "<f4").tobytes()


def pack(b):
    out = [_HEAD.pack(b.id, b.height, b.levels, b.roof_levels, b.min_height, b.btype, b.roof, b.material,
                      b.amenity, b.religion, b.flags, b.bcol, b.rcol, len(b.rings))]
    for outer, inners in b.rings:
        out.append(struct.pack("<HH", len(outer), len(inners)) + np.asarray(outer, "<f4").tobytes())
        out.extend(_ring_bytes(r) for r in inners)
    return b"".join(out)


def _pts(buf, i, n):
    return np.frombuffer(buf, "<f4", 2 * n, i).reshape(n, 2).astype(np.float64), i + 8 * n


def read_tile(path):
    """[Bld] from a footprint file, BFP2 or the old layout (one outer ring, height 9.0 = untagged)."""
    buf = path.read_bytes()
    out = []
    if buf[:4] != MAGIC:
        i = 0
        while i < len(buf):
            n, h = struct.unpack_from("<Hf", buf, i)
            ring, i = _pts(buf, i + 6, n)
            out.append(Bld(height=math.nan if h == OLD_DEFAULT_H else h, rings=[(ring, [])]))
        return out
    i = 4
    while i < len(buf):
        v = _HEAD.unpack_from(buf, i)
        i += _HEAD.size
        b = Bld(*v[:13])
        for _ in range(v[13]):
            n, ni = struct.unpack_from("<HH", buf, i)
            outer, i = _pts(buf, i + 4, n)
            inners = []
            for _ in range(ni):
                (m,) = struct.unpack_from("<H", buf, i)
                r, i = _pts(buf, i + 2, m)
                inners.append(r)
            b.rings.append((outer, inners))
        out.append(b)
    return out


def landuse_class(tags):
    if tags.get("landuse") in ("residential", None) and any(tags.get(k) == v for k, v in SLUM_TAGS):
        return LANDUSE.index("slum")  # landuse=residential + residential=slum (common in Indian OSM)
    lu = LU_OF.get(tags.get("landuse", ""), 0)
    return lu or LU_AMENITY.get(tags.get("amenity", ""), 0)


def pack_landuse(cls, pts):
    return struct.pack("<BI", cls, len(pts)) + np.asarray(pts, "<f4").tobytes()


def read_landuse(path):
    """[(class, (n, 2) array)] from a landuse tile file, [] if missing."""
    if not path.exists():
        return []
    buf = path.read_bytes()
    out, i = [], 4
    while i < len(buf):
        cls, n = struct.unpack_from("<BI", buf, i)
        pts, i = _pts(buf, i + 5, n)
        out.append((cls, pts))
    return out


class Coverage:
    """Tag coverage counts per region (printed by 04_osm_extract.py; counts only)."""
    KEYS = ("type", "height", "levels", "real_h", "roof_shape", "roof_levels", "colour", "roof_colour",
            "material", "amenity", "religion", "inner_rings", "multi_outer")

    def __init__(self):
        self.n = {}

    def add(self, region, b):
        d = self.n.setdefault(region, {"buildings": 0, "parts": 0, **{k: 0 for k in self.KEYS}})
        d["parts" if b.part else "buildings"] += 1
        hits = (b.btype > 0, math.isfinite(b.height), math.isfinite(b.levels), b.tagged_height() is not None,
                b.roof > 0, math.isfinite(b.roof_levels), b.bcol != 0, b.rcol != 0, b.material > 0, b.amenity > 0,
                b.religion > 0, any(inn for _, inn in b.rings), len(b.rings) > 1)
        for k, hit in zip(self.KEYS, hits):
            d[k] += hit

    def report(self):
        for region, d in sorted(self.n.items()):
            tot = d["buildings"] + d["parts"] or 1
            print(f"tag coverage {region}: buildings {d['buildings']:,}, building:part {d['parts']:,}; "
                  + ", ".join(f"{k} {d[k]:,} ({100 * d[k] / tot:.2f} %)" for k in self.KEYS))
