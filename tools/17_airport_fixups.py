"""Fix airport ground on the generated terrain tiles (levels 0-2), in place.

Both regions (meta.json grid and meta_<region>.json packs). Level 0 is edited and the change
goes to levels 1-2 with 02's [1 2 1] decimation filter. Levels >= 3 (12_outer) are untouched.
Fixes:
1. Levelled airports (LEVELLED: VANM, VOKN, VOSR): the Copernicus DEM predates their cut-and-fill
   (Navi Mumbai: 40 m hill, mudflats, creeks marked as water). Inside the OSM aerodrome polygon:
   one platform height (feathered FEATHER m outside), land class 0. A hill the construction cut away is levelled
   too where it lies past that outline (cut_hills: a hill that pierces a runway strip or transitional surface,
   lowered only; Navi Mumbai's Ulwe hill, up to 90 m high 300-600 m south of the runway, stood beside it).
2. Taxiways: heights under each taxiway (+ shoulder) follow a smoothed centreline profile.
   Copernicus is a surface model and 02 only flattens runways and aprons.
3. Apron ground (apron_flatten.py): stands, gates, aprons, taxilanes and a margin around
   terminals/hangars are levelled to a ground model without buildings and aircraft.
   Applied before the taxiway pass.
4. Land class: water (255) -> 0 on paved surfaces; no trees (1..200 -> 0) inside aerodrome outlines.
5. Field relief (terrain_relief.py), last, over every height tile at levels 0-2: a gentle swell of at most 2 m,
   zero on water and airfields. One ground for the flight model and the drawn terrain.
Originals are kept (airport_fixups_io), so a re-run starts from them. Tiles are replaced
atomically. min/max in the owning meta are updated.

Run after 02, 09, 11, 12, 13, then re-run 09, 14, 16 and 10. ./run.sh does this (step 17).
Usage: 17_airport_fixups.py [--refresh-osm]
"""
import json
import sys

import numpy as np
import shapely
from matplotlib.path import Path as MplPath
from scipy.ndimage import distance_transform_edt, label, median_filter, uniform_filter1d

import apron_flatten
import common as c
import made_from as MF
import terrain_relief
from airport_fixups_io import N, LCN, Tiles, downsample

AERO_CACHE = c.OUT / "osm" / "aerodromes.json"
FEATHER = 200.0      # levelled platform blend distance (m)
TW_SHOULDER = 10.0   # flat margin beyond the taxiway half-width (m)
TW_FEATHER = 60.0    # taxiway blend distance (m)
PAVED_PAD = 15.0     # m beyond the paved half-width that must not be water
# ICAO -> platform elevation (m AMSL) for airports built by cut-and-fill after the DEM epoch
# (Copernicus = TanDEM-X 2011-2015); the DEM still has the old slopes there. NMIA's platform
# was filled to roughly +8 m. Elevations: OurAirports.
LEVELLED = {"VANM": 8.0, "VOKN": 100.6, "VOSR": 61.9}
HILL_ABOVE = 15.0    # m over the platform: hill ground
HILL_REACH = 1500.0  # m from a runway centreline: the farthest a construction cut is assumed to reach
STRIP_HW, TRANS_SLOPE, TRANS_TOP = 140.0, 1.0 / 7.0, 45.0  # ICAO Annex 14 code 4 strip and transitional surface


def aerodromes():
    """OSM aeroway=aerodrome outlines in every region, from every extract (osm_regions.iter_osm), cached in
    osm/aerodromes.json while the OSM files, the regions and this code are the same (made_from.py)."""
    current, done = MF.extract_is_current("17_aerodromes", __file__, AERO_CACHE)
    if current and "--refresh-osm" not in sys.argv:
        return json.loads(AERO_CACHE.read_text())
    import osmium
    import osm_regions as R
    fwd = c.transformer()
    out = []
    proc = lambda path: (osmium.FileProcessor(str(path)).with_locations().with_areas()
                         .with_filter(osmium.filter.TagFilter(("aeroway", "aerodrome"))))
    for o in R.iter_osm(proc, R.region_filter()):
        if not o.is_area():
            continue
        for ring in o.outer_rings():
            ll = [(n.location.lon, n.location.lat) for n in ring if n.location.valid()]
            if len(ll) >= 4:
                out.append({"icao": o.tags.get("icao", ""), "name": o.tags.get("name", ""),
                            "pts": [[round(v, 1) for v in fwd(*p)] for p in ll]})
    AERO_CACHE.write_text(json.dumps(out))
    done()
    return out


