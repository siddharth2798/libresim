"""Where the perimeter wall of each airport stands -> game/world/airport_walls.json (committed; drawn by world/airport_walls.gd).
Rules and sources: docs/knowledge/airports/india_all_aerodromes.md section 5. Run by hand, not by run.sh, after an airport is
added or the OSM extracts are renewed (needs data/):

    tools/.venv/bin/python tools/airport_walls.py            # --fresh reads the OSM extracts again (a few minutes)

The line is the OSM outline of the aerodrome. Where AAI publishes surveyed wall points (AD 2.10) that outline runs within a
few metres of nearly all of them, so it is a trace of the wall and not only a land plot. Each metre counts as
  aip   a surveyed wall or fence point lies within NEAR_M along the line
  map   OSM tags it as a wall or fence
  est   only the outline is known: an estimate
A line that runs along a road is moved off its carriageway. Cut out: gates where a road crosses, buildings that are the boundary themselves, water, and what would stand on taxiways,
aprons or stands. An estimated stretch inside the graded strip of a runway is left out too (a published or mapped one stays:
Mumbai's real fence stands inside its strip). An airport without an outline gets no wall.
How each wall looks and how high it is comes from tools/ref/airport_wall_looks.json: dated photos, or marked as an estimate.
Test: tools/test_airport_walls.py.
"""
import json
import sys
from pathlib import Path

import numpy as np
import shapely
from shapely.geometry import LineString, MultiLineString, Point, Polygon
from shapely.geometry.polygon import orient

ROOT = Path(__file__).parent.parent
OUT = ROOT / "game" / "world" / "airport_walls.json"
LOOKS = ROOT / "tools" / "ref" / "airport_wall_looks.json"
LOOK_KEYS = ("kind", "style", "body", "pier", "coping", "mortar", "bay_m", "rows", "stain", "base_m", "wall_m", "top_m", "coil")
OUTLINE_WAYS = {"VILH": 104798732, "VOCC": 59097088}  # not in osm/aerodromes.json: Leh's own extract; INS Garuda's naval base
NEAR_M = 30.0  # a surveyed point vouches for this much of the line on each side
ON_M = 8.0  # as near as this, a surveyed point or a tagged barrier is the same wall as the line
MIN_PIECE = 6.0
ROAD_KINDS = 8  # ways_extract kinds below this are roads for vehicles (service roads included, tracks not)


def looks(doc):
    """{airport: look} and {airport: (look, (lat, lon), within_m)} of a front that differs, every value filled in."""
    fill = lambda v: {k: v.get(k, doc["default"][k]) for k in LOOK_KEYS}
    air = doc["airports"]
    return {k: fill(v) for k, v in air.items()}, {
        k: (fill(v["front"]), v["front"]["at"], v["front"]["within_m"]) for k, v in air.items() if "front" in v}


def photo_height(seen, doc):
    """(wall, wire or None) in metres from the rows of a level street picture: its horizon is at the camera's height."""
    wire, top, foot = seen["px"]
    m = (doc["camera_m"] - seen.get("raise_m", 0.0)) / (foot - doc["horizon"])
    return (foot - top) * m, None if wire is None else (top - wire) * m


def evidence(line, surveyed, tagged):
    """(aip, map) geometries: the parts of line vouched for by the surveyed points and by the tagged barriers."""
    near = [p.buffer(NEAR_M) for p in surveyed if p.distance(line) <= ON_M]
    aip = line.intersection(shapely.union_all(near)) if near else LineString()
    mapped = line.intersection(tagged.buffer(ON_M)) if tagged is not None and not tagged.is_empty else LineString()
    return aip, mapped.difference(aip.buffer(0.01)) if not aip.is_empty else mapped


def strip_zone(ends):
    """The graded strip of a runway: 75 m each side (40 m under 1200 m long) and 60 m past the ends."""
    a, b = np.array(ends[0], float), np.array(ends[1], float)
    u = (b - a) / np.linalg.norm(b - a)
    half = 75.0 if np.linalg.norm(b - a) >= 1200.0 else 40.0
    return LineString([a - 60.0 * u, b + 60.0 * u]).buffer(half, cap_style="flat")


def gates(line, roads):
    """[(LineString, half-width)] -> the openings where they cross the line."""
    out = []
    for road, hw in roads:
        x = line.intersection(road)
        for g in getattr(x, "geoms", [x]):
            if not g.is_empty:
                out.append(g.centroid.buffer(hw + 2.0))
    return shapely.union_all(out) if out else Polygon()


def off_roads(line, roads, area):
    """The line moved sideways off the carriageway of a road that runs along it (toward the airfield if it lies on the road)."""
    near = [(r, hw + 1.0) for r, hw in roads if r.distance(line) < hw + 1.0]
    if not near:
        return line
    pts = [np.array(q, float) for q in line.segmentize(6.0).coords]
    for k, p in enumerate(pts):
        for road, need in near:
            d = road.distance(Point(p))
            if d >= need:
                continue
            foot = np.array(road.interpolate(road.project(Point(p))).coords[0])
            v = p - foot
            if d < 0.5:
                t = pts[min(k + 1, len(pts) - 1)] - pts[max(k - 1, 0)]
                v = np.array([-t[1], t[0]])
                if not area.contains(Point(p + v / max(np.linalg.norm(v), 1e-6) * need)):
                    v = -v
            p = foot + v / max(np.linalg.norm(v), 1e-6) * need
        pts[k] = p
    return LineString(pts)


