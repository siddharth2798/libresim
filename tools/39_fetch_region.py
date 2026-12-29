"""Raw data for a region with its own raw_dir (tools/regions/<id>.json): a grid (leh) or zones (gujarat, kerala_south, karnataka_inland).
Resumable; re-run to finish. Everything goes to data/raw/<raw_dir>/, so none of it is an input of the
base steps in run.sh (their inputs are data/raw/dem/*.tif and the like).

  tools/.venv/bin/python tools/39_fetch_region.py <region> [all|dem|dem90|img|outer|osm]

dem    Copernicus GLO-30 for every 1x1 deg cell touching the region's tile box -> <raw_dir>/dem/
dem90  Copernicus GLO-90 for every cell touching its outer box (outer.level tiles) -> <raw_dir>/dem90/
img    Sentinel-2 cloudless (EOX, s2cloudless-2024) at imagery.res_m over the tile box + 1 tile -> imagery.source
outer  the same at outer.res_m (80 m) over the outer box -> outer.imagery
osm    OpenStreetMap for the region bbox from the Overpass API: every way, the multipolygon relations, aeroway
       and man_made nodes (no boundaries: a country outline would pull in millions of nodes) -> <osm>,
       written as .osm.pbf with pyosmium. About 20 MB for Leh. Skipped when the region names no osm file: it lies in the
       Geofabrik extracts, and those it names under extracts are fetched here.
Zones: dem takes the cells the circles touch, img one file per band and cluster of level-1 tiles, joined by a .vrt.
Sources and licences: docs/LICENSING.md (Copernicus DEM, EOX Sentinel-2 cloudless, OpenStreetMap ODbL).
"""
import importlib.util
import math
import os
import sys
import time
import urllib.parse
import urllib.request
from pathlib import Path

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import common as c  # noqa: E402
import regions as R  # noqa: E402

_spec = importlib.util.spec_from_file_location("fetch_corridor", Path(__file__).with_name("01d_fetch_corridor.py"))
F = importlib.util.module_from_spec(_spec)  # download(), fetch_dem_cells(), warp() and the WMTS source
_spec.loader.exec_module(F)

OVERPASS = "https://overpass-api.de/api/interpreter"


def tile_box(region):
    """World-metre box of the region's level-0 tile rectangle."""
    return (region.tiles_x[0] * c.TILE_SIZE, region.tiles_y[0] * c.TILE_SIZE,
            region.tiles_x[1] * c.TILE_SIZE, region.tiles_y[1] * c.TILE_SIZE)


def outer_box(region):
    o = region.outer
    size = c.TILE_SIZE * 2 ** int(o["level"])
    return (o["tiles"]["x"][0] * size, o["tiles"]["y"][0] * size, o["tiles"]["x"][1] * size, o["tiles"]["y"][1] * size)


def lonlat_bounds(box):
    inv = R.inverse_transformer()
    x0, y0, x1, y1 = box
    pts = [inv(x0 + (x1 - x0) * i / 20, y) for i in range(21) for y in (y0, y1)] + \
          [inv(x, y0 + (y1 - y0) * i / 20) for i in range(21) for x in (x0, x1)]
    return min(p[0] for p in pts), min(p[1] for p in pts), max(p[0] for p in pts), max(p[1] for p in pts)


def cells(box):
    lo0, la0, lo1, la1 = lonlat_bounds(box)
    return [(la, lo) for la in range(math.floor(la0), math.ceil(la1)) for lo in range(math.floor(lo0), math.ceil(lo1))]