def tiles_over(lo, hi, size):
    return [(tx, ty) for ty in range(int(np.floor(lo[1] / size)), int(np.floor(hi[1] / size)) + 1)
            for tx in range(int(np.floor(lo[0] / size)), int(np.floor(hi[0] / size)) + 1)]


def near_lines(rw, lo, hi):
    """Runway centrelines and taxiway polylines (with widths) touching the box."""
    inb = lambda p: lo[0] <= p[0] <= hi[0] and lo[1] <= p[1] <= hi[1]
    rwys = [([(e["x"], e["y"]) for e in r["ends"]], r["width"]) for r in rw["runways"]]
    twys = [([tuple(p[:2]) for p in t["pts"]], min(t["width"], 23.0)) for t in rw["taxiways"]]
    keep = lambda ls: [(p, w) for p, w in ls if len(p) >= 2 and any(inb(q) for q in p)]
    return keep(rwys), keep(twys)


class Mosaic:
    """Level-0 heights around one aerodrome, origin on a level-2 corner so that 2x
    decimation stays on the level-1/2 sample lattices."""

    def __init__(self, tiles, lo, hi):
        s2 = c.TILE_SIZE * 4
        self.x0, self.y0 = np.floor(lo / s2) * s2
        self.lo, self.hi = lo, hi
        # whole level-2 tiles, so every level-1/2 tile over the airport fits in the mosaic
        nx, ny = (int(v) * 4 for v in np.ceil((hi - (self.x0, self.y0)) / s2))
        self.h = np.zeros((ny * N + 1, nx * N + 1))
        for j in range(ny):
            for i in range(nx):
                a = tiles.read_h(0, int(self.x0 / c.TILE_SIZE) + i, int(self.y0 / c.TILE_SIZE) + j)
                if a is not None:
                    self.h[j * N:(j + 1) * N + 1, i * N:(i + 1) * N + 1] = a
        xs = self.x0 + np.arange(self.h.shape[1]) * c.DEM_RES
        ys = self.y0 + np.arange(self.h.shape[0]) * c.DEM_RES
        self.X, self.Y = np.meshgrid(xs, ys)
        self.tgt = self.h.copy()
        self.w = np.zeros(self.h.shape)

    def sample(self, x, y, grid=None):
        """Nearest sample of grid (default: the heights) on this mosaic's lattice."""
        i = np.clip(np.round((x - self.x0) / c.DEM_RES).astype(int), 0, self.h.shape[1] - 1)
        j = np.clip(np.round((y - self.y0) / c.DEM_RES).astype(int), 0, self.h.shape[0] - 1)
        return (self.h if grid is None else grid)[j, i]

    def blend(self, geom, dist_flat, feather, target_fn):
        """Pull samples within dist_flat (+feather) of geom towards target_fn(points)."""
        b = np.array(geom.bounds) + [-dist_flat - feather, -dist_flat - feather, dist_flat + feather, dist_flat + feather]
        win = (self.X >= b[0]) & (self.X <= b[2]) & (self.Y >= b[1]) & (self.Y <= b[3])
        if not win.any():
            return
        pts = shapely.points(self.X[win], self.Y[win])
        d = shapely.distance(geom, pts)
        t = np.clip(1 - (d - dist_flat) / feather, 0, 1)
        t = t * t * (3 - 2 * t)
        sub_w, sub_t = self.w[win], self.tgt[win]
        better = t > sub_w
        sub_t[better] = target_fn(pts[better])
        sub_w[better] = t[better]
        self.w[win], self.tgt[win] = sub_w, sub_t

    def commit(self, tiles, mask_keep):
        self.w[mask_keep] = 0.0
        deltas = [(self.tgt - self.h) * self.w]
        for _ in range(2):
            deltas.append(downsample(deltas[-1]))
        n = 0
        for level, d in enumerate(deltas):
            size, res = c.TILE_SIZE * 2 ** level, c.DEM_RES * 2 ** level
            for tx, ty in tiles_over(self.lo, self.hi, size):
                i0, j0 = round((tx * size - self.x0) / res), round((ty * size - self.y0) / res)
                if i0 < 0 or j0 < 0 or j0 + N + 1 > d.shape[0] or i0 + N + 1 > d.shape[1]:
                    continue
                dd = d[j0:j0 + N + 1, i0:i0 + N + 1]
                a = tiles.read_h(level, tx, ty)
                if a is None or np.abs(dd).max() < 0.05:
                    continue
                tiles.write_h(level, tx, ty, a + dd)
                n += 1
        return n