def pieces(geom):
    """The lines of a geometry, joined where they touch, at least MIN_PIECE long."""
    ls = [g for g in getattr(geom, "geoms", [geom]) if g.geom_type == "LineString" and g.length > 0.0]
    if not ls:
        return []
    m = shapely.line_merge(MultiLineString(ls), directed=True)
    return [g for g in getattr(m, "geoms", [m]) if g.length >= MIN_PIECE]


def wall(ring, surveyed, tagged, all_tagged, roads, solid, pavement, strips):
    """(lines, {"aip", "map", "est": metres}) of one outline. all_tagged: the outline itself is tagged as a wall.
    solid: buildings and water. pavement: taxiways, aprons and stands with their clearance."""
    ring = orient(Polygon(ring)).exterior.coords  # anticlockwise: outside is on the right of every piece (the wire leans out)
    line = LineString(ring)
    aip, mapped = evidence(line, surveyed, tagged)
    if all_tagged:
        mapped = line.difference(aip.buffer(0.01)) if not aip.is_empty else line
    known = shapely.union_all([aip.buffer(0.05), mapped.buffer(0.05)])
    keep = line.difference(solid.union(pavement).union(gates(line, roads)))
    keep = keep.difference(strips.difference(known))
    out = pieces(keep)
    total = sum(g.length for g in out)
    area = Polygon(ring).buffer(0)
    moved = [off_roads(g, roads, area) for g in out]
    m = {k: sum(g.intersection(e.buffer(0.05)).length for g in out) if not e.is_empty else 0.0 for k, e in (("aip", aip), ("map", mapped))}
    m["est"] = max(0.0, total - m["aip"] - m["map"])
    return moved, {k: round(v) for k, v in m.items()}


# --- reading data/

def barriers(boxes, fresh):
    """Tagged barriers and closed military or aerodrome ways near the runways, cached in osm/airport_barriers.json."""
    import common as c
    import osm_regions as R
    cache = c.OUT / "osm" / "airport_barriers.json"
    if cache.exists() and not fresh:
        return json.loads(cache.read_text())
    import osmium
    fwd, out = c.transformer(), []
    for path in R.pbf_paths():
        fp = osmium.FileProcessor(str(path)).with_locations().with_filter(osmium.filter.EntityFilter(osmium.osm.WAY)) \
            .with_filter(osmium.filter.KeyFilter("barrier", "aeroway", "military", "landuse"))
        for o in fp:
            kind = o.tags.get("barrier")
            if kind not in ("wall", "fence") and o.id not in OUTLINE_WAYS.values():
                continue
            pts = [fwd(n.lon, n.lat) for n in o.nodes if n.location.valid()]
            if len(pts) > 1 and any(b[0] < x < b[2] and b[1] < y < b[3] for b in boxes.values() for x, y in pts):
                out.append({"id": o.id, "kind": kind or "outline", "wall": o.tags.get("wall", ""),
                            "pts": [[round(x, 1), round(y, 1)] for x, y in pts]})
    cache.write_text(json.dumps(out))
    return out


def ways_in(z, box):
    """[(LineString, half-width)] of the vehicle roads touching a box (z: osm/ways.npz)."""
    import road_raster as rr
    p, off = z["pts"], z["off"]
    hit = np.flatnonzero((p[:, 0] > box[0]) & (p[:, 0] < box[2]) & (p[:, 1] > box[1]) & (p[:, 1] < box[3]))
    out = []
    for w in np.unique(np.searchsorted(off, hit, side="right") - 1):
        if z["kind"][w] < ROAD_KINDS and off[w + 1] - off[w] > 1:
            out.append((LineString(p[off[w]:off[w + 1]].astype(float)), float(rr.HW_DRAWN[z["kind"][w]])))
    return out


