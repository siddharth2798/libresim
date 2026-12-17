"""The heights as 02_dem_tiles.py made them, for the steps that come before the airport fixes (03, 11).

17_airport_fixups.py raises and levels the height tiles around airports in place and keeps the originals in
terrain/fixups_orig/. 11_landclass.py takes low ground for sea: run again by itself it read the raised ground and found
less water next to airports than a full build does. With the originals both give the same maps.
"""
import functools
import hashlib
import json

import common as c

T = c.OUT / "terrain"


@functools.lru_cache(maxsize=1)
def patched():
    """{tile path under terrain/: sha1 of what step 17 wrote there}."""
    try:
        return json.loads((T / "fixups.json").read_text())["files"]
    except (OSError, ValueError, KeyError):
        return {}


def path(level, tx, ty):
    """The height tile before step 17. Its saved original counts only while the tile is still the one step 17 wrote:
    after 02 made it again, the tile itself is the raw one (airport_fixups_io.Tiles.prepare has the same rule)."""
    rel = f"h/{level}/{tx}_{ty}.r16"
    tile, original = T / rel, T / "fixups_orig" / rel
    if rel in patched() and tile.exists() and original.exists() and hashlib.sha1(tile.read_bytes()).hexdigest() == patched()[rel]:
        return original
    return tile