def zone_boxes(region):
    """[(name, x0, y0, x1, y1)] world metres: the zones' tiles at the first imagery level, in bands of 7 rows, each cut where
    two or more columns are empty, with a tile's margin all round."""
    size = c.TILE_SIZE * 2 ** region.img_level
    bands = {}
    for tx, ty in c.region_tiles(region.id, region.img_level):
        bands.setdefault(ty // 7, []).append((tx, ty))
    out = []
    for k, ts in sorted(bands.items()):
        cols = sorted({t[0] for t in ts})
        runs = [[cols[0]]]
        for x in cols[1:]:
            if x - runs[-1][-1] > 2:
                runs.append([])
            runs[-1].append(x)
        for i, r in enumerate(runs):
            ys = [t[1] for t in ts if t[0] in r]
            out.append((f"{k}_{i}", (r[0] - 1) * size, (min(ys) - 1) * size, (r[-1] + 2) * size, (max(ys) + 2) * size))
    return out


def zone_cells(region):
    from shapely.geometry import box
    poly = region.lonlat_polygon().buffer(0.1)
    x0, y0, x1, y1 = poly.bounds
    return [(la, lo) for la in range(math.floor(y0), math.ceil(y1)) for lo in range(math.floor(x0), math.ceil(x1))
            if box(lo, la, lo + 1, la + 1).intersects(poly)]


def step_dem(region):
    cs = cells(tile_box(region)) if region.kind == "grid" else zone_cells(region)
    F.log(f"dem: {len(cs)} GLO-30 cells")
    F.log(f"dem: {F.fetch_dem_cells(cs, '10', 'copernicus-dem-30m', c.RAW / region.raw_dir / 'dem')[0]}")


def step_dem90(region):
    cs = cells(outer_box(region))
    F.log(f"dem90: {len(cs)} GLO-90 cells")
    F.log(f"dem90: {F.fetch_dem_cells(cs, '30', 'copernicus-dem-90m', c.RAW / region.raw_dir / 'dem90')[0]}")


def step_img_zones(region, workers=2):
    import subprocess
    from concurrent.futures import ThreadPoolExecutor
    vrt = c.RAW / region.img_source
    vrt.parent.mkdir(parents=True, exist_ok=True)
    boxes = zone_boxes(region)
    F.log(f"img: {len(boxes)} pieces, {sum((b[3] - b[1]) * (b[4] - b[2]) for b in boxes) / region.img_res_m ** 2 / 1e6:.0f} Mpx")
    with ThreadPoolExecutor(workers) as ex:
        list(ex.map(lambda b: F.warp(b[1:], region.img_res_m, "cubic", str(vrt.parent / f"s2_{b[0]}.tif")), boxes))
    subprocess.run(["gdalbuildvrt", "-overwrite", str(vrt), *(str(vrt.parent / f"s2_{b[0]}.tif") for b in boxes)], check=True,
                   capture_output=True)


def step_img(region):
    if region.kind != "grid":
        return step_img_zones(region)
    x0, y0, x1, y1 = tile_box(region)
    m = c.TILE_SIZE
    out = c.RAW / region.img_source
    out.parent.mkdir(parents=True, exist_ok=True)
    F.warp((x0 - m, y0 - m, x1 + m, y1 + m), region.img_res_m, "cubic", str(out))


def step_outer(region):
    out = c.RAW / region.outer["imagery"]
    out.parent.mkdir(parents=True, exist_ok=True)
    F.warp(outer_box(region), float(region.outer["res_m"]), "average", str(out))


def step_osm(region):
    for zone in region.extracts:
        if (c.RAW / "osm" / f"{zone}-latest.osm.pbf").exists():
            F.log(f"osm: have {zone}")
        else:
            F.step_osm(zone)
    if not region.osm:
        F.log("osm: in the Geofabrik extracts, nothing more to fetch")
        return
    import osmium
    dest = c.RAW / region.osm
    if dest.exists() and dest.stat().st_size > 0:
        F.log(f"osm: have {dest}")
        return
    lo0, la0, lo1, la1 = region.bounds()
    bb = f"{la0},{lo0},{la1},{lo1}"
    q = (f"[out:xml][timeout:900];(way({bb});relation[\"type\"=\"multipolygon\"]({bb});"
         f"node[\"aeroway\"]({bb});node[\"man_made\"]({bb}););(._;>;);out meta;")
    xml = dest.with_suffix("").with_suffix(".osm")
    dest.parent.mkdir(parents=True, exist_ok=True)
    if not xml.exists():
        req = urllib.request.Request(OVERPASS, data=urllib.parse.urlencode({"data": q}).encode(),
                                     headers={"User-Agent": "libresim-data-fetch"})
        for i in range(4):
            try:
                with urllib.request.urlopen(req, timeout=1200) as r, open(str(xml) + ".part", "wb") as f:
                    while b := r.read(1 << 20):
                        f.write(b)
                os.replace(str(xml) + ".part", xml)
                break
            except Exception as e:  # Overpass answers 429/504 when busy
                F.log(f"  osm retry {i + 1}: {e}")
                time.sleep(30 * (i + 1))
        else:
            raise RuntimeError("osm: Overpass failed")
    w = osmium.SimpleWriter(str(dest))
    for obj in osmium.FileProcessor(str(xml)):
        if obj.is_node():
            w.add_node(obj)
        elif obj.is_way():
            w.add_way(obj)
        elif obj.is_relation():
            w.add_relation(obj)
    w.close()
    xml.unlink()
    F.log(f"osm: wrote {dest} ({dest.stat().st_size / 1e6:.1f} MB)")


STEPS = {"dem": step_dem, "dem90": step_dem90, "img": step_img, "outer": step_outer, "osm": step_osm}


def main():
    if len(sys.argv) < 2 or sys.argv[1] not in c.REGIONS or not c.REGISTRY[sys.argv[1]].raw_dir:
        print(__doc__)
        return 2
    region = c.REGISTRY[sys.argv[1]]
    step = sys.argv[2] if len(sys.argv) > 2 else "all"
    t0 = time.time()
    for name in (STEPS if step == "all" else [step]):
        STEPS[name](region)
    F.log(f"{region.id} {step}: finished in {(time.time() - t0) / 60:.1f} min")
    return 0


if __name__ == "__main__":
    sys.exit(main())