def solids(ring, water):
    """Buildings on the line and water, as one geometry."""
    import common as c
    from building import tags as BT
    line = LineString(ring)
    x0, y0, x1, y1 = line.bounds
    out = [w for w in water if w.intersects(line)]
    for ty in range(int(y0 // c.TILE_SIZE), int(y1 // c.TILE_SIZE) + 1):
        for tx in range(int(x0 // c.TILE_SIZE), int(x1 // c.TILE_SIZE) + 1):
            f = c.OUT / "osm" / "buildings" / f"{tx}_{ty}.bin"
            for b in BT.read_tile(f) if f.exists() else []:
                for outer, _ in b.rings:
                    if len(outer) > 2:
                        p = Polygon(outer).buffer(0.5)
                        if p.intersects(line):
                            out.append(p)
    return shapely.union_all(out) if out else Polygon()


def pavement(ops, aero, box):
    """Taxiways, aprons and stands with room for a wing."""
    b = shapely.box(*box)
    out = [LineString(l["pts"]).buffer(20.0) for l in aero["lines"] if len(l["pts"]) > 1 and l["kind"] == "taxiway"]
    out += [Polygon(a["pts"]).buffer(8.0) for a in aero["areas"] if len(a["pts"]) > 3]
    out += [Point(s["x"], s["y"]).buffer(30.0) for s in ops.get("stands", [])]
    out = [g for g in out if g.intersects(b)]
    return shapely.union_all(out) if out else Polygon()


def main():
    import common as c
    fwd, osm = c.transformer(), c.OUT / "osm"
    runways = json.loads((c.OUT / "runways.json").read_text())["runways"]
    ops, aero = json.loads((c.OUT / "airport_ops.json").read_text()), json.loads((osm / "aeroways.json").read_text())
    facts = json.loads((ROOT / "tools/ref/aerodromes_india.json").read_text())["aerodromes"]
    outlines = [d["pts"] for d in json.loads((osm / "aerodromes.json").read_text()) if len(d["pts"]) > 3]
    lakes = [Polygon(w["o"], [i for i in w["i"] if len(i) > 3]).buffer(0)
             for w in json.loads((osm / "water.json").read_text()) if len(w["o"]) > 3]
    ways = {k: v for k, v in np.load(osm / "ways.npz").items()}
    boxes = {}
    for r in runways:
        for e in r["ends"]:
            b = boxes.setdefault(r["airport"], [1e9, 1e9, -1e9, -1e9])
            b[:] = [min(b[0], e["x"] - 2500), min(b[1], e["y"] - 2500), max(b[2], e["x"] + 2500), max(b[3], e["y"] + 2500)]
    bars = barriers(boxes, "--fresh" in sys.argv)
    look, fronts = looks(json.loads(LOOKS.read_text()))
    drawn, doc = {}, {}
    for icao in sorted(boxes):
        ends = [[(e["x"], e["y"]) for e in r["ends"]] for r in runways if r["airport"] == icao]
        mid = MultiLineString(ends)
        rings = [p for p in outlines if Polygon(p).buffer(0).intersects(mid)]
        rings += [b["pts"] for b in bars if b["id"] == OUTLINE_WAYS.get(icao)]
        if not rings:
            print(f"{icao}: no outline, no wall")
            continue
        if icao not in look:
            sys.exit(f"{icao}: say what its wall looks like in {LOOKS.relative_to(ROOT)} (from pictures, or as an estimate)")
        tagged = shapely.union_all([LineString(b["pts"]) for b in bars if b["kind"] != "outline"
                                    and LineString(b["pts"]).distance(LineString(rings[0])) < 3000.0])
        surveyed = [Point(fwd(p[1], p[0])) for p in (facts.get(icao) or {}).get("boundary", [])]
        lines, metres = [], {"aip": 0, "map": 0, "est": 0}
        for ring in rings:
            box = LineString(ring).buffer(50.0).bounds
            own = any(b["id"] == OUTLINE_WAYS.get(icao) and b["wall"] for b in bars)
            got, m = wall(ring, surveyed, tagged, own, ways_in(ways, box), solids(ring, [w for w in lakes if w.intersects(shapely.box(*box))]),
                          pavement(ops.get(icao, {}), aero, box), shapely.union_all([strip_zone(e) for e in ends]))
            lines += got
            metres = {k: metres[k] + m[k] for k in metres}
        groups = {icao: lines}
        drawn[icao] = look[icao]
        if icao in fronts:
            drawn[icao + " front"], (lat, lon), within = fronts[icao]
            disc = Point(fwd(lon, lat)).buffer(within)
            groups = {icao: [p for g in lines for p in pieces(g.difference(disc))],
                      icao + " front": [p for g in lines for p in pieces(g.intersection(disc))]}
        parts = [{"look": k, "lines": [[round(v, 1) for xy in g.simplify(0.25).coords for v in xy] for g in ls]} for k, ls in groups.items()]
        doc[icao] = {"metres": metres, "parts": parts}
        print(f"{icao}: outline {sum(LineString(r).length for r in rings):.0f} m, {drawn[icao]['kind']} {sum(metres.values())} m in "
              f"{sum(len(p['lines']) for p in parts)} pieces, {metres}")
    head = {"_doc": "Perimeter walls and fences, ENU metres [x, y, x, y, ...]. Written by tools/airport_walls.py; do not edit. metres: aip = "
            "surveyed by AAI, map = tagged in OSM, est = only the outline is known. looks: from tools/ref/airport_wall_looks.json. "
            "Map data (c) OpenStreetMap contributors, ODbL."}
    faces = ",\n".join(f'  "{k}": ' + json.dumps(v, separators=(",", ":")) for k, v in drawn.items())
    body = ",\n".join(f'  "{k}": ' + json.dumps(v, separators=(",", ":")) for k, v in doc.items())
    OUT.write_text(json.dumps(head, indent=1)[:-2] + ',\n "looks": {\n' + faces + '\n },\n "airports": {\n' + body + "\n }\n}\n")
    print(f"{OUT.name}: {OUT.stat().st_size / 1e3:.0f} KB")


if __name__ == "__main__":
    main()
