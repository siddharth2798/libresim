"""OSM building footprints -> per-tile 3D building meshes for Godot.

Input:  data/processed/osm/buildings/<tx>_<ty>.bin (04_osm_extract.py, BFP2 or the old layout; every outer
        ring is built, building:part records are skipped until B3), osm/landuse/, terrain/wc/0/ (class
        context, building_context.py), level-0 DEM tiles
        (tiles without them are skipped; re-run after 02), roof colours from
        data/raw/imagery/s2.tif (10 m, Mumbai-Pune) or data/raw/imagery/corridor/s2_corridor.vrt
        (20 m, Konkan-Kerala).
Output: data/processed/buildings/<tx>_<ty>.bin (gzip) = b"BLD3", u32 nverts, u32 nidx,
        nverts * f32 xyz (tile-local render axes: x = east - tile_x0, y = height AMSL,
          z = -(north - tile_y0)),
        nverts * u8 rgba (CUSTOM0: rgb = roof colour, a = pid << 2 | roof type),
        nverts * u8 rgba (CUSTOM1: wall height cm lo/hi, parapet band / rooftop kind,
          wall height fraction),
        nidx * u32 indices (walls, parapet, flat or pitched roofs, domes, rooftop boxes and tanks).
        Layout: see building_geom.py (BLD3 = BLD2 + class in the low 4 bits of the wall height).
        The game still reads BLD2 and the old BLD1 (no CUSTOM1).
        data/processed/buildings/<tx>_<ty>.col (gzip) for collisions: b"COL1", u32 count, then
        per building u16 n, f32 base, f32 top, n * (f32 east, f32 north) world metres.
Footprints in terminals/landmarks.json (16_terminal_models.py) are skipped in the mesh but kept
in .col: they are drawn as landmark terminal models.
Classes and heights: building_class.py (tags, footprint, land use, WorldCover built-up, footprint
coverage, OSM aerodrome outlines in osm/aerodromes.json; tables in ref/building_classes.json); OSM
height / building:levels when tagged. Prints a per-tile vertex budget summary. Researched terminals (tools/ref/terminals_reference.json
via terminal_ref.py, matched to terminals/<ICAO>.json) take the reference height and roof colour
and a terminal look (roof type 2, see building_geom.py).
"""
import gzip
import json
import math
import os
import struct
import sys
from concurrent.futures import ProcessPoolExecutor

import mapbox_earcut as earcut
import numpy as np
from osgeo import gdal

import building_class as bc
import building_context as bx
import building_geom as bg
import building_roofs as br
import building_stats
import building_tags as BT
import common as c
import osm_regions as R
import terminal_ref

gdal.UseExceptions()
SRC = c.OUT / "osm" / "buildings"
DST = c.OUT / "buildings"
MIN_AREA = 20.0
SIMPLIFY = 0.6  # m, Douglas-Peucker
GRID = R.grid_tiles()  # tiles of the grid regions: imagery that is always there, no "imagery gap" check


def dp(pts, eps):
    if len(pts) < 4:
        return pts
    a, b = pts[0], pts[-1]
    d = b - a
    L = np.hypot(*d) or 1e-9
    dist = np.abs(d[0] * (pts[:, 1] - a[1]) - d[1] * (pts[:, 0] - a[0])) / L
    k = int(np.argmax(dist))
    if dist[k] > eps:
        return np.vstack([dp(pts[:k + 1], eps)[:-1], dp(pts[k:], eps)])
    return np.vstack([a, b])


def simplify(ring):
    if len(ring) <= 4:
        return ring
    # split the closed ring at the farthest point so DP has two open chains
    k = int(np.argmax(np.hypot(*(ring - ring[0]).T)))
    p = np.vstack([dp(ring[:k + 1], SIMPLIFY)[:-1], dp(np.vstack([ring[k:], ring[:1]]), SIMPLIFY)[:-1]])
    return p if len(p) >= 3 else ring


def area(p):
    x, y = p[:, 0], p[:, 1]
    return 0.5 * (np.dot(x, np.roll(y, -1)) - np.dot(y, np.roll(x, -1)))


def footprints(path):
    """[(Bld, ring index, CCW simplified outer ring, area, centroid)] of a footprint tile; parts skipped."""
    out = []
    for b in BT.read_tile(path):
        if b.part:
            continue  # building:part volumes: B3 (massing)
        for k, (outer, _inners) in enumerate(b.rings):
            if len(outer) < 3:
                continue
            ring = simplify(outer)
            a = area(ring)
            if abs(a) < MIN_AREA:
                continue
            ring = ring if a > 0 else ring[::-1]  # CCW seen from above
            out.append((b, k, ring, abs(a), ring.mean(0)))
    return out


