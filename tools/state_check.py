"""Checks for adding a state (docs/ADDING-A-STATE.md). They read the built data and change nothing.

  tools/.venv/bin/python tools/state_check.py buildings [ICAO ...]   where OSM is thin: buildings from OSM and from Google
      Open Buildings within 10 km of each airport, against the built-up land there (ESA WorldCover). Needs steps 04 and 19
  tools/.venv/bin/python tools/state_check.py airports [ICAO ...]    the built runways against the AAI eAIP extract
      (tools/ref/aerodromes_aip.json) and OurAirports: numbers, length, width, elevation, place, ILS. Needs steps 05, 09 and 14.
      "!" lines are to be explained or put right; exit 1 when there are any
  tools/.venv/bin/python tools/state_check.py boxes <pack id> "<State>" ["<Union territory>" ...]   the "boxes" that pack needs in
      game/core/scenery/regions.json: the 30,720 m squares that are mostly these states' and would go to another pack
  tools/.venv/bin/python tools/state_check.py packs                  which download holds each state's tiles and airports, from
      the OSM state borders. Exit 1 when an airport is not in the pack that holds most of its state. About 30 s

OSM is thin below THIN buildings per built-up km2 (from the airports measured 2026-12-26, table in ADDING-A-STATE.md): then
the region file needs "open_buildings" (tools/43_open_buildings.py). It is a guide: look at the satellite picture as well.
"""
import collections
import gzip
import json
import sys
from pathlib import Path

import numpy as np

import common as c

THIN = 400.0
LENGTH_M = 60.0  # step 09 moves an OSM runway out to the published end from this difference on
NEAR = 10000.0
CELL = 30720.0  # the squares pack borders follow: a tile and the coarser one over it stay in one pack
BUILT = 5  # 19_worldcover.py code
# A state whose border relation is cut off by the edge of its extract is put together from its districts (admin_level 5).
BY_DISTRICT = {
    "Goa": ("North Goa", "South Goa"),
    "Maharashtra": ("Ahilyanagar District", "Akola District", "Amravati", "Beed District", "Bhandara", "Buldhana District",
                    "Chandrapur", "Chhatrapati Sambhajinagar District", "Dharashiv District", "Dhule District", "Gadchiroli",
                    "Gondiya", "Hingoli", "Jalgaon District", "Jalna District", "Kolhapur District", "Latur District",
                    "Mumbai City District", "Mumbai Suburban District", "Nanded District", "Nandurbar", "Nashik District",
                    "Palghar", "Parbhani District", "Pune District", "Raigad", "Ratnagiri", "Sangli District", "Satara",
                    "Sindhudurg", "Solapur District", "Thane", "Wardha", "Washim", "Yavatmal District"),
}


def airports():
    return [a for a in json.loads((c.OUT / "airports.json").read_text()) if a.get("icao")]


