"""Per-region building style cards (docs/BUILDINGS-PLAN.md B5), read from tools/ref/building_styles.json.

A style card holds what makes a region's buildings look like that region: the look (colour set, drawn by the game
from game/world/building_looks.json), the share, forms and materials of pitched roofs, the near-only shapes
(verandahs, upper rooms), the tower share and height factors per class.
style_for(region_id, y, x) -> Style for a tile of that data region whose centre lies x metres east and y metres
north of the world origin; the first card whose 'where' matches wins. Adding a region means adding a card and a
look, not code.
"""
import json
import math
from dataclasses import dataclass
from functools import lru_cache
from pathlib import Path

import common as c

REF = Path(__file__).resolve().parent.parent / "ref" / "building_styles.json"
M_PER_DEG_LAT = 110574.0  # metres per degree of latitude near the origin (the world TM is centred there)
M_PER_DEG_LON = 111320.0  # at the equator; times cos(latitude)


@dataclass(frozen=True)
class Style:
    id: str
    palette: int            # the look: index into 'palettes' and game/world/building_looks.json
    legacy_region: int      # bits 4-5 of the BLD4 wall height, read by games before the looks (0 city, 1 konkan, 2 kerala)
    pitch_prob: float       # share of small 4-corner houses and informal buildings with a pitched roof
    forms: tuple            # ((form, weight), ...) of those pitched roofs
    tile_share: float       # clay tile
    metal_share: float      # metal sheet; the rest is cement sheet
    tower_share: float      # eligible residential blocks that become towers
    verandah: float         # detached houses with a verandah (building/shapes.py)
    upper_room: float       # small flat-roofed houses with a set-back room on the roof (building/shapes.py)
    height_scale: tuple     # ((class name, factor), ...) on untagged heights
    height_max: tuple = ()  # ((class name, metres), ...): a published local limit on untagged heights (Leh)

    def scale(self, cls_name):
        return dict(self.height_scale).get(cls_name, 1.0)

    def cap(self, cls_name):
        return dict(self.height_max).get(cls_name, float("inf"))


@lru_cache(maxsize=1)
def table():
    return json.loads(REF.read_text())


def _card(d, palettes, legacy=None):
    r, sh = d["roof"], d.get("shapes", {})
    if d["palette"] not in palettes:
        raise ValueError(f"style {d['id']}: palette {d['palette']!r} not in {palettes}")
    if abs(sum(w for _, w in r["forms"]) - 1.0) > 1e-6:
        raise ValueError(f"style {d['id']}: forms weights must sum to 1")
    if r["tile_share"] + r["metal_share"] > 1.0 + 1e-6:
        raise ValueError(f"style {d['id']}: tile_share + metal_share must not exceed 1")
    k = palettes.index(d["palette"])
    return Style(id=d["id"], palette=k, legacy_region=legacy[k] if legacy else 0, pitch_prob=float(r["pitch_prob"]),
                 forms=tuple((f, float(w)) for f, w in r["forms"]),
                 tile_share=float(r["tile_share"]), metal_share=float(r["metal_share"]),
                 tower_share=float(d["tower_share"]), verandah=float(sh.get("verandah", 0.0)),
                 upper_room=float(sh.get("upper_room", 0.0)),
                 height_scale=tuple(sorted((k, float(v)) for k, v in d.get("height_scale", {}).items())),
                 height_max=tuple(sorted((k, float(v)) for k, v in d.get("height_max", {}).items())))


@lru_cache(maxsize=1)
def cards():
    """[(where, Style)] in file order."""
    t = table()
    return [(d["where"], _card(d, t["palettes"], t["legacy_regions"])) for d in t["styles"]]


def lat_of(y):
    """Latitude (deg) of a point y metres north of the world origin."""
    return c.ORIGIN_LAT + y / M_PER_DEG_LAT


def lon_of(x, y):
    """Longitude (deg) of a world point: plain cosine scaling, good to about 0.01 deg inside the regions."""
    return c.ORIGIN_LON + x / (M_PER_DEG_LON * math.cos(math.radians(lat_of(y))))


def line_lon(name, lat):
    """Longitude of a named line ('lines', north to south) at a latitude; its end points hold beyond the ends."""
    pts = table()["lines"][name]
    if lat >= pts[0][1]:
        return pts[0][0]
    for (lo0, la0), (lo1, la1) in zip(pts, pts[1:]):
        if lat >= la1:
            return lo0 + (lo1 - lo0) * (la0 - lat) / (la0 - la1)
    return pts[-1][0]


def matches(where, region_id, y, x=0.0):
    if region_id not in where.get("regions", [region_id]):
        return False
    lat, lon = lat_of(y), lon_of(x, y)
    if "north_of_lat" in where and lat < where["north_of_lat"]:
        return False
    if "south_of_lat" in where and lat >= where["south_of_lat"]:
        return False
    if "west_of_lon" in where and lon >= where["west_of_lon"]:
        return False
    return "inland_of" not in where or lon > line_lon(where["inland_of"], lat)


def style_for(region_id, y, x=0.0):
    """The style card of a tile in data region region_id whose centre is x metres east, y metres north of the origin."""
    for where, s in cards():
        if matches(where, region_id, y, x):
            return s
    return cards()[-1][1]


def by_id(sid):
    return next(s for _, s in cards() if s.id == sid)
