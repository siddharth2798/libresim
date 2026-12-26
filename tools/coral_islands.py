"""Coral islands that the land-cover source calls sea and whose imagery the mainland tree thresholds misread
(tools/ref/coral_islands.json; used by 11_landclass.py and 19_worldcover.py).

for_tile(level, tx, ty) -> the entry whose box holds the tile's centre, or None (the mainland: nothing changes there).
density(rgb, isle)      -> tree density 0..1 of an imagery tile, with the island's own thresholds.
fill(codes, lc, isle)   -> the WorldCover codes with the island's land put in: a pixel the source calls water (or leaves
                           empty) but our land-class mask calls land becomes tree, grass or bare sand by its tree density.
                           What the source does know stays as it is, and so does a tile whose mask has no sea at all (the
                           far levels carry an empty mask).
"""
import json
from functools import lru_cache
from pathlib import Path

import numpy as np

import common as c
import regions as R

REF = Path(__file__).resolve().parent / "ref" / "coral_islands.json"
WC_NONE, WC_TREE, WC_GRASS, WC_BARE, WC_WATER = 0, 1, 3, 6, 8  # compact codes (19_worldcover.py)
LC_WATER = 255


@lru_cache(maxsize=1)
def load():
    return json.loads(REF.read_text())["islands"]


@lru_cache(maxsize=1)
def _inverse():
    return R.inverse_transformer()


def at(x, y):
    """The island entry at world metres (x east, y north), or None."""
    lon, lat = _inverse()(x, y)[:2]
    return next((i for i in load() if i["lon"][0] <= lon <= i["lon"][1] and i["lat"][0] <= lat <= i["lat"][1]), None)


def for_tile(level, tx, ty):
    s = c.TILE_SIZE * 2 ** level
    return at((tx + 0.5) * s, (ty + 0.5) * s)


def density(rgb, isle):
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    exg = (2 * g - r - b) / (2 * g + r + b + 1e-3)
    (e0, ramp), (b0, fade) = isle["tree_exg"], isle["tree_bright"]
    return np.clip((exg - e0) / ramp, 0, 1) * np.clip(1 - ((r + g + b) / 3 - b0) / fade, 0, 1)


def fill(codes, lc, isle):
    if not (lc == LC_WATER).any():
        return codes
    lost = ((codes == WC_WATER) | (codes == WC_NONE)) & (lc != LC_WATER)
    land = np.where(lc >= isle["tree_min"], WC_TREE, np.where(lc > 0, WC_GRASS, WC_BARE))
    return np.where(lost, land, codes).astype(np.uint8)
