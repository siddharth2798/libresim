"""A satellite picture of an airport with the ends of its built runways, to see whether a runway without an official figure is
really paved that far (docs/ADDING-A-STATE.md, step 3). Reads the region's imagery and the built data, changes nothing.

  tools/.venv/bin/python tools/runway_picture.py <ICAO> [<ICAO> ...]   -> .cache/runways/<ICAO>.png

Red rings: the ends in data/processed/runways.json (step 09). Blue rings: the ends in OurAirports, a lead only. North is up.
"""
import csv
import json
import sys

import numpy as np

import common as c

MARGIN = 900.0  # m of land round the runways
PX = 1000


def window(points, margin=MARGIN):
    """(x0, y0, x1, y1): a square in world metres round the points."""
    p = np.asarray(points, float)
    mid, half = (p.min(0) + p.max(0)) / 2, float((p.max(0) - p.min(0)).max()) / 2 + margin
    return (mid[0] - half, mid[1] - half, mid[0] + half, mid[1] + half)


def pixel(p, win, px=PX):
    s = px / (win[2] - win[0])
    return (p[0] - win[0]) * s, (win[3] - p[1]) * s


def draw(src, win, built, listed, out, px=PX):
    from osgeo import gdal
    from PIL import Image, ImageDraw
    gdal.UseExceptions()
    ds = gdal.Translate("", str(src), format="MEM", projWin=(win[0], win[3], win[2], win[1]), width=px, height=px, resampleAlg="cubic")
    a = ds.ReadAsArray()[:3].astype(float).transpose(1, 2, 0)
    lo, hi = np.percentile(a, 1), np.percentile(a, 99.5)
    im = Image.fromarray(np.clip((a - lo) / max(hi - lo, 1.0) * 255, 0, 255).astype("uint8"))
    d = ImageDraw.Draw(im)
    for pts, r, colour in ((built, 10, (255, 0, 0)), (listed, 6, (0, 200, 255))):
        for q in pts:
            x, y = pixel(q, win, px)
            d.ellipse((x - r, y - r, x + r, y + r), outline=colour, width=2)
    out.parent.mkdir(parents=True, exist_ok=True)
    im.save(out)


def listed_ends(icao):
    """Runway ends in OurAirports, in world metres."""
    out, f = [], c.transformer()
    with open(c.RAW / "ourairports" / "runways.csv", newline="") as fh:
        for r in csv.DictReader(fh):
            if r["airport_ident"] == icao:
                out += [f(float(r[e + "_longitude_deg"]), float(r[e + "_latitude_deg"]))[:2] for e in ("le", "he")
                        if r[e + "_longitude_deg"] and r[e + "_latitude_deg"]]
    return out


def main(icaos):
    import osm_regions as R
    runways = json.loads((c.OUT / "runways.json").read_text())["runways"]
    for icao in icaos:
        mine = [r for r in runways if r["airport"] == icao]
        if not mine:
            sys.exit(f"{icao}: no built runway (step 09)")
        built = [(e["x"], e["y"]) for r in mine for e in r["ends"]]
        region = c.REGISTRY[R.tile_region(*R.tile_of(*np.mean(built, axis=0)))]
        out = c.ROOT / ".cache" / "runways" / f"{icao}.png"
        draw(c.RAW / region.img_source, window(built), built, listed_ends(icao), out)
        print(f"{icao}: " + ", ".join(f"{'/'.join(e['ident'] for e in r['ends'])} {r['length']:.0f} m" for r in mine) + f" -> {out.relative_to(c.ROOT)} ({region.img_res_m:.0f} m a pixel)")


if __name__ == "__main__":
    if len(sys.argv) < 2 or sys.argv[1].startswith("-"):
        sys.exit(__doc__)
    main([a.upper() for a in sys.argv[1:]])