def tiles_near(x, y, r, level=0):
    s = c.TILE_SIZE * 2 ** level
    return [(i, j) for i in range(int((x - r) // s), int((x + r) // s) + 1) for j in range(int((y - r) // s), int((y + r) // s) + 1)]


def built_km2(x, y, r=NEAR):
    """WorldCover built-up land within r of a point, None without tiles. The finest level a region has: 0 (Mumbai) or 1."""
    n = c.IMG_N
    for level in (0, 1, 2):
        total, seen, size = 0.0, False, c.TILE_SIZE * 2 ** level
        px = size / n
        for i, j in tiles_near(x, y, r, level):
            f = c.OUT / "terrain" / "wc" / str(level) / f"{i}_{j}.r8.gz"
            if f.exists():
                seen = True
                a = np.frombuffer(gzip.decompress(f.read_bytes()), np.uint8).reshape(n, n)
                gx = i * size + (np.arange(n) + 0.5) * px - x
                gy = (j + 1) * size - (np.arange(n) + 0.5) * px - y  # row 0 = north
                total += np.count_nonzero((a == BUILT) & (gx[None, :] ** 2 + gy[:, None] ** 2 <= r * r)) * px * px / 1e6
        if seen:
            return total
    return None


def count(x, y, r=NEAR):
    """(OSM buildings, those with a real height, Google outlines) within r of a point."""
    from building import tags as BT
    osm = high = google = 0
    for i, j in tiles_near(x, y, r):
        f = c.OUT / "osm" / "buildings" / f"{i}_{j}.bin"
        for b in BT.read_tile(f) if f.exists() else ():
            p = b.rings[0][0][0]
            if (p[0] - x) ** 2 + (p[1] - y) ** 2 > r * r:
                continue
            if b.id >= BT.FILL_ID:
                google += 1
            else:
                osm += 1
                high += b.tagged_height() is not None
    return osm, high, google


def buildings(wanted):
    print("airport      OSM  with height    Google  built km2  OSM/km2")
    for a in sorted(airports(), key=lambda a: a["icao"]):
        if wanted and a["icao"] not in wanted:
            continue
        osm, high, google = count(a["x"], a["y"])
        km2 = built_km2(a["x"], a["y"])
        per = osm / km2 if km2 else 0.0
        note = "no land cover: run step 19" if km2 is None else "no built-up land" if km2 < 0.5 else ""
        note = note or ("" if per >= THIN else "thin, filled by Google" if google else "THIN: add open_buildings")
        print(f"{a['icao']:7} {osm:8,} {high:12,} {google:9,} {km2 or 0:10.1f} {per:8.0f}  {note}")
    return 0


def compare(icao, aip, built, ours, real_ils):
    """Lines about one airport: what the built runways and OurAirports say against the eAIP entry (None: it has none)."""
    out = []
    names = {"/".join(sorted(e["ident"] for e in r["ends"])): r for r in built}
    if aip is None:
        out.append("  not in the eAIP extract: runways from OSM, no published distances or lights; look for another source")
        near = {"/".join(sorted((r["le"]["ident"], r["he"]["ident"]))): r["length_m"] 
                for r in ours.get("runways", ()) if r.get("length_m") and r.get("le") and r.get("he")}
        for k, r in names.items():
            if k not in near:
                out.append(f"! {k}: OurAirports has no such runway ({', '.join(near) or 'none'})")
            elif abs(near[k] - r["length"]) > LENGTH_M:
                out.append(f"! {k}: {r['length']:.0f} m built, {near[k]:.0f} m in OurAirports")
        return out
    for a in aip["runways"]:
        k = "/".join(sorted(a["ends"]))
        r = names.pop(k, None)
        if r is None:
            out.append(f"! {k}: published, not built")
            continue
        own = r["length"] - sum(e.get("rex", 0.0) for e in r["ends"])  # without the pavement step 09 marked as a stopway
        if a.get("length") and abs(a["length"] - own) > LENGTH_M:
            out.append(f"! {k}: {own:.0f} m built, {a['length']:.0f} m published")
        if a.get("width") and abs(a["width"] - r["width"]) > 1.0:
            out.append(f"! {k}: {r['width']:.0f} m wide built, {a['width']:.0f} m published")
    out += [f"! {k}: built, not published (closed, or a taxiway?)" for k in names]
    if aip.get("elev_ft") is not None and abs(ours["elev_m"] - aip["elev_ft"] * 0.3048) > 1.0:
        out.append(f"! elevation {ours['elev_m']:.1f} m, published {aip['elev_ft'] * 0.3048:.1f} m")
    out.append("  real ILS: " + (", ".join(real_ils) or "none published"))
    return out


def airports_check(wanted):
    aip = json.loads((c.ROOT / "tools/ref/aerodromes_aip.json").read_text())
    built, ils = json.loads((c.OUT / "runways.json").read_text())["runways"], json.loads((c.OUT / "ils.json").read_text())
    bad = 0
    print(f"eAIP cycle {aip['cycle']}")
    for a in sorted(airports(), key=lambda a: a["icao"]):
        icao = a["icao"]
        rw = [r for r in built if r["airport"] == icao]
        if (wanted and icao not in wanted) or not rw:
            continue
        real = [f"{i['runway']} {i['ident']} {i['freq_mhz']}" for i in ils if i["airport"] == icao and not i["simulated"]]
        lines = compare(icao, aip["aerodromes"].get(icao), rw, a, real)
        bad += sum(ln.startswith("!") for ln in lines)
        print(f"{icao} {a['name']}: " + ", ".join(f"{'/'.join(e['ident'] for e in r['ends'])} {r['length']:.0f} x {r['width']:.0f} m" for r in rw))
        print("\n".join(lines))
    print(f"{bad} lines to explain")
    return 1 if bad else 0


def states():
    """{name: polygon in world metres} from the OSM extracts."""
    import osmium
    import shapely
    from shapely import wkb
    import osm_regions as R
    fab, fwd = osmium.geom.WKBFactory(), c.transformer()
    found = {"4": collections.defaultdict(list), "5": collections.defaultdict(list)}
    flt = osmium.filter.TagFilter(("admin_level", "4"), ("admin_level", "5"))
    for path in (p for p in R.PBFS if p.exists()):
        for o in osmium.FileProcessor(str(path)).with_areas(flt).with_filter(flt):
            if o.is_area() and o.tags.get("boundary") == "administrative":
                g = shapely.transform(wkb.loads(fab.create_multipolygon(o), hex=True), fwd.many)
                found[o.tags["admin_level"]][o.tags.get("name:en") or o.tags.get("name") or "?"].append(g)
    out = {k: shapely.union_all(v) for k, v in found["4"].items() if k != "?" and "border" not in k and shapely.union_all(v).area > 25e6}
    for state, names in BY_DISTRICT.items():
        out[state] = shapely.union_all([g for n in names for g in found["5"].get(n, ())])
    known = shapely.union_all(list(out.values())).buffer(1000.0)
    lost = sorted(n for n, v in found["5"].items() if not known.contains(shapely.union_all(v).representative_point()))
    if lost:
        print("districts of no known state (add them to BY_DISTRICT):", ", ".join(lost))
    for g in out.values():
        shapely.prepare(g)
    return out


def rectangles(cells):
    """[west, south, east, north] boxes in cell units that cover exactly these (i, j) cells."""
    left, out = set(cells), []
    while left:
        i, j = min(left, key=lambda c_: (c_[1], c_[0]))
        w = 1
        while (i + w, j) in left:
            w += 1
        h = 1
        while all((i + k, j + h) in left for k in range(w)):
            h += 1
        left -= {(i + a, j + b) for a in range(w) for b in range(h)}
        out.append([i, j, i + w, j + h])
    return out


def boxes(pack, names, borders, regs):
    """Boxes (metres) for the pack of these states: the cells mostly theirs that would go to another pack without them."""
    import shapely
    wrong = [n for n in names if n not in borders]
    if wrong:
        sys.exit(f"no such state in the OSM extracts: {', '.join(wrong)}. There are: {', '.join(sorted(borders))}")
    rest = [{**r, "boxes": []} if r["id"] == pack else r for r in regs]
    x0, y0, x1, y1 = shapely.union_all([borders[n] for n in names]).bounds
    cells = []
    for i in range(int(x0 // CELL), int(x1 // CELL) + 1):
        for j in range(int(y0 // CELL), int(y1 // CELL) + 1):
            q = shapely.box(i * CELL, j * CELL, (i + 1) * CELL, (j + 1) * CELL)
            share = {n: g.intersection(q).area for n, g in borders.items() if g.intersects(q)}
            if share and max(share.values()) > 0 and max(share, key=share.get) in names:
                if sp_region_at((i + 0.5) * CELL, (j + 0.5) * CELL, rest) != pack:
                    cells.append((i, j))
    return [[v * CELL for v in b] for b in rectangles(cells)]


def sp_region_at(e, n, regs):
    sys.path.insert(0, str(Path(__file__).resolve().parent / "package"))
    import scenery_pack as sp
    return sp.region_at(e, n, regs)


def packs():
    import shapely
    sys.path.insert(0, str(Path(__file__).resolve().parent / "package"))
    import scenery_pack as sp
    regs, borders = sp.regions(), states()
    labels = {r["id"]: r["label"] for r in regs}

    def state(x, y):
        return next((k for k, g in borders.items() if shapely.contains_xy(g, x, y)), None)

    tally = collections.defaultdict(collections.Counter)
    for f in (c.OUT / "terrain" / "h" / "0").iterdir():
        i, j = map(int, f.name.split(".")[0].split("_"))
        x, y = (i + 0.5) * c.TILE_SIZE, (j + 0.5) * c.TILE_SIZE
        s = state(x, y)
        if s:
            tally[s][sp.region_at(x, y, regs)] += 1
    for s, n in sorted(tally.items()):
        print(f"{s}: " + ", ".join(f"{labels[r]} {k}" for r, k in n.most_common()))
    bad = 0
    for a in airports():
        s = state(a["x"], a["y"])
        if s in tally:
            home, got = tally[s].most_common(1)[0][0], sp.region_at(a["x"], a["y"], regs)
            if got != home:
                bad += 1
                print(f"WRONG PACK: {a['icao']} is in {s} ({labels[home]}) but in the {labels[got]} pack")
    print("every airport is in its state's pack" if not bad else f"{bad} airports in the wrong pack")
    return 1 if bad else 0


if __name__ == "__main__":
    if len(sys.argv) < 2 or sys.argv[1] not in ("buildings", "airports", "boxes", "packs"):
        sys.exit(__doc__)
    if sys.argv[1] == "boxes":
        if len(sys.argv) < 4:
            sys.exit(__doc__)
        regions = json.loads((c.ROOT / "game/core/scenery/regions.json").read_text())["regions"]
        print(",\n".join(str(b) for b in boxes(sys.argv[2], sys.argv[3:], states(), regions)) or "none: every square is in that pack already")
        sys.exit(0)
    sys.exit(packs() if sys.argv[1] == "packs" else {"buildings": buildings, "airports": airports_check}[sys.argv[1]](sys.argv[2:]))
