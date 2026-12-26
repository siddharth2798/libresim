"""OSM building footprints -> per-tile 3D building meshes for Godot.

Input:  data/processed/osm/buildings/<tx>_<ty>.bin (04_osm_extract.py, BFP2 or the old layout; every outer
        ring is built, building:part volumes replace a parent they cover), osm/structures/ (tagged
        chimneys, tanks, silos, cooling and water towers, canopies: building/structure_mesh.py), osm/landuse/, terrain/wc/0/ (class
        context, building/context.py), level-0 DEM tiles
        (tiles without them are skipped; re-run after 02), roof colours from
        data/raw/imagery/s2.tif (10 m, Mumbai-Pune) or data/raw/imagery/corridor/s2_corridor.vrt
        (20 m, Konkan-Kerala).
Output: data/processed/buildings/<tx>_<ty>.bin (gzip) = b"BLD4", u32 nverts, u32 nidx,
        nverts * f32 xyz (tile-local render axes: x = east - tile_x0, y = height AMSL,
          z = -(north - tile_y0)),
        nverts * u8 rgba (CUSTOM0: rgb = roof colour, a = pid << 2 | roof type),
        nverts * u8 rgba (CUSTOM1: wall height cm lo/hi, parapet band / rooftop kind,
          wall height fraction),
        nidx * u32 indices (walls, parapet, flat or pitched roofs, domes, rooftop boxes and tanks).
        Layout: see building/geom.py (BLD3 = BLD2 + class in the low 4 bits of the wall height; BLD4 = BLD3 +
        colour set in bits 4-5, religion in a place of worship's pid, roof type 3 = tagged roof:colour).
        The game still reads BLD2 and the old BLD1 (no CUSTOM1). After the indices: b"LOOK", u8 regional look
        (game/world/building_looks.json index); older games stop reading before it.
        data/processed/buildings/<tx>_<ty>.col (gzip) for collisions: b"COL1", u32 count, then
        per building u16 n, f32 base, f32 top, n * (f32 east, f32 north) world metres.
Footprints in terminals/landmarks.json (16_terminal_models.py) are skipped in the mesh but kept
in .col: they are drawn as landmark terminal models.
Classes and heights: building/classes.py (tags, footprint, land use, WorldCover built-up, footprint
coverage, OSM aerodrome outlines in osm/aerodromes.json; tables in ref/building_classes.json); OSM
height / building:levels when tagged. Prints a per-tile vertex budget summary. Researched terminals (tools/ref/terminals_reference.json
via terminal/ref.py, matched to terminals/<ICAO>.json) take the reference height and roof colour
and a terminal look (roof type 2, see building/geom.py).
Untagged (class-rule) heights are capped under the runways' approach and transitional surfaces (building/ols.py,
reads runways.json from 09_runways.py). Near the AIP aerodromes the published obstacles (tools/ref/obstacles_aip.json) set
heights and add masts, stacks and blocks (building/aip_tops.py); their red lights go to data/processed/obstacles.json.
"""
import gzip
import json
import math
import os
import struct
import sys
from concurrent.futures import ProcessPoolExecutor

import numpy as np
from osgeo import gdal

from building import aip_tops as AT
from building import classes as bc
from building import clutter as cl
from building import context as bx
from building import footprints as bf
from building import geom as bg
from building import landmarks as BL
from building import massing as bm
from building import mast_mesh, obstacle_lights, shapes as bs
from building import ols as OLS
from building import roofs as br
from building import stats as building_stats
from building import styles as BS
import common as c
import osm_regions as R
from building import structure_mesh as sm
from building import structure_tags as ST
from terminal import ref as terminal_ref

gdal.UseExceptions()
SRC = c.OUT / "osm" / "buildings"
SRC_ST = c.OUT / "osm" / "structures"
DST = c.OUT / "buildings"
AIP_REF = c.ROOT / "tools" / "ref" / "obstacles_aip.json"
GRID = R.grid_tiles()  # tiles of the grid regions: imagery that is always there, no "imagery gap" check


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


def tagged_rgb(argb):
    """(r, g, b) of a tagged OSM colour (0xFFRRGGBB from building_tags.colour), else None."""
    return (argb >> 16 & 255, argb >> 8 & 255, argb & 255) if argb >> 24 == 255 else None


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


def tagged_h(b):
    """True when OSM gives the building's height (height / building:levels): a real height, never capped."""
    t = b.tagged_height()
    return t is not None and 2.0 <= t <= bc.MAX_TAGGED_H


