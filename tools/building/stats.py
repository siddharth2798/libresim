"""Building mesh budget report (buildings plan B0/B1): vertices per tile, mesh and collision MB, and for
BLD3 tiles the share of each building class. Reads only headers and the CUSTOM1 bytes; prints counts.

Usage: PYTHONPATH=tools python3 -m building.stats [buildings dir]   (default data/processed/buildings)
The grid (Mumbai-Pune) and the corridor (Konkan-Kerala) are reported apart.
"""
import gzip
import struct
import sys
from pathlib import Path

import numpy as np

from building import classes as bc
from building import tile_file
import common as c
import osm_regions as R


def tile_stats(path):
    """(magic, vertices, indices, class histogram of buildings or None) of one mesh tile (its cells added up)."""
    b = gzip.decompress(path.read_bytes())
    parts = [block_stats(q) for q in tile_file.blocks(b)]
    hists = [q[3] for q in parts if q[3] is not None]
    return b[:4].decode("ascii", "replace"), sum(q[1] for q in parts), sum(q[2] for q in parts), np.sum(hists, 0) if hists else None


def block_stats(b):
    """The same of one block."""
    magic = b[:4].decode("ascii", "replace")
    nv, ni = struct.unpack_from("<II", b, 4)
    hist = None
    if magic in ("BLD3", "BLD4"):
        o = 12 + nv * 12 + nv * 4
        c1 = np.frombuffer(b, np.uint8, nv * 4, o).reshape(nv, 4)
        # one building = one ground-ring run (wall byte 0); count classes on ground vertices of each run start
        ground = c1[:, 3] == 0
        starts = ground & ~np.concatenate([[False], ground[:-1]])
        hist = np.bincount(c1[starts, 0] & bc.CLASS_MASK, minlength=16)
    return magic, nv, ni, hist


def det_stats(path):
    """(vertices, file bytes) of a near-detail tile (building/clutter.py BDT1)."""
    b = gzip.decompress(path.read_bytes())
    nc, o, nv = struct.unpack_from("<H", b, 4)[0], 6, 0
    for _ in range(nc):
        v, i = struct.unpack_from("<II", b, o + 2)
        nv += v
        o += 10 + v * 16 + i * 4
    return nv, path.stat().st_size


def report(name, rows, dst, keys):
    if not rows:
        print(f"{name}: no tiles")
        return
    nv = np.array([r[1] for r in rows])
    ni = np.array([r[2] for r in rows])
    mb = sum((dst / f"{k}.bin").stat().st_size for k in keys) / 1e6
    col = sum((dst / f"{k}.col").stat().st_size for k in keys if (dst / f"{k}.col").exists()) / 1e6
    gpu = (nv.sum() * 20 + ni.sum() * 4) / 1e6
    dets = [det_stats(dst / f"{k}.det") for k in keys if (dst / f"{k}.det").exists()]
    dv = np.array([d[0] for d in dets] or [0])
    dmb = sum(d[1] for d in dets) / 1e6
    print(f"{name}: tiles {len(rows)}, vertices {nv.sum():,} (per tile median {int(np.median(nv)):,}, "
          f"p95 {int(np.percentile(nv, 95)):,}, max {nv.max():,}), indices {ni.sum():,}, "
          f"files {mb:.0f} MB gz + collision {col:.0f} MB, GPU vertex+index {gpu:.0f} MB; near detail "
          f"{dv.sum():,} vertices in {len(dets)} tiles (max {dv.max():,} per tile), {dmb:.0f} MB gz")
    hists = [r[3] for r in rows if r[3] is not None]
    if hists:
        h = np.sum(hists, 0)
        tot = h.sum() or 1
        print("  classes: " + ", ".join(f"{bc.CLASS_NAMES[i]} {100 * h[i] / tot:.1f} %"
                                        for i in range(len(bc.CLASS_NAMES)) if h[i]))


def main():
    report_dir(Path(sys.argv[1]) if len(sys.argv) > 1 else c.OUT / "buildings")


def report_dir(dst):
    grid = R.grid_tiles()
    parts = {"grid (Mumbai-Pune)": ([], []), "corridor (Konkan-Kerala)": ([], [])}
    magics = set()
    for p in sorted(dst.glob("*.bin")):
        tx, ty = map(int, p.stem.split("_"))
        s = tile_stats(p)
        magics.add(s[0])
        rows, keys = parts["grid (Mumbai-Pune)" if (tx, ty) in grid else "corridor (Konkan-Kerala)"]
        rows.append(s)
        keys.append(p.stem)
    print(f"{dst}: formats {sorted(magics)}")
    for name, (rows, keys) in parts.items():
        report(name, rows, dst, keys)


if __name__ == "__main__":
    main()
