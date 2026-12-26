"""Special buildings of an area from OpenStreetMap: the ones a pilot would pick out from the air, to be given their own shape in
tools/ref/landmarks_reference.json before the area's scenery is final (docs/WORLD-PLAN.md "Special buildings").

  tools/.venv/bin/python tools/special_buildings.py <region> [--top N] [--json FILE]

Reads the raw extracts, not data/processed. A candidate is a named building (way or multipolygon) that is a temple, mosque,
church, fort, palace, monument, stadium, station, lighthouse, tower or tall building. Rank: notable in OSM (wikidata,
wikipedia, heritage), a tagged height, footprint area, nearness to an airport of the area. "have" marks those that a landmark
already covers (its point lies within 60 m of the footprint's centre, or inside it).
"""
import argparse
import json
import math

import osmium
from shapely import wkb

import common as c
import osm_regions as R
from building import landmarks as BL

WORSHIP = {"temple", "mosque", "church", "cathedral", "shrine", "chapel", "religious", "gurdwara", "synagogue"}
HISTORIC = {"castle", "fort", "palace", "monument", "tomb", "mausoleum", "memorial", "city_gate", "ruins", "tower", "temple"}
MIN_AREA, MIN_HEIGHT = 150.0, 45.0


def number(s):
    try:
        return float(str(s).lower().replace("m", "").strip())
    except ValueError:
        return None


def kind(t):
    """What makes it special, or None."""
    b, man = t.get("building", ""), t.get("man_made", "")
    if t.get("historic") in HISTORIC or b in ("castle", "palace", "fort"):
        return "historic"
    if t.get("amenity") == "place_of_worship" or b in WORSHIP:
        return "worship:" + (t.get("religion") or b)
    if b in ("stadium", "grandstand") or t.get("leisure") == "stadium":
        return "stadium"
    if b == "train_station" or t.get("railway") == "station":
        return "station"
    if man in ("lighthouse", "tower", "chimney", "cooling_tower", "water_tower", "obelisk") or b in ("lighthouse", "tower"):
        return man or b
    if t.get("tourism") in ("museum", "attraction", "artwork"):
        return "sight"
    h = number(t.get("height", "")) or 3.1 * (number(t.get("building:levels", "")) or 0)
    return "tall" if h >= MIN_HEIGHT else None


def extracts(x0, y0, x1, y1):
    """The raw extracts whose own bounding box touches the area."""
    for path in R.pbf_paths():
        b = osmium.io.Reader(str(path)).header().box()
        if not b.valid() or (b.bottom_left.lon < x1 and b.top_right.lon > x0 and b.bottom_left.lat < y1 and b.top_right.lat > y0):
            yield path


def candidates(region):
    poly, fwd, wkbf = c.REGISTRY[region].lonlat_polygon(), c.transformer(), osmium.geom.WKBFactory()
    x0, y0, x1, y1 = poly.bounds if poly is not None else c.REGISTRY[region].bbox
    keys = osmium.filter.KeyFilter("building", "historic", "man_made", "amenity", "leisure", "tourism", "railway")
    out = {}
    for path in extracts(x0, y0, x1, y1):
        for a in osmium.FileProcessor(str(path)).with_areas(osmium.filter.KeyFilter("building", "historic", "leisure", "amenity", "man_made")).with_filter(keys):
            if not a.is_area():
                continue
            t = {k.k: k.v for k in a.tags}
            k = kind(t)
            name = t.get("name:en") or t.get("name")
            if not k or not (name or t.get("height")):
                continue
            try:
                g = wkb.loads(wkbf.create_multipolygon(a), hex=True)
            except Exception:  # a broken ring in the extract
                continue
            p = g.representative_point()
            if not (x0 <= p.x <= x1 and y0 <= p.y <= y1) or (poly is not None and not poly.contains(p)):
                continue
            m = g.area * 110800.0 ** 2 * math.cos(math.radians(p.y))
            h = number(t.get("height", ""))
            if m < MIN_AREA and not h:
                continue
            noted = [w for w in ("wikidata", "wikipedia", "heritage") if w in t]
            out[("w" if a.from_way() else "r") + str(a.orig_id())] = {
                "name": name, "kind": k, "lat": round(p.y, 6), "lon": round(p.x, 6), "area_m2": round(m), "height_m": h,
                "levels": number(t.get("building:levels", "")), "notable": noted, "wikidata": t.get("wikidata"),
                "building": t.get("building"), "xy": fwd(p.x, p.y)}
    return out


def nearest_airport(cands):
    aps = json.loads((c.ROOT / "tools/ref/aerodromes_aip.json").read_text())["aerodromes"]
    fwd = c.transformer()
    pts = {k: fwd(v["arp"][1], v["arp"][0]) for k, v in aps.items()}
    for d in cands.values():
        k, m = min(((k, math.dist(p, d["xy"])) for k, p in pts.items()), key=lambda q: q[1])
        d["airport"], d["km"] = k, round(m / 1000, 1)


def score(d):
    s = 3.0 * bool(d["notable"]) + 2.0 * bool(d["height_m"]) + min(3.0, math.log10(max(d["area_m2"], 10.0)) - 1.5)
    s += {"historic": 1.5, "stadium": 2.0, "lighthouse": 2.5, "station": 0.5, "tall": 1.0}.get(d["kind"], 0.8)
    return s + max(0.0, 1.5 - d["km"] / 12.0) + (0.0 if d["building"] else -1.0)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("region")
    ap.add_argument("--top", type=int, default=80)
    ap.add_argument("--json")
    a = ap.parse_args()
    cands = candidates(a.region)
    nearest_airport(cands)
    marks = BL.load()
    rows = sorted(({"osm": k, **d, "score": round(score(d), 2)} for k, d in cands.items()), key=lambda d: -d["score"])
    for d in rows:
        x, y = d.pop("xy")
        d["have"] = next((m.name for m in marks if math.dist((m.x, m.y), (x, y)) < max(60.0, math.sqrt(d["area_m2"]) / 2)), None)
    if a.json:
        with open(a.json, "w") as f:
            json.dump(rows, f, ensure_ascii=False, indent=1)
    print(f"{a.region}: {len(rows)} candidates, {sum(1 for d in rows if d['have'])} already have a shape")
    for d in rows[:a.top]:
        print(f"{d['score']:5.1f} {d['airport']} {d['km']:5.1f} km {d['kind'][:18]:18} {d['area_m2']:7} m2 h={d['height_m']} "
              f"{d['lat']},{d['lon']} {d['name']} {d['wikidata'] or ''} {'HAVE' if d['have'] else ''}")


if __name__ == "__main__":
    main()
