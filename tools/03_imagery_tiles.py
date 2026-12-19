"""data/raw/imagery/s2.tif (world frame, 10 m) -> data/processed/terrain/img/<L>/<tx>_<ty>.dds

One IMG_N x IMG_N BC1/DXT1 DDS (full mip chain, sRGB data) per terrain tile (same L/tx/ty as the
heightmaps, see 02_dem_tiles.py). Image row 0 is the NORTH edge; the tile covers world x in
[tx*S, (tx+1)*S], y in [ty*S, (ty+1)*S], S = TILE_SIZE * 2^L.
Run 02_dem_tiles.py first (reads terrain/meta.json for the tile list).
Flags: --region mumbai_pune | konkan_kerala | all (default all), --workers N (default 8).
konkan_kerala: tiles at levels >= CORRIDOR_IMG_LEVEL of meta_konkan_kerala.json, from the 20 m
corridor mosaic over the 80 m outer mosaics; pixels with no imagery get a flat sea/land colour
chosen from the tile heights. Sets flag bit 0 in meta_konkan_kerala.json for tiles that exist.
A tile is made again when its imagery, the heights that fill its holes or this code changed (made_from.py). 12_outer.py
replaces the coarse ones afterwards; they count as made here, so a later run leaves 12's alone.
"""
import json
from concurrent.futures import ProcessPoolExecutor

import numpy as np

from osgeo import gdal

import bc1
import common as c
import made_from as MF
import raw_heights
import regions as R

gdal.UseExceptions()
SRC = c.RAW / "imagery" / "s2.tif"
OUTER_SRC = c.RAW / "imagery" / "s2_outer.tif"  # 01c_fetch_outer_imagery.sh (optional)


def ensure_overviews():
    ds = gdal.Open(str(SRC))
    if ds.GetRasterBand(1).GetOverviewCount() == 0:
        print("building overviews...")
        ds = None
        ds = gdal.Open(str(SRC), gdal.GA_Update)
        ds.BuildOverviews("AVERAGE", [2, 4, 8, 16])
    ds = None


def make_tile(job):
    level, tx, ty, size, sources, before = job
    out = path_of(f"{level}:{tx}_{ty}")
    now = MF.fingerprint(sources, size)
    if MF.unchanged(before, now, out):
        return now
    x0, y0 = tx * size, ty * size
    # outer 80 m mosaic underneath, inner 10 m imagery on top (no black past the inner edge)
    srcs = [str(p) for p in (OUTER_SRC, SRC) if p.exists()]
    ds = gdal.Warp("", srcs, format="MEM", outputBounds=(x0, y0, x0 + size, y0 + size),
                   width=c.IMG_N, height=c.IMG_N, resampleAlg="average")
    img = np.dstack([ds.GetRasterBand(b).ReadAsArray() for b in (1, 2, 3)]).astype(np.uint8)
    bc1.write_dds(out, img)
    return now


def path_of(key):
    level, tile = key.split(":")
    return c.OUT / "terrain" / "img" / level / f"{tile}.dds"


SEA, LAND = np.array([28, 52, 66], np.float32), np.array([112, 108, 80], np.float32)


def corridor_tile(job):
    region, level, tx, ty, size, sources, before = job
    out = path_of(f"{level}:{tx}_{ty}")
    heights = raw_heights.path(level, tx, ty)
    now = MF.fingerprint(sources, size, heights.read_bytes() if heights.exists() else b"")  # heights fill the holes
    if MF.unchanged(before, now, out):
        return now
    x0, y0 = tx * size, ty * size
    ds = gdal.Warp("", R.corridor_img_sources(region), format="MEM", dstSRS=c.WORLD_PROJ,
                   outputBounds=(x0, y0, x0 + size, y0 + size), width=c.IMG_N, height=c.IMG_N,
                   resampleAlg="average", srcNodata=0, dstNodata=0)
    img = np.dstack([ds.GetRasterBand(b).ReadAsArray() for b in (1, 2, 3)]).astype(np.uint8)
    hole = img.max(axis=2) == 0
    if hole.any():
        n = c.TILE_N
        h = np.fromfile(heights, "<u2").reshape(n + 1, n + 1)
        idx = np.round(np.linspace(0, n, c.IMG_N)).astype(int)
        hs = h[::-1][np.ix_(idx, idx)] * c.H_SCALE + c.H_OFFSET  # row 0 = north
        fill = np.where((hs <= 0.5)[..., None], SEA, LAND)
        img = np.where(hole[..., None], fill, img).astype(np.uint8)
    bc1.write_dds(out, img)
    return now


def make_all(name, fn, tiles, srcs, workers, chunk):
    """`tiles`: [job without its last two fields, (..., level, tx, ty, size)]. Makes those whose sources changed."""
    made, sources = MF.Made(name, __file__), MF.files(srcs)
    keys = [f"{t[-4]}:{t[-3]}_{t[-2]}" for t in tiles]
    with ProcessPoolExecutor(workers) as ex:
        res = list(ex.map(fn, [(*t, sources, made.before(k)) for t, k in zip(tiles, keys)], chunksize=chunk))
    made.done({k: (now, True) for k, now in zip(keys, res)}, every=True)
    print(f"  {sum(made.before(k) != now for k, now in zip(keys, res))} of {len(keys)} made, the others are from the same sources")


def main_corridor(region, workers):
    meta = R.load_meta(region)
    img_level = c.REGISTRY[region].img_level
    jobs = []
    for L in meta["levels"]:
        if L["level"] < img_level or L["level"] >= 3:  # levels 3+ of a far region are 40_region_outer.py's
            continue
        (R.T / "img" / str(L["level"])).mkdir(parents=True, exist_ok=True)
        jobs += [(region, L["level"], *map(int, k.split("_")), L["size_m"]) for k in L["tiles"]]
    print(f"{region}: {len(jobs)} imagery tiles from {[p.split('/')[-1] for p in R.corridor_img_sources(region)]}")
    make_all(f"03_imagery_{region}", corridor_tile, jobs, R.corridor_img_sources(region), workers, 4)
    R.set_flag(meta, R.F_IMG, lambda lv, tx, ty: lv >= img_level and
               (R.T / "img" / str(lv) / f"{tx}_{ty}.dds").exists())
    R.save_meta(region, meta)


def main():
    args = R.parse_args(__doc__)
    for region in args.regions:
        if R.is_grid(region):
            main_mumbai_pune(args.workers)
        else:
            main_corridor(region, args.workers)


def main_mumbai_pune(workers):
    ensure_overviews()
    meta = json.loads((c.OUT / "terrain" / "meta.json").read_text())
    jobs = []
    for L in meta["levels"]:
        (c.OUT / "terrain" / "img" / str(L["level"])).mkdir(parents=True, exist_ok=True)
        for key in L["tiles"]:
            tx, ty = map(int, key.split("_"))
            jobs.append((L["level"], tx, ty, L["size_m"]))
    make_all("03_imagery_grid", make_tile, jobs, [p for p in (OUTER_SRC, SRC) if p.exists()], workers, 1)
    meta["img_n"] = c.IMG_N
    (c.OUT / "terrain" / "meta.json").write_text(json.dumps(meta))
    print("imagery tiles:", len(jobs))


if __name__ == "__main__":
    main()
