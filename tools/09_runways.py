"""Merged OSM runways + taxiways -> data/processed/runways.json (for rendering and start positions).

runways:  [{airport, ends: [{ident, x, y, h, heading_true}, {...}], width, length, surface}]
          surface: "asphalt" | "concrete", from the OurAirports runway nearest this one (airports.json, 05); the game
          reads r.get("surface", "asphalt") so files written before this key still load
taxiways: [{width, width_known, pts: [[x, y, h], ...]}]   (heights sampled from the flattened DEM; width_known: OSM
          gave a width, so the game paints edge lines; else width is TAXI_W)
AIP (tools/ref/aerodromes_aip.json, eAIP AD 2.12/2.13) at the aerodromes it lists: designators and widths from the AIP;
a runway the AIP does not publish becomes a taxiway; a published runway end (plus its stopway) more than AIP_EXTEND
beyond the OSM end moves the paved end out to it (VOGO). Optional end keys (older files lack them; 0 / true when absent):
  thr (m from the paved end to the landing threshold), rex (m from the paved end to the runway extremity: pavement
  before it is stopway / blast pad, not runway), tora, lda (declared, m), landing / takeoff (false: not available in
  that direction), lights (AD 2.14 facts: approach, approach_m, papi, papi_deg, papi_m, edge_m, centreline, centre_m,
  tdz, wing, threshold, end, stopway; the key list is in the AIP file's _doc).
aerodromes: {icao: AD 2.15 facts (beacon {fpm, colours} or null, ldi {lit, x, y, est, ...}, wdi_lit)} for the AIP
aerodromes (older files lack the key).
Run after 02_dem_tiles.py (both regions: re-run once the corridor level-0 heights exist).
"""
import json
import math

import numpy as np

import common as c
import flatten

TAXI_W = 15.0
MISSING = set()  # level-0 height tiles not generated yet (heights 0 there)
AIP_FILE = c.ROOT / "tools" / "ref" / "aerodromes_aip.json"
AIP_SNAP = 15.0  # offsets below this are survey noise: the paved end is the threshold
AIP_EXTEND = 60.0  # a published end + stopway beyond the paved end by more than this moves the end out
FAR_M = 50_000.0  # a runway farther than this from every listed airport is none of theirs (airport_of)
AIP_ACROSS = 60.0  # both AIP thresholds within this of the sim axis: that runway


def load_heights():
    meta = json.loads((c.OUT / "terrain" / "meta.json").read_text())
    n = meta["tile_n"]
    cache = {}

    def h(x, y):
        tx, ty = math.floor(x / c.TILE_SIZE), math.floor(y / c.TILE_SIZE)
        if (tx, ty) not in cache:
            p = c.OUT / "terrain" / "h" / "0" / f"{tx}_{ty}.r16"
            cache[(tx, ty)] = (np.fromfile(p, "<u2").reshape(n + 1, n + 1) * meta["h_scale"] + meta["h_offset"]
                               if p.exists() else np.zeros((n + 1, n + 1)))
            if not p.exists():
                MISSING.add((tx, ty))

        a = cache[(tx, ty)]
        fx, fy = (x - tx * c.TILE_SIZE) / c.DEM_RES, (y - ty * c.TILE_SIZE) / c.DEM_RES
        i, j = min(int(fx), n - 1), min(int(fy), n - 1)
        u, v = fx - i, fy - j
        return float((a[j, i] * (1 - u) + a[j, i + 1] * u) * (1 - v) + (a[j + 1, i] * (1 - u) + a[j + 1, i + 1] * u) * v)
    return h


def ident(hdg):
    n = round(hdg / 10) % 36
    return f"{n or 36:02d}"


def on_segment(pts, p0, p1, tol=40.0):
    """True when the OSM way pts lies along the merged runway p0-p1 (every point within tol m of its line and
    between its ends): its ref names this runway. Nearness alone is not enough: at VILH the 07L/25R strip lies 90 m
    beside 07R/25L, and both took 07R/25L (the first ref found near their middles)."""
    L = float(np.hypot(*(p1 - p0)))
    u = (p1 - p0) / L
    for x, y in pts:
        d = np.array([x, y]) - p0
        if abs(float(d[0] * u[1] - d[1] * u[0])) > tol or not -tol <= float(d @ u) <= L + tol:
            return False
    return True


def published(ref):
    """{ICAO: entry}: the AIP's aerodromes, and those known from another official paper only ("other_papers")."""
    return {**ref.get("other_papers", {}), **ref["aerodromes"]}


