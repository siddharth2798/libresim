"""OSM water areas with their islands: one record per outer ring of a natural=water / waterway=riverbank area.

04_osm_extract.py writes data/processed/osm/water.json as a list of {"o": outer ring, "i": [inner rings]} (world metres,
closed rings). Inner rings are the islands of a lake or backwater multipolygon: Kochi's backwater outlines hold Willingdon
Island, Vypin, Bolgatty and the rest as inner rings, and painting only the outer ring turned those islands (3,673
buildings) into water in the land-class mask. Older water.json files (a plain list of outer rings) still load.

Readers rasterise with draw(): every outer ring is filled, then its own inner rings are cut out again, largest area first,
so a pond on an island (a smaller record drawn later) stays water.
"""
import json


def from_area(area, line_xy, r2=lambda v: v):
    """Records of one osmium area: [{"o": outer, "i": [inners]}]. line_xy(ring) -> [(x, y)] or None."""
    out = []
    for ring in area.outer_rings():
        pts = line_xy(ring)
        if not pts or len(pts) < 4:
            continue
        inners = []
        for inner in area.inner_rings(ring):
            ip = line_xy(inner)
            if ip and len(ip) >= 4:
                inners.append([[r2(x), r2(y)] for x, y in ip])
        out.append({"o": [[r2(x), r2(y)] for x, y in pts], "i": inners})
    return out


def ring_area(pts):
    s = 0.0
    for (x0, y0), (x1, y1) in zip(pts, pts[1:] + pts[:1]):
        s += x0 * y1 - x1 * y0
    return abs(s) * 0.5


def normalise(entries):
    """[(outer, [inners])] from water.json records (new or old layout), largest outer area first."""
    polys = []
    for e in entries:
        if isinstance(e, dict):
            polys.append((e["o"], e.get("i", [])))
        else:
            polys.append((e, []))  # old layout: the outer ring only
    polys.sort(key=lambda p: -ring_area(p[0]))
    return polys


def load(path):
    """Water areas of a water.json file, or [] when it does not exist (see normalise)."""
    return normalise(json.loads(path.read_text())) if path.exists() else []


def bbox(poly):
    """(x0, y0, x1, y1) of an area's outer ring."""
    xs = [p[0] for p in poly[0]]
    ys = [p[1] for p in poly[0]]
    return min(xs), min(ys), max(xs), max(ys)


def draw(d, polys, tp, fill, land=0):
    """Fill each area on a PIL ImageDraw `d` with `fill`, then its islands with `land`. polys in normalise() order;
    tp maps a ring to image coordinates. Draw water first: the islands overwrite whatever lies under them."""
    for outer, inners in polys:
        d.polygon(tp(outer), fill=fill)
        for r in inners:
            d.polygon(tp(r), fill=land)
