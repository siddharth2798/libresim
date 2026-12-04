"""Building density policy for corridor regions (04_osm_extract.py).

Kerala's OSM building coverage is very dense (millions of small houses). A region with a
"buildings.density" block in tools/regions/<id>.json keeps every building inside a "zone" (within
zone_airport_m of an airport, zone_city_m of a place=city node or zone_town_m of a place=town node)
and every building of at least small_m2 elsewhere; small buildings outside the zones are thinned
deterministically by OSM id (keep 1 in thin_every). Regions without the block (the Mumbai-Pune
grid) are never thinned. Thinning is opt-in (04_osm_extract.py --thin): the Konkan-Kerala corridor
has 1.80 M buildings (0.84 M in zones, 0.79 M >= 60 m2, 0.17 M small elsewhere), ~0.3 GB of
meshes, under the ~600 MB budget.
"""
import json

import osmium
import shapely
from shapely.geometry import Point
from shapely.ops import unary_union

import common as c
import osm_regions as R


def thinned_regions():
    """Regions that carry a density policy, in order."""
    return [r for r in c.REGISTRY.regions if r.density]


def place_nodes(fwd, regions):
    """[(x, y, place, region id)] for place=city/town nodes inside the given corridor regions (both extracts)."""
    def proc(path):
        return osmium.FileProcessor(str(path), osmium.osm.NODE).with_filter(osmium.filter.KeyFilter("place"))

    def inside(o):
        if o.tags.get("place") not in ("city", "town") or not o.location.valid():
            return None
        ll = (o.location.lon, o.location.lat)
        return ll if any(r.contains(*ll, pad=0.1) for r in regions) else None

    out = []
    for o in R.iter_osm(proc, inside):
        ll = (o.location.lon, o.location.lat)
        rid = next(r.id for r in regions if r.contains(*ll, pad=0.1))
        out.append((*fwd(*ll), o.tags["place"], rid))
    return out


class Policy:
    def __init__(self, fwd, thin=False):
        self.thin = thin
        self.regions = {r.id: r for r in thinned_regions()}
        self.stats = {"corridor": 0, "zone": 0, "large": 0, "small_kept": 0, "small_dropped": 0}
        if not thin:
            return
        circles = {rid: [] for rid in self.regions}
        apts = c.OUT / "airports.json"
        if apts.exists():
            for a in json.loads(apts.read_text()):
                d = self.regions[a["region"]].density if a.get("region") in self.regions else None
                if d and a["type"] in d["airport_types"]:
                    circles[a["region"]].append(Point(a["x"], a["y"]).buffer(d["zone_airport_m"], 16))
        else:
            print("WARNING: airports.json missing (run 05 first); no airport zones")
        places = place_nodes(fwd, list(self.regions.values())) if self.regions else []
        for x, y, kind, rid in places:
            d = self.regions[rid].density
            circles[rid].append(Point(x, y).buffer(d["zone_city_m"] if kind == "city" else d["zone_town_m"], 16))
        self.zones = {rid: unary_union(cs) for rid, cs in circles.items()}
        for z in self.zones.values():
            shapely.prepare(z)
        n = sum(len(cs) for cs in circles.values())
        print(f"density zones: {n} circles ({sum(p[2] == 'city' for p in places)} cities, "
              f"{sum(p[2] == 'town' for p in places)} towns), "
              f"{sum(z.area for z in self.zones.values()) / 1e6:.0f} km2")

    def keep(self, tile, osm_id, cx, cy, area_m2):
        rid = R.tile_region(*tile)
        if rid not in self.regions:  # a region without a density policy is never thinned
            return True
        d = self.regions[rid].density
        s = self.stats
        s["corridor"] += 1
        if not self.thin:
            return True
        if shapely.contains_xy(self.zones[rid], cx, cy):
            s["zone"] += 1
            return True
        if area_m2 >= d["small_m2"]:
            s["large"] += 1
            return True
        if ((osm_id * 2654435761) % 2 ** 32 >> 16) % d["thin_every"] == 0:
            s["small_kept"] += 1
            return True
        s["small_dropped"] += 1
        return False

    def report(self):
        s = self.stats
        if not self.thin:
            print(f"corridor buildings: {s['corridor']} (no thinning)")
            return
        kept = s["zone"] + s["large"] + s["small_kept"]
        small = "/".join(f"{r.density['small_m2']:.0f}" for r in self.regions.values())
        print(f"corridor buildings: {s['corridor']} found, {kept} kept (zones {s['zone']}, "
              f">= {small} m2 {s['large']}, thinned small {s['small_kept']}), dropped {s['small_dropped']}")
