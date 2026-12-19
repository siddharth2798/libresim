"""Helpers shared by the vector/airport scripts (04, 05, 09, 10, 13, 14).

The vector data covers the union of every region in tools/regions/ (region_defs: the Mumbai-Pune
grid BBOX, the Konkan-Kerala corridor polygon, ...). OSM comes from two Geofabrik extracts that overlap along the Goa/Karnataka
and Maharashtra/Karnataka borders, so objects are de-duplicated by OSM id across files.
"""
import math

import common as c

PBFS = [c.RAW / "osm" / "western-zone-latest.osm.pbf",   # Maharashtra, Goa
        c.RAW / "osm" / "southern-zone-latest.osm.pbf"]  # Karnataka, Kerala
REGION_PBFS = [c.RAW / r.osm for r in c.REGISTRY.regions if r.osm]  # a far region's own extract (leh: 39_fetch_region.py osm)
DEDUP_LAT = 18.6  # only objects south of this can be in both extracts (border overlap)

_REGIONS = c.REGISTRY.regions
_CORRIDORS = c.REGISTRY.corridors
BASE_REGION = _REGIONS[0].id  # airports outside it carry "region": <id> in airports.json


def in_corridor(lon, lat, pad=0.0):
    """Inside any corridor region (padded by pad deg)."""
    return any(r.contains(lon, lat, pad) for r in _CORRIDORS)


def in_regions(lon, lat, pad=0.0):
    """True inside any region of tools/regions/ (bbox or corridor polygon, padded by pad deg)."""
    return c.REGISTRY.contains(lon, lat, pad)


def region_of(lon, lat):
    """Id of the first region covering the point; a point in none belongs to the fallback region
    (legacy: everything outside the grid is the corridor)."""
    return c.REGISTRY.region_of(lon, lat)


def pbf_paths():
    """Existing extracts, western first (its objects win on duplicates)."""
    out = [p for p in PBFS if p.exists()]
    for p in PBFS:
        if not p.exists():
            print(f"WARNING: {p.name} missing; corridor coverage will be incomplete")
    return out + [p for p in REGION_PBFS if p.exists()]  # an unfetched far region is simply left out


def iter_osm(make_processor, inside_of):
    """Yield objects from every extract that pass inside_of(obj) (-> lon, lat or None),
    skipping objects already yielded from an earlier extract (same type + OSM id).
    make_processor(path) returns an osmium FileProcessor."""
    seen = set()
    paths = pbf_paths()
    for k, path in enumerate(paths):
        last = k >= len([p for p in paths if p in PBFS]) - 1  # a region extract lies far from the others: no overlap to remember
        for obj in make_processor(path):
            ll = inside_of(obj)
            if ll is None:
                continue
            key = (obj.type_str(), obj.id)
            if k and key in seen:
                continue
            if not last and ll[1] < DEDUP_LAT:
                seen.add(key)
            yield obj


def first_location(obj):
    """(lon, lat) of a node, the first node of a way or the first outer-ring node of an area,
    or None when the location is missing."""
    if obj.is_node():
        loc = obj.location
    elif obj.is_way():
        if len(obj.nodes) < 2:
            return None
        loc = obj.nodes[0].location
    elif obj.is_area():
        rings = list(obj.outer_rings())
        if not rings:
            return None
        loc = rings[0][0].location
    else:
        return None
    return (loc.lon, loc.lat) if loc.valid() else None


def region_filter(pad=0.0):
    """inside_of() for iter_osm: first location inside the region union."""
    def f(obj):
        ll = first_location(obj)
        return ll if ll is not None and in_regions(ll[0], ll[1], pad) else None
    return f


def grid_tiles():
    """Level-0 tiles of every grid region."""
    return {t for r in _REGIONS if r.kind == "grid" for t in c.region_tiles(r.id, 0)}


def corridor_tiles():
    """Level-0 tiles of every corridor region (minus the earlier regions' tiles)."""
    return {t for r in _CORRIDORS for t in c.region_tiles(r.id, 0)}


_OWNER = {}


def tile_region(tx, ty):
    """Id of the region owning level-0 tile (tx, ty) (first region with it; the fallback region for a
    tile no region has)."""
    if not _OWNER:
        for r in reversed(_REGIONS):  # earlier regions overwrite later ones
            _OWNER.update({t: r.id for t in c.region_tiles(r.id, 0)})
    return _OWNER.get((tx, ty), c.REGISTRY.fallback.id)


def tile_of(x, y):
    return math.floor(x / c.TILE_SIZE), math.floor(y / c.TILE_SIZE)