def taxiway_profile(m, line):
    """Centreline heights every 15 m, median (~135 m) then mean (~75 m) filtered."""
    s = np.arange(0.0, line.length + 15.0, 15.0)
    p = shapely.line_interpolate_point(line, np.minimum(s, line.length))
    h = m.sample(shapely.get_x(p), shapely.get_y(p))
    if len(h) >= 3:
        h = uniform_filter1d(median_filter(h, size=min(9, len(h)), mode="nearest"), size=min(5, len(h)), mode="nearest")
    return lambda pts: np.interp(shapely.line_locate_point(line, pts), s, h)


def cut_hills(m, rwys, elev):
    """Levelled airports: ground over elev + HILL_ABOVE that pierces a runway strip or its transitional surface
    (a DEM older than the airport) is cut to elev with the rest of its hill up to HILL_REACH from the runway,
    feathered FEATHER m. Real hills that stay clear of those surfaces are kept. Returns the cut mask."""
    cut = np.zeros(m.h.shape, bool)
    for pts, _w in rwys:
        line = shapely.LineString(pts)
        b = np.array(line.bounds) + [-HILL_REACH, -HILL_REACH, HILL_REACH, HILL_REACH]
        win = (m.X >= b[0]) & (m.X <= b[2]) & (m.Y >= b[1]) & (m.Y <= b[3])
        d = np.full(m.h.shape, np.inf)
        d[win] = shapely.distance(line, shapely.points(m.X[win], m.Y[win]))
        high = (m.h > elev + HILL_ABOVE) & (d <= HILL_REACH)
        ols = elev + np.minimum(np.maximum(d - STRIP_HW, 0.0) * TRANS_SLOPE, TRANS_TOP)
        lab = label(high)[0]
        cut |= np.isin(lab, lab[high & (m.h > ols) & (d < STRIP_HW + TRANS_TOP / TRANS_SLOPE)])
    if cut.any():
        t = np.clip(1 - distance_transform_edt(~cut) * c.DEM_RES / FEATHER, 0, 1)
        t = t * t * (3 - 2 * t)
        better = (t > m.w) & (m.h > elev)  # a cut only lowers: valleys around it keep their ground
        m.tgt[better], m.w[better] = elev, t[better]
    return cut


def fix_heights(tiles, ad, rw, ops):
    """Returns (height tiles patched, taxiways, apron samples, hill) with hill = (mosaic, cut mask) or None."""
    poly = np.asarray(ad["pts"], float)
    lo, hi = poly.min(0) - FEATHER - 500, poly.max(0) + FEATHER + 500
    rwys, twys = near_lines(rw, lo, hi)
    elev = LEVELLED.get(ad["icao"])
    if elev is not None and rwys:  # a cut hill may reach past the outline
        ends = np.array([p for pts, _w in rwys for p in pts], float)
        lo = np.minimum(lo, ends.min(0) - HILL_REACH - FEATHER)
        hi = np.maximum(hi, ends.max(0) + HILL_REACH + FEATHER)
    m = Mosaic(tiles, lo, hi)
    nz, hill = 0, None
    if elev is not None:
        m.blend(shapely.Polygon(poly), 0.0, FEATHER, lambda pts: np.full(len(pts), elev))
        cut = cut_hills(m, rwys, elev)
        hill = (m, cut) if cut.any() else None
    else:
        nz = apron_flatten.level(m, poly, ops)  # before the taxiways: wins where weights tie
        for pts, w in twys:
            line = shapely.LineString(pts)
            if line.length > 1.0:
                m.blend(line, w / 2 + TW_SHOULDER, TW_FEATHER, taxiway_profile(m, line))
    keep = np.zeros(m.h.shape, bool)
    if elev is None:  # 02 made runways exact (least-squares line): never touch them
        for pts, w in rwys:
            keep |= shapely.distance(shapely.LineString(pts), shapely.points(m.X, m.Y)) < w / 2 + 20.0
    return m.commit(tiles, keep), len(twys), nz, hill


