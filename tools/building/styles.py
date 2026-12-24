"""Per-region building style cards (docs/BUILDINGS-PLAN.md B5), read from tools/ref/building_styles.json.

A style card holds what makes a region's buildings look like that region: the shader palette set, the
share and forms of pitched house roofs, informal roofs, the tower share and height factors per class.
style_for(region_id, y) -> Style for a tile of that data region whose centre lies y metres north of the
world origin; the first card whose 'where' matches wins. Adding a region means adding a card here (and
reusing a palette), not code.
"""
import json
from dataclasses import dataclass
from functools import lru_cache
from pathlib import Path

import common as c

REF = Path(__file__).resolve().parent.parent / "ref" / "building_styles.json"
M_PER_DEG_LAT = 110574.0  # metres per degree of latitude near the origin (the world TM is centred there)


@dataclass(frozen=True)
class Style:
    id: str
    palette: int            # shader palette set, bits 4-5 of the BLD4 wall height (0 city, 1 konkan, 2 kerala)
    pitch_prob: float       # share of small 4-corner houses with a pitched roof
    house_forms: tuple      # ((form, weight), ...) of pitched house roofs
    house_tile_share: float  # clay tile, else cement sheet
    informal_slab_share: float  # informal housing keeping an RCC slab, else a sheet roof
    tower_share: float      # eligible residential blocks that become towers
    height_scale: tuple     # ((class name, factor), ...) on untagged heights
    height_max: tuple = ()  # ((class name, metres), ...): a published local limit on untagged heights (Leh)

    def scale(self, cls_name):
        return dict(self.height_scale).get(cls_name, 1.0)

    def cap(self, cls_name):
        return dict(self.height_max).get(cls_name, float("inf"))


@lru_cache(maxsize=1)
def table():
    return json.loads(REF.read_text())


def _card(d, palettes):
    r = d["roof"]
    if d["palette"] not in palettes:
        raise ValueError(f"style {d['id']}: palette {d['palette']!r} not in {palettes}")
    if abs(sum(w for _, w in r["house_forms"]) - 1.0) > 1e-6:
        raise ValueError(f"style {d['id']}: house_forms weights must sum to 1")
    return Style(id=d["id"], palette=palettes.index(d["palette"]), pitch_prob=float(r["pitch_prob"]),
                 house_forms=tuple((f, float(w)) for f, w in r["house_forms"]),
                 house_tile_share=float(r["house_tile_share"]), informal_slab_share=float(r["informal_slab_share"]),
                 tower_share=float(d["tower_share"]),
                 height_scale=tuple(sorted((k, float(v)) for k, v in d.get("height_scale", {}).items())),
                 height_max=tuple(sorted((k, float(v)) for k, v in d.get("height_max", {}).items())))


@lru_cache(maxsize=1)
def cards():
    """[(where, Style)] in file order."""
    t = table()
    return [(d["where"], _card(d, t["palettes"])) for d in t["styles"]]


def lat_of(y):
    """Latitude (deg) of a point y metres north of the world origin."""
    return c.ORIGIN_LAT + y / M_PER_DEG_LAT


def matches(where, region_id, y):
    if region_id not in where.get("regions", [region_id]):
        return False
    lat = lat_of(y)
    if "north_of_lat" in where and lat < where["north_of_lat"]:
        return False
    if "south_of_lat" in where and lat >= where["south_of_lat"]:
        return False
    return True


def style_for(region_id, y):
    """The style card of a tile in data region region_id whose centre is y metres north of the origin."""
    for where, s in cards():
        if matches(where, region_id, y):
            return s
    return cards()[-1][1]


def by_id(sid):
    return next(s for _, s in cards() if s.id == sid)
