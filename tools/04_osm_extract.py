"""OSM pbf -> data/processed/osm/
  aeroways.json  runways/taxiways (lines + width) and aprons/runway areas (polygons)
  roads.json     major roads as polylines with class
  water.json     water/riverbank areas: [{"o": outer ring, "i": [inner rings (islands)]}] (water_polys.py)
  buildings/<tx>_<ty>.bin  footprints per level-0 terrain tile (BFP2, building/tags.py): per building
      or building:part the OSM id, tagged height / levels / roof levels / min height, building type,
      roof shape, material, amenity, religion, colours, and every outer ring with its inner rings
  landuse/<tx>_<ty>.bin    OSM landuse and amenity-ground polygons touching the tile (building/tags.py)
  structures/<tx>_<ty>.bin tagged chimneys, storage tanks, silos, cooling and water towers (nodes or
      outlines) and roof-only canopies (STR1, building/structure_tags.py; buildings plan B3b)
Prints tag coverage counts for Mumbai-Pune and the corridor (buildings plan B0).
Covers the Mumbai-Pune BBOX and the Konkan-Kerala corridor, reading both Geofabrik extracts
(western + southern zone, de-duplicated by OSM id). Corridor buildings follow the density policy in
building_density.py (run 05 first: airport zones). Thinning is off by default (the full corridor is
~1.8 M buildings, ~0.3 GB of meshes). A region with "open_buildings" also gets Google's outlines
where OSM has none (43_open_buildings.py, open_buildings.py). Usage: 04_osm_extract.py [--thin]
"""
import json
import math
import sys
import time
from collections import defaultdict

import osmium

import building_density
import open_buildings as OB
from building import tags as BT
import common as c
import osm_regions as R
from building import structure_tags as ST
import water_polys as WP

OUTD = c.OUT / "osm"
ROAD_CLASSES = {"motorway", "trunk", "primary", "secondary", "tertiary",
                "motorway_link", "trunk_link", "primary_link"}
MAX_RING = 2000  # points; longer building rings are OSM errors or site outlines
MAX_LU_RING = 50000


def r2(v):
    return round(v, 1)


def write_tiles(d, items, magic):
    d.mkdir(parents=True, exist_ok=True)
    for old in d.glob("*.bin"):
        old.unlink()
    for (tx, ty), recs in items.items():
        (d / f"{tx}_{ty}.bin").write_bytes(magic + b"".join(recs))