def without_earth_strips(lines, near=2000.0):
    """The runway ways without unnamed bare-earth strips beside a longer runway (VOJK): the game's runways are all paved."""
    span = lambda l: math.dist(l["pts"][0], l["pts"][-1])
    earth = lambda l: not l["ref"] and l.get("surface") in ("ground", "earth", "dirt")
    return [l for l in lines if not (earth(l) and any(
        not earth(o) and span(o) > 0 and math.dist(o["pts"][0], l["pts"][0]) < near for o in lines))]


def airport_of(airports, mid):
    """The airport whose reference point is nearest to a runway's middle, None when that is over FAR_M away: a field no
    list has yet (Vijayapura, paved but not open in 2026) must not get the name of a heliport 120 km off."""
    ap = min(airports, key=lambda a: math.hypot(a["x"] - mid[0], a["y"] - mid[1]))
    return ap if math.hypot(ap["x"] - mid[0], ap["y"] - mid[1]) <= FAR_M else None


def drop_shadow_runways(merged, max_offset=300.0, max_angle_deg=5.0):
    """OSM sometimes tags a parallel taxiway or an old strip as aeroway=runway (e.g. VOGO: an
    unnamed 1289 m "08/26" 145 m south of the real runway). Drop a runway that has no published
    designator (no "nn/nn" ref) and lies parallel to, within max_offset m of, and alongside a
    longer runway. Returns (kept [(p0, p1, w, refs)], dropped [(p0, p1, w)])."""
    keep, drop = [], []
    for i, (p0, p1, w, refs) in enumerate(merged):
        L = np.hypot(*(p1 - p0))
        u = (p1 - p0) / L
        shadow = False
        for j, (q0, q1, _, _) in enumerate(merged):
            M = np.hypot(*(q1 - q0))
            if j == i or refs or M <= L:
                continue
            v = (q1 - q0) / M
            if abs(float(u @ v)) < math.cos(math.radians(max_angle_deg)):
                continue
            mid = (p0 + p1) / 2 - q0
            along = float(mid @ v)
            if abs(float(mid[0] * v[1] - mid[1] * v[0])) < max_offset and -L / 2 < along < M + L / 2:
                shadow = True
                break
        (drop if shadow else keep).append((p0, p1, w) if shadow else (p0, p1, w, refs))
    for p0, p1, w in drop:
        print(f"dropped runway-tagged parallel strip {np.hypot(*(p1 - p0)):.0f} m at ({p0[0]:.0f}, {p0[1]:.0f})")
    return keep, drop


def surface_of(ap, p0, p1, max_off=600.0):
    """"concrete" or "asphalt" for the OSM runway p0-p1 from the OurAirports runway of airport ap whose ends are
    nearest (OurAirports codes: CON / CONC / PEM / "concrete" ... are concrete; anything else paved is asphalt)."""
    best, best_d = None, max_off
    for r in ap.get("runways", []):
        le, he = r.get("le"), r.get("he")
        if not le or not he:
            continue
        d = min(math.hypot(le["x"] - p0[0], le["y"] - p0[1]) + math.hypot(he["x"] - p1[0], he["y"] - p1[1]),
                math.hypot(le["x"] - p1[0], le["y"] - p1[1]) + math.hypot(he["x"] - p0[0], he["y"] - p0[1])) / 2
        if d < best_d:
            best, best_d = r, d
    code = (best or {}).get("surface", "").upper()
    return "concrete" if code.startswith(("CON", "PEM")) or "CONCRETE" in code else "asphalt"


def _along(a, u, lat_lon, fwd):
    """Metres along unit u from a to the AIP point [lat, lon]."""
    return float((np.array(fwd(lat_lon[1], lat_lon[0])) - a) @ u)


def aip_match(p0, p1, aip_rw, fwd):
    """{0: AIP ident of the end at p0, 1: at p1} when both AIP thresholds of aip_rw lie on the axis p0-p1, else None."""
    L = float(np.hypot(*(p1 - p0)))
    u = (p1 - p0) / L
    pos = {}
    for name, e in aip_rw["ends"].items():
        q = np.array(fwd(e["thr"][1], e["thr"][0])) - p0
        if abs(float(q[0] * u[1] - q[1] * u[0])) > AIP_ACROSS or not -800.0 < float(q @ u) < L + 800.0:
            return None
        pos[name] = float(q @ u)
    if len(pos) != 2:
        return None
    a, b = sorted(pos, key=pos.get)
    return {0: a, 1: b}