def paved_polys(rw, lo, hi):
    """Paved surfaces in the box: runway/taxiway strips as quads, OSM aprons as polygons."""
    rwys, twys = near_lines(rw, lo, hi)
    out = []
    for pts, w in rwys + twys:
        for a, b in zip(pts, pts[1:]):
            a, b = np.asarray(a, float), np.asarray(b, float)
            u = (b - a) / (np.hypot(*(b - a)) or 1)
            n = np.array([-u[1], u[0]]) * (w / 2 + PAVED_PAD)
            u = u * PAVED_PAD
            out.append(np.array([a - u + n, b + u + n, b + u - n, a - u - n]))
    aw = json.loads((c.OUT / "osm" / "aeroways.json").read_text())
    out += [np.asarray(a["pts"], float) for a in aw["areas"] if a["kind"] == "apron"
            and lo[0] <= a["pts"][0][0] <= hi[0] and lo[1] <= a["pts"][0][1] <= hi[1]]
    return out


def fix_landclass(tiles, ad, rw, hill=None):
    """Every existing land-class tile at levels 0-2 gets the same per-pixel rules (the corridor
    has none at level 0). Coarser levels are not re-derived from finer ones. A cut hill (fix_heights)
    is bare ground: no trees."""
    poly = np.asarray(ad["pts"], float)
    lo, hi = poly.min(0) - 500, poly.max(0) + 500
    if hill is not None:
        hm, cut = hill
        lo = np.minimum(lo, [hm.X[cut].min(), hm.Y[cut].min()])
        hi = np.maximum(hi, [hm.X[cut].max(), hm.Y[cut].max()])
    paved = paved_polys(rw, lo, hi)
    levelled = ad["icao"] in LEVELLED
    ha = [0.0, 0.0, 0.0]
    for level in (0, 1, 2):
        size = c.TILE_SIZE * 2 ** level
        px = size / LCN
        for tx, ty in tiles_over(lo, hi, size):
            a = tiles.read_lc(level, tx, ty)
            if a is None:
                continue
            X, Y = np.meshgrid(tx * size + (np.arange(LCN) + 0.5) * px,
                               ty * size + size - (np.arange(LCN) + 0.5) * px)  # row 0 = north
            xy = np.c_[X.ravel(), Y.ravel()]
            inside = lambda p: MplPath(p).contains_points(xy).reshape(X.shape)
            m = inside(poly) & ((a != 0) if levelled else ((a > 0) & (a < 255)))
            for p in paved:
                m |= inside(p) & (a == 255)
            if hill is not None:
                m |= (a > 0) & (a < 255) & hm.sample(X, Y, cut)
            if m.any():
                a[m] = 0
                ha[level] += float(m.sum()) * px * px / 1e4
                tiles.write_lc(level, tx, ty, a)
    return max(ha)


def main():
    tiles = Tiles()
    print(tiles.prepare())
    rw = json.loads((c.OUT / "runways.json").read_text())
    ops = apron_flatten.Ops()
    try:
        ads = aerodromes()
        for ad in ads:
            name = ad["icao"] or ad["name"]
            n, ntw, nz, hill = fix_heights(tiles, ad, rw, ops)
            what = f"levelled to {LEVELLED[ad['icao']]} m" if ad["icao"] in LEVELLED else \
                f"{nz * c.DEM_RES ** 2 / 1e4:.1f} ha of apron levelled, {ntw} taxiways smoothed"
            if hill is not None:
                what += f" ({hill[1].sum() * c.DEM_RES ** 2 / 1e4:.1f} ha of hill cut)"
            print(f"{name}: {what}, {n} height tiles patched (levels 0-2)")
            ha = fix_landclass(tiles, ad, rw, hill)
            if ha > 0:
                print(f"{name}: land class fixed on {ha:.1f} ha")
        print(f"field relief: {terrain_relief.apply(tiles, ads, rw)} height tiles patched (levels 0-2)")
    finally:
        tiles.save()  # also after an error: state and tiles stay consistent
    print(f"{len(tiles.files)} tiles written; now re-run 09_runways.py, 14_ils.py, 16_terminal_models.py and 10_buildings.py")


if __name__ == "__main__":
    main()