def main():
    fwd = c.transformer()
    policy = building_density.Policy(fwd, thin="--thin" in sys.argv)
    tiles_ok = R.all_tiles()

    def line_xy(nodes):
        pts = []
        for n in nodes:
            if not n.location.valid():
                return None
            pts.append(fwd(n.location.lon, n.location.lat))
        return pts

    aero_lines, aero_areas, roads, water = [], [], [], []
    buildings, landuse, structures = defaultdict(list), defaultdict(list), defaultdict(list)
    cover = BT.Coverage()
    fill, osm_rings = OB.Fill(fwd, tiles_ok), defaultdict(list)  # Google Open Buildings where a region asks for them
    n_bld = n_lu = n_st = 0

    def add_structure(oid, kind, tags, x, y, ring=()):
        nonlocal n_st
        key = (math.floor(x / c.TILE_SIZE), math.floor(y / c.TILE_SIZE))
        if key in tiles_ok:
            structures[key].append(ST.pack(ST.from_tags(oid, kind, tags, x, y, ring)))
            n_st += 1
    t0 = time.time()
    def proc(path):
        return (osmium.FileProcessor(str(path)).with_locations().with_areas()
                .with_filter(osmium.filter.KeyFilter("aeroway", "building", "building:part", "natural", "water",
                                                     "waterway", "highway", "landuse", "amenity", "place",
                                                     "informal", "man_made")))
    for obj in R.iter_osm(proc, R.region_filter()):
        tags = obj.tags
        if obj.is_node():
            if (sk := ST.kind_of(tags, node=True)) is not None and obj.location.valid():
                add_structure(-obj.id, sk, tags, *fwd(obj.location.lon, obj.location.lat))  # node ids negative
        elif obj.is_way():
            nodes = obj.nodes
            aw, hw = tags.get("aeroway"), tags.get("highway")
            if aw in ("runway", "taxiway") and not obj.is_closed():
                pts = line_xy(nodes)
                if pts:
                    aero_lines.append({"kind": aw, "ref": tags.get("ref", ""),
                                       "width": tags.get("width", ""),
                                       "surface": tags.get("surface", ""),
                                       "pts": [[r2(x), r2(y)] for x, y in pts]})
            elif hw in ROAD_CLASSES:
                pts = line_xy(nodes)
                if pts:
                    roads.append({"cls": hw, "pts": [[r2(x), r2(y)] for x, y in pts]})
        elif obj.is_area():
            rings = list(obj.outer_rings())
            aw = tags.get("aeroway")
            if aw in ("runway", "apron", "taxiway"):
                for ring in rings:
                    pts = line_xy(ring)
                    if pts:
                        aero_areas.append({"kind": aw, "ref": tags.get("ref", ""),
                                           "pts": [[r2(x), r2(y)] for x, y in pts]})
            elif tags.get("natural") == "water" or tags.get("waterway") == "riverbank":
                water.extend(WP.from_area(obj, line_xy, r2))  # outer rings with their islands (inner rings)
            elif (sk := ST.kind_of(tags)) is not None:  # B3b: drawn by building/structure_mesh.py, not as a prism
                pts = line_xy(rings[0]) if rings else None
                if pts and 4 <= len(pts) <= MAX_RING:
                    pts = pts[:-1]
                    add_structure(obj.id, sk, tags, sum(p[0] for p in pts) / len(pts),
                                  sum(p[1] for p in pts) / len(pts), pts)
            elif "building" in tags or "building:part" in tags:
                part = "building" not in tags
                bring = []  # [(outer, [inners])], open rings
                for ring in rings:
                    pts = line_xy(ring)
                    if not pts or len(pts) < 4 or len(pts) > MAX_RING:
                        continue
                    inn = [p[:-1] for p in (line_xy(r) for r in obj.inner_rings(ring))
                           if p and 4 <= len(p) <= MAX_RING]
                    bring.append((pts[:-1], inn))
                if not bring:
                    continue
                pts = bring[0][0]  # tile, density policy and area from the first outer ring (as before)
                cx = sum(p[0] for p in pts) / len(pts)
                cy = sum(p[1] for p in pts) / len(pts)
                key = (math.floor(cx / c.TILE_SIZE), math.floor(cy / c.TILE_SIZE))
                if key not in tiles_ok:
                    continue
                ring = pts + pts[:1]
                a = 0.5 * abs(sum(x0 * y1 - x1 * y0 for (x0, y0), (x1, y1) in zip(ring, ring[1:])))
                if not policy.keep(key, obj.id, cx, cy, a):
                    continue
                b = BT.from_tags(obj.id, tags, bring, part)
                buildings[key].append(BT.pack(b))
                if not part and any(k in fill.tiles for k in ((key[0] + dx, key[1] + dy) for dx in (-1, 0, 1) for dy in (-1, 0, 1))):
                    osm_rings[key] += [outer for outer, _ in bring]
                cover.add(R.tile_region(*key), b)
                n_bld += 1
            elif (lu := BT.landuse_class(tags)):
                for ring in rings:
                    pts = line_xy(ring)
                    if not pts or len(pts) < 4 or len(pts) > MAX_LU_RING:
                        continue
                    xs, ys = [p[0] for p in pts], [p[1] for p in pts]
                    rec = BT.pack_landuse(lu, pts[:-1])
                    for ty in range(math.floor(min(ys) / c.TILE_SIZE), math.floor(max(ys) / c.TILE_SIZE) + 1):
                        for tx in range(math.floor(min(xs) / c.TILE_SIZE), math.floor(max(xs) / c.TILE_SIZE) + 1):
                            if (tx, ty) in tiles_ok:
                                landuse[(tx, ty)].append(rec)
                    n_lu += 1

    fill.add(buildings, osm_rings, OB.pavement(aero_lines, aero_areas, water))
    OUTD.mkdir(parents=True, exist_ok=True)
    (OUTD / "aeroways.json").write_text(json.dumps({"lines": aero_lines, "areas": aero_areas}))
    (OUTD / "roads.json").write_text(json.dumps(roads))
    (OUTD / "water.json").write_text(json.dumps(water))
    write_tiles(OUTD / "buildings", buildings, BT.MAGIC)
    write_tiles(OUTD / "landuse", landuse, BT.LU_MAGIC)
    write_tiles(OUTD / "structures", structures, ST.MAGIC)
    print(f"{time.time() - t0:.0f}s  aero lines {len(aero_lines)}, aero areas {len(aero_areas)}, "
          f"roads {len(roads)}, water {len(water)}, buildings and parts {n_bld} in {len(buildings)} tiles, "
          f"landuse polygons {n_lu} in {len(landuse)} tiles, structures {n_st} in {len(structures)} tiles")
    policy.report()
    fill.report()
    cover.report()


if __name__ == "__main__":
    main()