def aip_extend(p0, p1, aip_rw, names, fwd):
    """(p0, p1), each moved out to the published runway end beyond it plus its stopway (the reciprocal's END) when that
    END lies more than AIP_EXTEND past it: OSM missed runway (VOGO: the way stops 201 m short of END 26). A stopway
    alone is not added (VAPO's OSM pavement stops inside its published stopways; the ground there is not levelled)."""
    ends = [p0, p1]
    for i in (0, 1):
        a, b = ends[i], ends[1 - i]
        u = (b - a) / np.hypot(*(b - a))
        rec = aip_rw["ends"][names[1 - i]]  # the reciprocal direction ends at this side
        if rec.get("end") and -_along(a, u, rec["end"], fwd) > AIP_EXTEND:
            out = float(rec.get("stopway") or 0.0) - _along(a, u, rec["end"], fwd)
            if out > 0.0:
                ends[i] = a - u * out
                print(f"runway end {names[i]} moved out {out:.0f} m to the AIP runway end and stopway")
    return ends[0], ends[1]


def aerodrome_facts(icao, facts, aero, runways, fwd):
    """AD 2.15 facts of one aerodrome for runways.json: the landing T gets x, y (ENU) and heading_true (its landing
    direction, when the AIP places it from a threshold) where a position is known or estimated; else only `lit`."""
    out = json.loads(json.dumps(facts))
    ldi = out.get("ldi")
    if not ldi:
        return out
    if "thr" in ldi:
        for r in (r for r in runways if r["airport"] == icao):
            for i, e in enumerate(r["ends"]):
                if e["ident"] == ldi["thr"]:
                    a, b = np.array([e["x"], e["y"]]), np.array([r["ends"][1 - i]["x"], r["ends"][1 - i]["y"]])
                    u = (b - a) / np.linalg.norm(b - a)
                    p = a + u * (e.get("thr", 0.0) + ldi["along"]) + np.array([-u[1], u[0]]) * ldi["off"]
                    ldi.update(x=round(float(p[0]), 1), y=round(float(p[1]), 1), heading_true=e["heading_true"])
    elif "arp_m" in ldi:
        x, y = fwd(aero["arp"][1], aero["arp"][0])
        brg = math.radians(ldi["arp_brg"])
        ldi.update(x=round(x + math.sin(brg) * ldi["arp_m"], 1), y=round(y + math.cos(brg) * ldi["arp_m"], 1))
    elif "at" in ldi:  # published in AD 2.10, or estimated ("est" stays in the output and says from what)
        x, y = fwd(ldi["at"][1], ldi["at"][0])
        ldi.update(x=round(x, 1), y=round(y, 1))
    return out


def aip_end(p0, p1, i, aip_rw, names, fwd):
    """The AIP keys of sim end i (module doc): thr, rex, tora, lda, landing, takeoff, lights. Start of the take-off run:
    the threshold less TORA - LDA (VABB 27: 483 m), else the runway end less TORA (VILH 25, its pre-threshold area);
    the runway extremity: that start, or the reciprocal's END when nearer (VAPO: stopways beyond both)."""
    a, b = (p0, p1) if i == 0 else (p1, p0)
    L = float(np.hypot(*(b - a)))
    u = (b - a) / L
    e, rec = aip_rw["ends"][names[i]], aip_rw["ends"][names[1 - i]]
    clamp = lambda d: 0.0 if d < AIP_SNAP else min(d, L)
    thr = _along(a, u, e["thr"], fwd)
    tora, lda = e.get("tora"), e.get("lda")
    if tora is not None and lda is not None:
        start = thr - (tora - lda)
    elif tora is not None:
        start = _along(a, u, e.get("end") or rec["thr"], fwd) - max(tora, e.get("tora_alt") or 0.0)
    else:
        start = thr
    rex = min(clamp(start), clamp(_along(a, u, rec.get("end") or e["thr"], fwd)))
    thr = max(clamp(thr), rex)
    out = {k: round(v, 1) for k, v in (("thr", thr), ("rex", rex)) if v > 0.0}
    out.update({k: e[k] for k in ("tora", "lda", "lights") if e.get(k) is not None})
    if e.get("landing") is False or ("lda" in e and lda is None):
        out["landing"] = False
    if e.get("takeoff") is False or ("tora" in e and tora is None):
        out["takeoff"] = False
    return out