def classify_tile(tx, ty, items):
    """[(class, height m)] per footprint, from tags, footprint and the tile's land-use context."""
    if not items:
        return []
    ctx = bx.TileContext(tx, ty, [it[4] for it in items], [it[3] for it in items])
    grid = (tx, ty) in GRID
    out = []
    for k, (b, ri, ring, a, (cx, cy)) in enumerate(items):
        f = bc.Features(area=a, aspect=bx.aspect(ring), corners=len(ring), landuse=int(ctx.landuse[k]),
                        builtup=float(ctx.builtup[k]), cover=float(ctx.cover[k]), airfield=on_airfield(cx, cy),
                        grid=grid, cx=float(cx), cy=float(cy), key=bc.building_key(b.id, ri, cx, cy))
        cls = bc.classify(b, f)
        out.append((cls, bc.height(cls, b, f)))
    return out


class Heights:
    def __init__(self, tx, ty):
        meta = json.loads((c.OUT / "terrain" / "meta.json").read_text())
        self.n = meta["tile_n"]
        p = c.OUT / "terrain" / "h" / "0" / f"{tx}_{ty}.r16"
        self.a = (np.fromfile(p, "<u2").reshape(self.n + 1, self.n + 1) * meta["h_scale"] + meta["h_offset"]
                  if p.exists() else np.zeros((self.n + 1, self.n + 1)))
        self.x0, self.y0 = tx * c.TILE_SIZE, ty * c.TILE_SIZE

    def at(self, x, y):
        fx = np.clip((x - self.x0) / c.DEM_RES, 0, self.n - 1e-6)
        fy = np.clip((y - self.y0) / c.DEM_RES, 0, self.n - 1e-6)
        i, j = fx.astype(int), fy.astype(int)
        u, v = fx - i, fy - j
        a = self.a
        return (a[j, i] * (1 - u) + a[j, i + 1] * u) * (1 - v) + (a[j + 1, i] * (1 - u) + a[j + 1, i + 1] * u) * v


def roof_colours(tx, ty):
    """(rgb image, metres per pixel) for a level-0 tile; both sources are in the world TM."""
    x0, y0, s = tx * c.TILE_SIZE, ty * c.TILE_SIZE, c.TILE_SIZE
    reg = c.REGISTRY[R.tile_region(tx, ty)]
    src, res = c.RAW / reg.img_source, reg.img_res_m
    n = int(s / res)
    ds = gdal.Translate("", str(src), format="MEM", projWin=[x0, y0 + s, x0 + s, y0], width=n, height=n)
    return np.dstack([ds.GetRasterBand(b).ReadAsArray() for b in (1, 2, 3)]), res


def landmark_paths():
    """Footprints replaced by landmark terminal models (16_terminal_models.py)."""
    f = c.OUT / "terminals" / "landmarks.json"
    if not f.exists():
        return []
    from matplotlib.path import Path
    return [Path(np.asarray(r)) for rings in json.loads(f.read_text()).values() for r in rings]


LANDMARKS = landmark_paths()


def is_landmark(ring, cx, cy):
    """Is this (CCW) footprint drawn by a landmark terminal model? Its vertex mean is inside a
    landmark ring, or (concave footprints, e.g. VABB T1) 3/4 of the points 0.5 m inside its edge
    midpoints are. Same rule as game/world/building_collision.gd make_tile()."""
    if not LANDMARKS:
        return False
    if any(lp.contains_point((cx, cy)) for lp in LANDMARKS):
        return True
    e = np.roll(ring, -1, 0) - ring
    n = np.hypot(e[:, 0], e[:, 1])
    ok = n > 1.0
    if not ok.any():
        return False
    mid = (ring + e * 0.5)[ok]
    inward = np.stack([-e[ok, 1], e[ok, 0]], 1) / n[ok, None] * 0.5  # left of a CCW edge = inside
    pts = mid + inward
    inside = np.zeros(len(pts), bool)
    for lp in LANDMARKS:
        inside |= lp.contains_points(pts)
    return inside.mean() >= 0.75


def airfield_paths():
    """OSM aerodrome outlines (17_airport_fixups.py caches them in osm/aerodromes.json)."""
    f = c.OUT / "osm" / "aerodromes.json"
    if not f.exists():
        return []
    from matplotlib.path import Path
    out = []
    for a in json.loads(f.read_text()):
        if len(a["pts"]) >= 3:
            p = np.asarray(a["pts"])
            out.append((p.min(0), p.max(0), Path(p)))
    return out


AIRFIELDS = airfield_paths()


def on_airfield(x, y):
    return any(lo[0] <= x <= hi[0] and lo[1] <= y <= hi[1] and pa.contains_point((x, y)) for lo, hi, pa in AIRFIELDS)


TERMINAL_REF = terminal_ref.terminal_overrides()


def terminal_override(x, y):
    """(height, roof rgb or None, facade look) of the researched terminal whose OSM footprint holds (x, y), else None."""
    return next(((h, col, look) for pa, h, col, look in TERMINAL_REF if pa.contains_point((x, y))), None)