def build_tile(path):
    tx, ty = map(int, path.stem.split("_"))
    if not (c.OUT / "terrain" / "h" / "0" / f"{tx}_{ty}.r16").exists():
        return path.stem, -1, 0, []  # heights not generated yet
    hts = Heights(tx, ty)
    img, res = roof_colours(tx, ty)
    x0, y0 = hts.x0, hts.y0
    card = BS.style_for(R.tile_region(tx, ty), y0 + c.TILE_SIZE * 0.5, x0 + c.TILE_SIZE * 0.5)  # B5 region style card
    acc = bg.Acc()
    cells, shapes, vols = cl.Cells(x0, y0), bs.Shapes(x0, y0), []  # vols: collision (ring, z bottom, z top)
    pitch_prob = card.pitch_prob  # share of pitched house roofs (building_roofs.choose)
    items, parts = bf.footprints(path) if path.exists() else ([], [])  # a tile may hold structures only
    aip = AT.plan(AT.cached(AIP_REF, c.OUT), items := BL.clear(items, BL.in_tile(x0, y0)), hts.at, x0, y0, c.TILE_SIZE)  # V11: the AIP's real obstacles
    items = items + aip.blocks
    near = OLS.tile_runways(OLS.cached(c.OUT / "runways.json"), x0, y0, c.TILE_SIZE)  # surfaces over this tile
    by_parent, covered, _alone = bf.assign_parts(items, parts)  # parts outside any building are not drawn
    crowd = bx.crowding([f.ring for f in items])  # B4b ambient occlusion level per footprint
    classes = bf.classify(tx, ty, items, (tx, ty) in GRID, on_airfield, card)
    marks = BL.match(BL.in_tile(x0, y0), [f.ring for f in items])  # B5 researched landmarks on their footprints
    for k, (f, (cls, h)) in enumerate(zip(items, classes)):
        b, ring, a, (cx, cy) = f.b, f.ring, f.area, f.c
        base = float(hts.at(ring[:, 0], ring[:, 1]).min()) - 0.3
        rgb = bx.roof_sample(img, res, x0, y0, ring, cx, cy)
        if (tx, ty) not in GRID and not rgb.any():  # corridor imagery gap
            rgb = np.array([150, 140, 130])
        term = None
        if (ov := terminal_override(cx, cy)) is not None:  # researched terminal: reference height, roof, facade
            h, rgb, term = ov[0], imagery_to_srgb(rgb) if ov[1] is None else ov[1], ov[2]
        elif k not in marks and k not in covered and (not tagged_h(b) or aip.beats(k, base + h)):  # V10 surfaces, V11 AIP
            cls, h = aip.apply(k, cls, OLS.cap(h, base, OLS.ring_limit(near, ring)), base)
        style = int((math.sin(cx * 3.1 + cy * 7.7) * 9999.0) % 1.0 * 255)
        pid = bc.pid_of(style >> 2, crowd[k], b.religion if bc.CLASS_NAMES[cls] == "worship" else None)
        look = cls | (card.legacy_region << 4)  # BLD4: class and the older games' colour set in the wall-height field
        rcol, wcol = (tagged_rgb(b.rcol), tagged_rgb(b.bcol))  # OSM roof:colour, building:colour or None
        col = [(ring, base, base + h)]
        def rnd(j, cx=cx, cy=cy):
            return (math.sin(cx * 12.9898 + cy * 78.233 + j * 37.719) * 43758.5453) % 1.0
        if k in marks:  # a researched landmark: its recipe instead of the generic building (B5)
            col = BL.build_all(acc, marks[k], ring, x0, y0, base, pid, look, rnd, hts.at)
        elif k in covered:  # drawn as its building:part volumes (B3); its own ring still collides
            for p in by_parent[k]:
                lo, hi = bf.part_span(p, h)
                roof = br.choose(bc.CLASS_NAMES[cls], p.b, p.ring, p.area, 0.0, rnd)  # tagged roof shapes only
                rise = bg.add_building(acc, p.ring, x0, y0, base + lo, hi - lo, rgb, pid, rnd, roof, p.area,
                                       None, look, z0=base, clutter=False, wall_rgb=wcol)
                col.append((p.ring, base + lo, base + hi + rise))
        elif not is_landmark(ring, cx, cy):  # else drawn by the landmark terminal model (still collides)
            roof = br.choose(bc.CLASS_NAMES[cls], b, ring, a, pitch_prob, rnd, card)  # B2 roof form, None = flat
            v0 = len(acc.pos)
            _rise, col = bm.build(acc, ring, x0, y0, base, h, rgb, pid, rnd, roof, a, term, look,
                                  bc.CLASS_NAMES[cls], f.holes, rcol, None if term else wcol)
            if term is None:  # near-detail clutter on the top section (.det)
                cl.add(cells, bc.CLASS_NAMES[cls], col[-1][0], a, base, h, rnd, roof is None,
                       holes=f.holes, facades=len(col) == 1)
                if not f.holes and len(col) == 1 and len(acc.pos) > v0:  # verandah, upper room (near only)
                    bs.add(shapes, card, bc.CLASS_NAMES[cls], ring, a, base, h, roof, crowd[k], rnd, acc.c0[v0], acc.c1[v0])
        vols += col
    vols += BL.build_standalone(acc, BL.in_tile(x0, y0), marks, hts.at, x0, y0, bc.CLS["institution"] | (card.legacy_region << 4))
    for s in AT.structures(aip, ST.read_tile(SRC_ST / path.name), hts.at):  # B3b tagged (building/structure_mesh.py), AIP
        vols += sm.build(acc, s, hts.at, x0, y0)
    for t in AT.thin(aip, vols, hts.at):  # the AIP's masts, pylons and poles
        vols += mast_mesh.build(acc, t, x0, y0)
    if vols:  # also for a tile of landmark footprints only (they collide though drawn by their models)
        write_atomic(DST / f"{path.stem}.col", gzip.compress(obstacle_lights.pack_col(vols), 6))
    det = DST / f"{path.stem}.det"
    if cells.cells or shapes.groups:
        write_atomic(det, gzip.compress(cl.pack(cells)[0] + bs.pack(shapes, card.palette), 6))
    elif det.exists():
        det.unlink()
    names = [m.name for m in marks.values()]
    if not acc.pos:
        return path.stem, 0, 0, names
    p, ix = np.asarray(acc.pos, "<f4"), np.asarray(acc.idx, "<u4")
    data = (b"BLD4" + struct.pack("<II", len(p), len(ix)) + p.tobytes() + np.asarray(acc.c0, np.uint8).tobytes()
            + np.asarray(acc.c1, np.uint8).tobytes() + ix.tobytes() + b"LOOK" + bytes([card.palette]))
    write_atomic(DST / f"{path.stem}.bin", gzip.compress(data, 6))
    return path.stem, len(p), len(ix), names


