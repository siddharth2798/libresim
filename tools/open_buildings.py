"""Google Open Buildings outlines beside the OSM ones (04_osm_extract.py; fetched by 43_open_buildings.py).

Fill(fwd, tiles_ok) holds the outlines of every region that asks for them, by level-0 tile. add(buildings, blocked) puts
those into the OSM tile records that
  - do not lie on an OSM building (more than OVERLAP of the outline, so a wall that touches is no clash),
  - do not stand on a runway, taxiway, apron or water (aircraft, boats and salt pans are found as buildings),
  - pass the density rule: everything of at least MIN_M2 within near_km of a wanted airport or sight, and beyond it only
    outlines of at least far_m2 (small sheds far from any airport cost memory and are not seen),
  - fit in the tile: OSM and these together at most MAX_TILE, the smallest outlines dropped first (old Bhuj would have had
    62,000). OSM itself is never cut. At 35,000 Ahmedabad had 49 % more triangles in view on Low than Mumbai, the heaviest
    city before it (4.7 M against 3.2 M); a building there takes 23 vertices, one in Mumbai 17.
They have no tags: class, height and look come from the rules and the region's style card like any untagged OSM building.
Their ids start at FIRST_ID and come from the position, so a rebuild gives the same building.
"""
import numpy as np
import shapely

from building import tags as BT
import common as c

FIRST_ID = BT.FILL_ID
OVERLAP = 0.15
MIN_M2 = 20.0
NEAR_KM, FAR_M2 = 12.0, 60.0
MAX_TILE = 24000


def stable_id(lon7, lat7):
    """Id from a corner in 1e-7 degrees."""
    return FIRST_ID | (int(lon7) & 0x3FFFFFFF) << 28 | (int(lat7) & 0xFFFFFFF)


def clashes(outlines, taken):
    """Bool per outline: more than OVERLAP of it lies on the polygons `taken`."""
    hit = np.zeros(len(outlines), bool)
    if not len(taken) or not len(outlines):
        return hit
    a, b = shapely.STRtree(taken).query(outlines, predicate="intersects")
    share = shapely.area(shapely.intersection(outlines[a], taken[b])) / np.maximum(shapely.area(outlines[a]), 1e-6)
    np.maximum.at(over := np.zeros(len(outlines)), a, share)
    return over > OVERLAP


def polygons(rings):
    """Valid shapely polygons of open rings (an invalid one is repaired)."""
    out = np.array([shapely.Polygon(r) for r in rings], dtype=object)
    bad = ~shapely.is_valid(out)
    out[bad] = shapely.buffer(out[bad], 0.0)
    return out


class Fill:
    def __init__(self, fwd, tiles_ok, regions=None):
        self.tiles, self.stats = {}, {"read": 0, "far small": 0, "on OSM": 0, "on pavement or water": 0,
                                  "over the tile limit": 0, "added": 0}
        for reg in regions if regions is not None else c.REGISTRY.regions:
            if not reg.open_buildings:
                continue
            files = sorted((c.RAW / reg.raw_dir / "open_buildings").glob("*.npz"))
            if not files:
                print(f"WARNING: no open buildings for {reg.id}: run tools/43_open_buildings.py {reg.id}")
            near = np.array([fwd(z[0], z[1]) for z in reg.zones])
            near_m = 1000.0 * reg.open_buildings.get("near_km", NEAR_KM)
            for f in files:
                self._read(np.load(f), fwd, tiles_ok, near, near_m, reg.open_buildings.get("far_m2", FAR_M2))

    def _read(self, z, fwd, tiles_ok, near, near_m, far_m2):
        info, off, pts = z["info"], z["off"], z["pts"]
        if not len(info):
            return
        xy = fwd.many(pts * 1e-7)
        n = np.diff(off)
        cen = np.add.reduceat(xy, off[:-1]) / n[:, None]
        dist = np.min(np.hypot(cen[:, None, 0] - near[None, :, 0], cen[:, None, 1] - near[None, :, 1]), 1)
        big = info[:, 0] >= np.where(dist <= near_m, MIN_M2, far_m2)
        self.stats["read"] += len(info)
        self.stats["far small"] += int((~big).sum())
        tile = np.floor(cen / c.TILE_SIZE).astype(int)
        for k in np.nonzero(big)[0]:
            key = (int(tile[k, 0]), int(tile[k, 1]))
            if key in tiles_ok:
                self.tiles.setdefault(key, []).append((stable_id(*pts[off[k]]), xy[off[k]:off[k + 1]]))

    def add(self, buildings, osm_rings, blocked):
        """Append the packed records to buildings {tile: [bytes]}. osm_rings {tile: [outer ring]} of the OSM buildings;
        blocked: polygons nothing may stand on."""
        tree = shapely.STRtree(blocked) if len(blocked) else None
        for key, items in self.tiles.items():
            polys = polygons([r for _, r in items])
            around = [r for dx in (-1, 0, 1) for dy in (-1, 0, 1) for r in osm_rings.get((key[0] + dx, key[1] + dy), ())]
            on_osm = clashes(polys, polygons(around) if around else np.zeros(0, object))
            on_blocked = np.zeros(len(items), bool)
            if tree is not None:
                on_blocked[tree.query(shapely.centroid(polys), predicate="within")[0]] = True
            self.stats["on OSM"] += int(on_osm.sum())
            self.stats["on pavement or water"] += int((on_blocked & ~on_osm).sum())
            free = np.nonzero(~on_osm & ~on_blocked)[0]
            room = max(MAX_TILE - len(buildings.get(key, ())), 0)
            self.stats["over the tile limit"] += max(len(free) - room, 0)
            if len(free) > room:  # the largest ones, in their old order
                free = np.sort(free[np.argsort(-shapely.area(polys[free]), kind="stable")[:room]])
            for k in free:
                oid, ring = items[k]
                buildings[key].append(BT.pack(BT.Bld(id=oid, rings=[(ring, [])])))
                self.stats["added"] += 1

    def report(self):
        if self.stats["read"]:
            print("open buildings: " + ", ".join(f"{k} {v:,}" for k, v in self.stats.items()) + f" in {len(self.tiles)} tiles")


def pavement(aero_lines, aero_areas, water):
    """Polygons no outline may stand on: aprons and runway areas, runways and taxiways as strips, water with its islands."""
    out = [shapely.Polygon(a["pts"]) for a in aero_areas if len(a["pts"]) >= 4]
    for ln in aero_lines:
        if len(ln["pts"]) >= 2:
            out.append(shapely.LineString(ln["pts"]).buffer(40.0 if ln["kind"] == "runway" else 15.0, cap_style="flat"))
    out += [shapely.Polygon(w["o"], [i for i in w["i"] if len(i) >= 4]) for w in water if len(w["o"]) >= 4]
    out = np.array(out, dtype=object)
    if len(out):
        bad = ~shapely.is_valid(out)
        out[bad] = shapely.buffer(out[bad], 0.0)
    return out
