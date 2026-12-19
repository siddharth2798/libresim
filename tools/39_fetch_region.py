"""Raw data for a grid region with its own raw_dir (tools/regions/<id>.json; today leh, Ladakh).
Resumable; re-run to finish. Everything goes to data/raw/<raw_dir>/, so none of it is an input of the
base steps in run.sh (their inputs are data/raw/dem/*.tif and the like).

  tools/.venv/bin/python tools/39_fetch_region.py <region> [all|dem|dem90|img|outer|osm]

dem    Copernicus GLO-30 for every 1x1 deg cell touching the region's tile box -> <raw_dir>/dem/
dem90  Copernicus GLO-90 for every cell touching its outer box (outer.level tiles) -> <raw_dir>/dem90/
img    Sentinel-2 cloudless (EOX, s2cloudless-2024) at imagery.res_m over the tile box + 1 tile -> imagery.source
outer  the same at outer.res_m (80 m) over the outer box -> outer.imagery
osm    OpenStreetMap for the region bbox from the Overpass API: every way, the multipolygon relations, aeroway
       and man_made nodes (no boundaries: a country outline would pull in millions of nodes) -> <osm>,
       written as .osm.pbf with pyosmium. About 20 MB for Leh.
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


def step_dem(region):
    cs = cells(tile_box(region))
    F.log(f"dem: {len(cs)} GLO-30 cells")
    F.log(f"dem: {F.fetch_dem_cells(cs, '10', 'copernicus-dem-30m', c.RAW / region.raw_dir / 'dem')[0]}")


def step_dem90(region):
    cs = cells(outer_box(region))
    F.log(f"dem90: {len(cs)} GLO-90 cells")
    F.log(f"dem90: {F.fetch_dem_cells(cs, '30', 'copernicus-dem-90m', c.RAW / region.raw_dir / 'dem90')[0]}")


def step_img(region):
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
    import osmium
    dest = c.RAW / region.osm
    if dest.exists() and dest.stat().st_size > 0:
        F.log(f"osm: have {dest}")
        return
    lo0, la0, lo1, la1 = region.bbox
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