def main():
    DST.mkdir(parents=True, exist_ok=True)
    files = [SRC / n for n in sorted({f.name for f in (*SRC.glob("*.bin"), *SRC_ST.glob("*.bin"))} | BL.own_tiles())]
    for reg in c.REGISTRY.corridors:  # a missing grid imagery file stays a hard error, as before
        src =c.RAW / reg.img_source
        if not src.exists():
            print(f"WARNING: {src} missing: {reg.id} tiles skipped")
            files = [f for f in files if R.tile_region(*map(int, f.stem.split("_"))) != reg.id]
    tv, skipped, built = 0, [], []
    with ProcessPoolExecutor(int(sys.argv[1]) if len(sys.argv) > 1 else 12) as ex:
        for name, nv, ni, marks in ex.map(build_tile, files):
            built += marks
            tv += max(nv, 0)
            if nv < 0:
                skipped.append(name)
    lit = obstacle_lights.write(AIP_REF, DST, Heights, c.TILE_SIZE, c.OUT / "obstacles.json")
    print("obstacle lights", {k: len(v) for k, v in lit.items()})
    missed = [m.name for m in BL.load() if m.name not in built]
    print(f"landmarks built {len(built)} of {len(BL.load())}" + (f"; not built (no footprint of at most "
                                                                 f"max_area_m2 holds the point): {', '.join(missed)}"
                                                                 if missed else ""))
    size = sum(f.stat().st_size for f in DST.glob("*.bin"))
    size_c = sum(f.stat().st_size for f in DST.glob("*.col"))
    size_d = sum(f.stat().st_size for f in DST.glob("*.det"))
    print(f"tiles {len(files) - len(skipped)}, vertices {tv}, meshes {size / 1e6:.0f} MB, collision {size_c / 1e6:.0f} MB, "
          f"near detail {size_d / 1e6:.0f} MB")
    building_stats.report_dir(DST)  # per-tile vertex budget and class shares
    if skipped:
        print(f"SKIPPED {len(skipped)} tiles: no level-0 heights yet in terrain/h/0 (corridor terrain from 02); "
              f"re-run 10_buildings.py once they exist. e.g. {' '.join(sorted(skipped)[:8])}")


if __name__ == "__main__":
    main()