def imagery_to_srgb(rgb):
    """An imagery roof colour as the sRGB colour the ordinary roof shading shows (pow 0.8 x 1.35,
    taken as linear). Terminal roofs are stored in sRGB and linearised by the shader."""
    lin = np.clip((rgb / 255.0) ** 0.8 * 1.35, 0.0, 1.0)
    return np.round(np.where(lin <= 0.0031308, lin * 12.92, 1.055 * lin ** (1 / 2.4) - 0.055) * 255).astype(int)


def write_atomic(path, data):
    """Temp file + rename: a running game never reads a half-written tile."""
    tmp = path.with_name(path.name + ".tmp")
    tmp.write_bytes(data)
    os.replace(tmp, path)


def build_tile(path):
    tx, ty = map(int, path.stem.split("_"))
    if not (c.OUT / "terrain" / "h" / "0" / f"{tx}_{ty}.r16").exists():
        return path.stem, -1, 0  # heights not generated yet
    hts = Heights(tx, ty)
    img, res = roof_colours(tx, ty)
    npx = img.shape[0] - 1
    x0, y0 = hts.x0, hts.y0
    acc = bg.Acc()
    colrec = []
    pitch_prob = c.REGISTRY[R.tile_region(tx, ty)].roof_pitch_prob  # share of pitched house roofs: Konkan / Kerala 0.75, cities 0.3 (building_roofs.choose)
    items = footprints(path)
    for (b, _ri, ring, a, (cx, cy)), (cls, h) in zip(items, classify_tile(tx, ty, items)):
        n = len(ring)
        base = float(hts.at(ring[:, 0], ring[:, 1]).min()) - 0.3
        pi = int(np.clip((cx - x0) / res, 0, npx))
        pj = int(np.clip((y0 + c.TILE_SIZE - cy) / res, 0, npx))
        rgb = img[pj, pi].astype(int)
        if (tx, ty) not in GRID and not rgb.any():  # corridor imagery gap
            rgb = np.array([150, 140, 130])
        term = None
        if (ov := terminal_override(cx, cy)) is not None:  # researched terminal: reference height, roof, facade
            h, rgb, term = ov[0], imagery_to_srgb(rgb) if ov[1] is None else ov[1], ov[2]
        style = int((math.sin(cx * 3.1 + cy * 7.7) * 9999.0) % 1.0 * 255)
        rise = 0.0
        if not is_landmark(ring, cx, cy):  # else drawn by the landmark terminal model (still collides)
            def rnd(k, cx=cx, cy=cy):
                return (math.sin(cx * 12.9898 + cy * 78.233 + k * 37.719) * 43758.5453) % 1.0
            roof = br.choose(bc.CLASS_NAMES[cls], b, ring, a, pitch_prob, rnd)  # B2 roof form, None = flat
            rise = bg.add_building(acc, ring, x0, y0, base, h, rgb, style >> 2, rnd, roof, a, term, cls)
        colrec.append(struct.pack("<Hff", n, base, base + h + rise) + ring.astype("<f4").tobytes())
    if not acc.pos:
        return path.stem, 0, 0
    p = np.asarray(acc.pos, "<f4")
    ix = np.asarray(acc.idx, "<u4")
    data = (b"BLD3" + struct.pack("<II", len(p), len(ix)) + p.tobytes() + np.asarray(acc.c0, np.uint8).tobytes()
            + np.asarray(acc.c1, np.uint8).tobytes() + ix.tobytes())
    write_atomic(DST / f"{path.stem}.bin", gzip.compress(data, 6))
    cdata = b"COL1" + struct.pack("<I", len(colrec)) + b"".join(colrec)
    write_atomic(DST / f"{path.stem}.col", gzip.compress(cdata, 6))
    return path.stem, len(p), len(ix)


def main():
    DST.mkdir(parents=True, exist_ok=True)
    files = sorted(SRC.glob("*.bin"))
    for reg in c.REGISTRY.corridors:  # a missing grid imagery file stays a hard error, as before
        src =c.RAW / reg.img_source
        if not src.exists():
            print(f"WARNING: {src} missing: {reg.id} tiles skipped")
            files = [f for f in files if R.tile_region(*map(int, f.stem.split("_"))) != reg.id]
    tv, skipped = 0, []
    with ProcessPoolExecutor(int(sys.argv[1]) if len(sys.argv) > 1 else 12) as ex:
        for name, nv, ni in ex.map(build_tile, files):
            if nv < 0:
                skipped.append(name)
            else:
                tv += nv
    size = sum(f.stat().st_size for f in DST.glob("*.bin"))
    size_c = sum(f.stat().st_size for f in DST.glob("*.col"))
    print(f"tiles {len(files) - len(skipped)}, vertices {tv}, meshes {size / 1e6:.0f} MB, collision {size_c / 1e6:.0f} MB")
    building_stats.report_dir(DST)  # per-tile vertex budget and class shares
    if skipped:
        print(f"SKIPPED {len(skipped)} tiles: no level-0 heights yet in terrain/h/0 (corridor terrain from 02); "
              f"re-run 10_buildings.py once they exist. e.g. {' '.join(sorted(skipped)[:8])}")


if __name__ == "__main__":
    main()
