"""A far region's own coarse ring (tools/regions/<id>.json "outer"; today leh): terrain levels 3 and up over a box
of whole outer.level tiles around it, so the distant ranges stand on the horizon (from Leh the Karakoram, the Zanskar
and the Changthang plateau), where the base outer ring (12_outer.py) does not reach.

Heights: every Copernicus file the region has (GLO-90, GLO-30 where present; regions.dem_sources) averaged to the
level-3 spacing (240 m), holes filled by GDAL FillNodata. Imagery: outer.imagery (Sentinel-2 cloudless at 80 m,
39_fetch_region.py outer), 80 m at level 3 and 160 m at level 4. Land class: none (0) at these levels.
Writes h/, img/, lc/ tiles for outer.levels and puts those levels into the region's meta_<id>.json beside 02's levels
0-2 (02 keeps them on a re-run). Run after 02 --region <id>. Every tile is written again on each run (a few minutes).

  tools/.venv/bin/python tools/40_region_outer.py leh
"""
import gzip
import sys

import numpy as np
from osgeo import gdal

import bc1
import common as c
import regions as R

gdal.UseExceptions()
RES = c.TILE_SIZE * 8 / c.TILE_N  # 240 m = level-3 sample spacing


def box(region):
    o = region.outer
    size = c.TILE_SIZE * 2 ** int(o["level"])
    return (o["tiles"]["x"][0] * size, o["tiles"]["y"][0] * size, o["tiles"]["x"][1] * size, o["tiles"]["y"][1] * size)


def heights(b):
    x0, y0, x1, y1 = b
    h = RES / 2
    ds = gdal.Warp("", R.dem_sources(b), format="MEM", dstSRS=c.WORLD_PROJ, xRes=RES, yRes=RES,
                   outputBounds=(x0 - h, y0 - h, x1 + h, y1 + h), resampleAlg="average",
                   dstNodata=-9999, outputType=gdal.GDT_Float32)
    band = ds.GetRasterBand(1)
    gdal.FillNodata(band, None, maxSearchDist=400, smoothingIterations=2)
    a = band.ReadAsArray()[::-1].astype(np.float64)  # row 0 = south
    a[a < -500] = 0.0
    return a


def imagery(region, b, res):
    """uint8 RGB at res metres over the box, row 0 = north (0 = no imagery)."""
    x0, y0, x1, y1 = b
    w, hgt = int((x1 - x0) / res), int((y1 - y0) / res)
    src = c.RAW / region.outer["imagery"]
    if not src.exists():
        raise SystemExit(f"{region.id}: {src} missing (tools/39_fetch_region.py {region.id} outer)")
    ds = gdal.Warp("", [str(src)], format="MEM", outputBounds=b, width=w, height=hgt, resampleAlg="average", dstNodata=0)
    return np.dstack([ds.GetRasterBand(k).ReadAsArray() for k in (1, 2, 3)]).astype(np.uint8)


def build(region):
    b = box(region)
    grid = heights(b)
    print(f"{region.id}: height grid {grid.shape}, {grid.min():.0f}..{grid.max():.0f} m")
    img = imagery(region, b, float(region.outer["res_m"]))
    n = c.TILE_N
    levels = []
    for level in region.outer["levels"]:
        size = c.TILE_SIZE * 2 ** level
        step = int(size / n / RES)
        g = grid[::step, ::step]
        px = img.shape[1] / (b[2] - b[0])
        for d in ("h", "img", "lc"):
            (R.T / d / str(level)).mkdir(parents=True, exist_ok=True)
        tiles = {}
        for ty in range(round(b[1] / size), round(b[3] / size)):
            for tx in range(round(b[0] / size), round(b[2] / size)):
                j, i = ty - round(b[1] / size), tx - round(b[0] / size)
                jj = np.clip(np.arange(j * n, j * n + n + 1), 0, g.shape[0] - 1)
                ii = np.clip(np.arange(i * n, i * n + n + 1), 0, g.shape[1] - 1)
                t = g[np.ix_(jj, ii)]
                np.clip(np.round((t - c.H_OFFSET) / c.H_SCALE), 0, 65535).astype("<u2").tofile(R.T / "h" / str(level) / f"{tx}_{ty}.r16")
                r0, c0, k = int((b[3] - (ty + 1) * size) * px), int((tx * size - b[0]) * px), int(size * px)
                idx = np.linspace(0, k - 1, c.IMG_N).astype(int)
                crop = img[r0:r0 + k, c0:c0 + k][np.ix_(idx, idx)]
                bc1.write_dds(R.T / "img" / str(level) / f"{tx}_{ty}.dds", crop)
                (R.T / "lc" / str(level) / f"{tx}_{ty}.r8.gz").write_bytes(gzip.compress(bytes(c.IMG_N * c.IMG_N), 6))
                tiles[f"{tx}_{ty}"] = [round(float(t.min()), 1), round(float(t.max()), 1), R.F_IMG | R.F_LC]
        ks = [tuple(map(int, k.split("_"))) for k in tiles]
        levels.append({"level": level, "size_m": size, "tiles": tiles,
                       "tx": [min(k[0] for k in ks), max(k[0] for k in ks)], "ty": [min(k[1] for k in ks), max(k[1] for k in ks)]})
        print(f"{region.id}: level {level}, {len(tiles)} tiles of {size / 1000:.0f} km")
    meta = R.load_meta(region.id)
    meta["levels"] = [L for L in meta["levels"] if L["level"] < min(region.outer["levels"])] + levels
    meta["outer_box"] = list(b)
    R.save_meta(region.id, meta)


def main():
    if len(sys.argv) != 2 or sys.argv[1] not in c.REGIONS or not c.REGISTRY[sys.argv[1]].outer:
        print(__doc__)
        return 2
    if not R.meta_path(sys.argv[1]).exists():
        print(f"{sys.argv[1]}: run 02_dem_tiles.py --region {sys.argv[1]} first")
        return 2
    build(c.REGISTRY[sys.argv[1]])
    return 0


if __name__ == "__main__":
    sys.exit(main())
