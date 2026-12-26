"""Region helpers shared by the terrain scripts (02, 03, 11, 12, 07).

Regions are data (tools/regions/*.json, region_defs.py). Per-region terrain metadata, file named by
the region's "terrain_meta" key (default meta_<id>.json):
  mumbai_pune    terrain/meta.json (base file: levels 0-2 + outer ring 3-6 from 12_outer.py)
  konkan_kerala  terrain/meta_konkan_kerala.json, levels 0-2 only
Tile entries are "tx_ty": [min_h, max_h, flags]; flags bit 0 = img tile written, bit 1 = lc tile
written. A missing third element means 3 (both). The runtime borrows imagery / land class from the
nearest ancestor tile whose bit is set.
"""
import argparse
import json
import re

import common as c

T = c.OUT / "terrain"
F_IMG, F_LC = 1, 2
IMG_DIR = c.RAW / "imagery"
OUTER_IMG = [IMG_DIR / "s2_outer.tif", IMG_DIR / "s2_outer_south.tif",
             *(IMG_DIR / f"s2_outer_{k}.tif" for k in c.OUTER_REST)]  # 80 m, world frame


def parse_args(doc, default_workers=8):
    p = argparse.ArgumentParser(description=doc)
    p.add_argument("--region", choices=(*c.REGIONS, "all"), default="all",
                   help="region to build (default: all)")
    p.add_argument("--workers", type=int, default=default_workers)
    a = p.parse_args()
    a.regions = list(c.REGIONS) if a.region == "all" else [a.region]
    for r in [r for r in a.regions if not has_raw(r)]:
        print(f"{r}: no raw data in data/raw/{c.REGISTRY[r].raw_dir} (tools/39_fetch_region.py {r}), skipped")
        a.regions.remove(r)
    return a


def meta_path(region):
    return T / c.REGISTRY[region].terrain_meta


def is_grid(region):
    """True for the base grid region (own pyramid, terrain/meta.json); corridors and later grids (leh)
    build per level-2 block into their own meta_<id>.json."""
    return c.REGISTRY[region] is c.REGISTRY.first_grid


def has_raw(region):
    """False when a region with its own raw_dir has not been fetched (39_fetch_region.py): its steps are
    skipped rather than built as sea-level ground."""
    r = c.REGISTRY[region]
    return not r.raw_dir or any((c.RAW / r.raw_dir / "dem").glob("*.tif"))


def region_img_path(region):
    """Full-resolution imagery source of a region (data/raw/<imagery.source>)."""
    return c.RAW / c.REGISTRY[region].img_source


def load_meta(region):
    return json.loads(meta_path(region).read_text())


def save_meta(region, meta):
    meta_path(region).write_text(json.dumps(meta))


def set_flag(meta, bit, exists):
    """Set/clear `bit` on every tile of a corridor meta; exists(level, tx, ty) -> bool."""
    for L in meta["levels"]:
        for key, v in L["tiles"].items():
            tx, ty = map(int, key.split("_"))
            f = v[2] if len(v) > 2 else 0
            f = (f | bit) if exists(L["level"], tx, ty) else (f & ~bit)
            L["tiles"][key] = [v[0], v[1], f]


def inverse_transformer():
    """world metres -> (lon, lat)."""
    from osgeo import osr
    osr.UseExceptions()
    src = osr.SpatialReference()
    src.ImportFromProj4(c.WORLD_PROJ)
    dst = osr.SpatialReference()
    dst.ImportFromEPSG(4326)
    dst.SetAxisMappingStrategy(osr.OAMS_TRADITIONAL_GIS_ORDER)
    ct = osr.CoordinateTransformation(src, dst)

    def inv(x, y):
        lon, lat, _ = ct.TransformPoint(x, y)
        return lon, lat
    return inv


_TILE_RE = re.compile(r"_([NS])(\d+)_00_([EW])(\d+)_00_")


def dem_sources(bounds=None, pad_deg=0.05):
    """Copernicus GLO-90 then GLO-30 file paths (30 m wins where both exist), optionally only
    the 1-degree tiles touching a world-metre box (x0, y0, x1, y1)."""
    extra = [c.RAW / r.raw_dir for r in c.REGISTRY.regions if r.raw_dir]
    files = sorted((c.RAW / "dem90").glob("*.tif")) + [p for d in extra for p in sorted((d / "dem90").glob("*.tif"))] \
        + sorted((c.RAW / "dem").glob("*.tif")) + [p for d in extra for p in sorted((d / "dem").glob("*.tif"))]
    if bounds is None:
        return [str(p) for p in files]
    inv = inverse_transformer()
    x0, y0, x1, y1 = bounds
    ll = [inv(x, y) for x in (x0, (x0 + x1) / 2, x1) for y in (y0, (y0 + y1) / 2, y1)]
    lo0, lo1 = min(p[0] for p in ll) - pad_deg, max(p[0] for p in ll) + pad_deg
    la0, la1 = min(p[1] for p in ll) - pad_deg, max(p[1] for p in ll) + pad_deg
    out = []
    for p in files:
        m = _TILE_RE.search(p.name)
        if not m:
            continue
        lat = int(m[2]) * (1 if m[1] == "N" else -1)
        lon = int(m[4]) * (1 if m[3] == "E" else -1)
        if lon < lo1 and lon + 1 > lo0 and lat < la1 and lat + 1 > la0:
            out.append(str(p))
    return out


def corridor_img_sources(region):
    """80 m underlay first (the base outer rings, or the region's own outer imagery), the region's mosaic on top
    (warp with srcNodata=0)."""
    r = c.REGISTRY[region]
    own = [c.RAW / r.outer["imagery"]] if r.outer else []
    return [str(p) for p in (*OUTER_IMG, *own, region_img_path(region)) if p.exists()]
