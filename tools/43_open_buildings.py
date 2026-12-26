"""Google Open Buildings v3 outlines where OSM has few buildings -> data/raw/<raw_dir>/open_buildings/<cell>.npz

OSM has 10 buildings within 10 km of Rajkot airport; Open Buildings (outlines found in satellite pictures, CC BY 4.0 or
ODbL, https://sites.research.google/gr/open-buildings/) has the town. A region asks for it in tools/regions/<id>.json:
  "open_buildings": {"min_confidence": 0.7, "zones": ["Rajkot VAHS", ...]}   zones absent = all its circles
The files are cut by S2 cell (level 6, 0.1 to 1 GB each). They are read as a stream and only the outlines inside the
circles are kept, so nothing big is stored. 04_osm_extract.py merges them (open_buildings.py): OSM always wins.
Usage: 43_open_buildings.py <region> [--workers 6]      a finished cell is not fetched again
"""
import argparse
import gzip
import math
import os
import sys
import time
import urllib.error
import urllib.request
from concurrent.futures import ProcessPoolExecutor

import numpy as np

import common as c
import s2_cells

URL = "https://storage.googleapis.com/open-buildings-data/v3/polygons_s2_level_6_gzip_no_header/{}_buildings.csv.gz"
LEVEL = 6
GRID = 0.01  # deg: raster of the circles for the quick test of a row's point


def circles(reg):
    """[(lon, lat, km)] of the zones the region wants filled."""
    want = reg.open_buildings.get("zones")
    return [z for z, name in zip(reg.zones, reg.zone_names) if want is None or name in want]


def raster(zones):
    """Set of (ix, iy) GRID squares touching a circle."""
    out = set()
    for lon, lat, km in zones:
        ry = km / 110.8
        rx = ry / math.cos(math.radians(lat))
        for iy in range(math.floor((lat - ry) / GRID), math.floor((lat + ry) / GRID) + 1):
            dy = ((iy + 0.5) * GRID - lat) / ry
            w = rx * math.sqrt(max(0.0, 1.0 - dy * dy))
            for ix in range(math.floor((lon - w) / GRID), math.floor((lon + w) / GRID) + 1):
                out.add((ix, iy))
    return out


def parse(lines, squares, min_conf):
    """(info (n, 2) area m2 and confidence, offsets (n + 1), points (m, 2) lon / lat in 1e-7 deg) of the wanted rows.
    A row: lat,lon,area,confidence,"POLYGON((lon lat, ...))",plus code. Courtyards (further rings) are dropped."""
    info, off, pts = [], [0], []
    for ln in lines:
        lat, lon, area, conf, rest = ln.split(",", 4)
        if (math.floor(float(lon) / GRID), math.floor(float(lat) / GRID)) not in squares or float(conf) < min_conf:
            continue
        i = rest.find("POLYGON((")
        if i < 0 or rest.startswith('"MULTI'):
            continue
        ring = [p.split() for p in rest[i + 9:rest.index(")", i)].split(",")]
        if len(ring) < 4:
            continue
        pts += [(round(float(x) * 1e7), round(float(y) * 1e7)) for x, y in ring[:-1]]
        off.append(len(pts))
        info.append((float(area), float(conf)))
    return (np.array(info, np.float32).reshape(-1, 2), np.array(off, np.int64), np.array(pts, np.int32).reshape(-1, 2))


def fetch(job):
    cell, dest, squares, min_conf = job
    if os.path.exists(dest):
        return cell, "have", 0
    for i in range(5):
        try:
            with urllib.request.urlopen(URL.format(cell), timeout=120) as r, gzip.open(r, "rt") as f:
                info, off, pts = parse(f, squares, min_conf)
            tmp = dest + ".tmp.npz"
            np.savez_compressed(tmp, info=info, off=off, pts=pts)
            os.replace(tmp, dest)
            return cell, "ok", len(info)
        except urllib.error.HTTPError as e:
            if e.code in (403, 404):
                return cell, "no file", 0
        except Exception as e:  # a dropped connection: the whole cell again
            print(f"  {cell}: attempt {i + 1}: {e}", flush=True)
        time.sleep(5 * (i + 1))
    raise RuntimeError(f"{cell}: download failed")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("region")
    ap.add_argument("--workers", type=int, default=6)
    a = ap.parse_args()
    reg = c.REGISTRY[a.region]
    if not reg.open_buildings:
        sys.exit(f"{a.region} does not ask for open buildings")
    zones, t0 = circles(reg), time.time()
    out = c.RAW / reg.raw_dir / "open_buildings"
    out.mkdir(parents=True, exist_ok=True)
    boxes = []
    for lon, lat, km in zones:
        ry = km / 110.8
        rx = ry / math.cos(math.radians(lat))
        boxes.append((lon - rx, lat - ry, lon + rx, lat + ry))
    cells, squares = sorted(s2_cells.cells_of_boxes(boxes, LEVEL)), raster(zones)
    jobs = [(t, str(out / f"{t}.npz"), squares, reg.open_buildings["min_confidence"]) for t in cells]
    print(f"{a.region}: {len(zones)} circles, {len(cells)} cells", flush=True)
    with ProcessPoolExecutor(a.workers) as ex:
        for cell, state, n in ex.map(fetch, jobs):
            print(f"  {cell} {state} {n:,} outlines [{time.time() - t0:.0f} s]", flush=True)


if __name__ == "__main__":
    main()