def main():
    h = load_heights()
    osm = json.loads((c.OUT / "osm" / "aeroways.json").read_text())
    airports = json.loads((c.OUT / "airports.json").read_text())
    rwy_lines = without_earth_strips([l for l in osm["lines"] if l["kind"] == "runway"])
    runways = []
    merged = []
    for p0, p1, w in flatten.merge_runways(rwy_lines):
        mid = (p0 + p1) / 2
        refs = [l["ref"] for l in rwy_lines if "/" in l["ref"] and on_segment(l["pts"], p0, p1)]
        merged.append((p0, p1, w, refs))
    merged, shadows = drop_shadow_runways(merged)
    aip = published(json.loads(AIP_FILE.read_text())) if AIP_FILE.exists() else {}
    fwd = c.transformer()
    for p0, p1, w, refs in merged:
        mid = (p0 + p1) / 2
        ap = airport_of(airports, mid)
        if ap is None:
            print(f"a {np.hypot(*(p1 - p0)):.0f} m runway at ({mid[0]:.0f}, {mid[1]:.0f}) belongs to no listed airport: kept as pavement")
            shadows.append((p0, p1, w))
            continue
        names, extra, icao = None, [{}, {}], ap["icao"] or ap["ident"]
        if icao in aip:
            hit = [(r, m) for r in aip[icao]["runways"] for m in [aip_match(p0, p1, r, fwd)] if m]
            if not hit:  # VILH 07L/25R and 06/24: one runway in the eAIP
                print(f"{icao}: a {np.hypot(*(p1 - p0)):.0f} m runway the AIP does not publish: kept as a taxiway")
                shadows.append((p0, p1, w))
                continue
            arw, names = hit[0]
            p0, p1 = aip_extend(p0, p1, arw, names, fwd)
            w = float(arw.get("width") or w)
            extra = [aip_end(p0, p1, i, arw, names, fwd) for i in (0, 1)]
        ends = []
        for i, (a, b) in enumerate(((p0, p1), (p1, p0))):
            hdg = math.degrees(math.atan2(b[0] - a[0], b[1] - a[1])) % 360  # grid north == true north here
            name = ident(hdg)
            # prefer a published designator (OSM ref) within 25 deg of this end's heading
            cands = [r for ref in refs for r in ref.split("/")]
            diff = lambda r: abs((int("".join(ch for ch in r if ch.isdigit()) or 0) * 10 - hdg + 180) % 360 - 180)
            if cands and diff(min(cands, key=diff)) < 25:
                name = min(cands, key=diff)
            ends.append({"ident": names[i] if names else name, "x": round(float(a[0]), 1), "y": round(float(a[1]), 1),
                         "h": round(h(*a), 2), "heading_true": round(hdg, 2), **extra[i]})
        runways.append({"airport": ap["icao"] or ap["ident"], "width": w,
                        "length": round(float(np.hypot(*(p1 - p0))), 1), "ends": ends, "surface": surface_of(ap, p0, p1)})
    taxiways = []
    for p0, p1, w in shadows:  # mis-tagged parallel taxiways: keep them paved, as taxiways
        taxiways.append({"width": min(w, 23.0), "width_known": True, "pts": [[round(float(x), 1), round(float(y), 1), round(h(x, y), 2)]
                                                         for x, y in (p0, p1)]})
    for l in osm["lines"]:
        if l["kind"] == "taxiway":
            taxiways.append({"width": flatten._width(l["width"], TAXI_W),
                             "width_known": flatten._width(l["width"], -1.0) > 0.0,
                             "pts": [[x, y, round(h(x, y), 2)] for x, y in l["pts"]]})
    aerodromes = {k: aerodrome_facts(k, v["lights"], v, runways, fwd) for k, v in aip.items() if "lights" in v}
    (c.OUT / "runways.json").write_text(json.dumps({"runways": runways, "taxiways": taxiways, "aerodromes": aerodromes}))
    for r in runways:
        aip_txt = " ".join(f'{e["ident"]}: thr {e.get("thr", 0):.0f} rex {e.get("rex", 0):.0f}' for e in r["ends"] if "thr" in e or "rex" in e)
        print(r["airport"], "/".join(e["ident"] for e in r["ends"]), f'{r["length"]:.0f} m x {r["width"]:.0f} m', r["surface"], aip_txt)
    print("taxiways:", len(taxiways))
    if MISSING:
        print(f"WARNING: {len(MISSING)} level-0 height tiles missing, heights there are 0; re-run after 02: "
              + " ".join(f"{a}_{b}" for a, b in sorted(MISSING)))


if __name__ == "__main__":
    main()
