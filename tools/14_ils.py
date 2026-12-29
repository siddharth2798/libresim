"""ILS for the sim's runways -> data/processed/ils.json.

REAL where the AIP India lists an ILS (step 29 -> ils_aip.json, plus tools/ils_overrides.json): the real
ident, frequency, category and glide angle, one record per real runway end only (an airport with a real
ILS gets no invented ILS on its other ends), "simulated": false. Every other runway of 2000 m or more
at a VA/VO airport (and the airports whose AIP page lists no ILS at all) keeps a SIMULATED ILS for
gameplay: generated idents ("IBB27"), 20 cycling channels 108.10 ... 111.90 (a channel a real ILS uses
within 150 nm is skipped), "simulated": true. Geometry: the threshold is the landing threshold (runways.json end
"thr", displaced from the paved end at VABB, VAJJ, VANM 26, VOGO ...), at the runway's height there. A real ILS whose
course checks out (ils_real.match) has its glide path antenna where AD 2.19 puts it (side included) and its localizer
at the published distance on the extended centreline; otherwise the glide path antenna stands GS_ALONG past the
threshold and GS_SIDE to the right, the localizer LOC_BEYOND past the far paved end. No ILS on an end closed to landing.
Optional fields (older readers ignore them): "category" (1-3), "source". Run after 09_runways.py, 29_ils_aip.py.
"""
import json
import math

import common as c
import ils_real

GS_ALONG, GS_SIDE, LOC_BEYOND = 300.0, 120.0, 300.0
# Height of the glide path over the threshold: ICAO Annex 10 asks for 15 m and allows 3 m more. The AIP's rounded antenna
# positions and the height model come out up to RDH_SEEN_M; above that the antenna's own ground is lower than the runway.
RDH_MAX_M, RDH_SEEN_M = 18.0, 20.2

MIN_LENGTH = 2000.0
ICAO_PREFIXES = c.REGISTRY.icao_prefixes()  # ("VA", "VO"): union of the regions' airports.icao_prefixes
FREQS = [108.1 + 0.2 * k for k in range(20)]  # ILS channels: odd tenths 108.10 ... 111.90
SIM_WHERE_AIP_HAS_NONE = True  # airports whose AIP page lists no ILS (VOSH, VOSR) still get a simulated one
# Airports that must never get a simulated ILS: a straight-in 3 degree path there runs into terrain (Leh: the hills from
# 3 nm out on final 07; real approaches come down the Indus valley and turn in late, docs/USAGE.md "Challenges").
NO_SIMULATED = {"VILH"}


def record(r, i, ident, freq, gs_deg, simulated, category=None, source=None, real=None, fwd=None):
    """real: the matched AIP record (its "gp" / "loc" {lat, lon} place the antennas when its course is ok)."""
    end, far = r["ends"][i], r["ends"][1 - i]
    dx, dy = far["x"] - end["x"], far["y"] - end["y"]
    L = math.hypot(dx, dy)
    ux, uy = dx / L, dy / L
    h_at = lambda s: end["h"] + (far["h"] - end["h"]) * min(max(s / L, 0.0), 1.0)  # the runway profile, end to end
    t = float(end.get("thr", 0.0))
    thr = {"x": round(end["x"] + ux * t, 1), "y": round(end["y"] + uy * t, 1), "h": round(h_at(t), 2)}
    gs_along, gs_right, loc_along = t + GS_ALONG, GS_SIDE, L + LOC_BEYOND
    if real and real.get("course_ok") and fwd:
        if real.get("gp"):
            gx, gy = fwd(real["gp"]["lon"], real["gp"]["lat"])
            gs_along = (gx - end["x"]) * ux + (gy - end["y"]) * uy
            gs_right = (gx - end["x"]) * uy - (gy - end["y"]) * ux
        if real.get("loc"):
            lx, ly = fwd(real["loc"]["lon"], real["loc"]["lat"])
            loc_along = max((lx - end["x"]) * ux + (ly - end["y"]) * uy, L)
    gs_h = h_at(gs_along)
    rise = math.hypot(gs_along - t, gs_right) * math.tan(math.radians(gs_deg)) - h_at(t)
    if not simulated and gs_h + rise > RDH_SEEN_M:  # VOGB 27: 388 m in, on a runway that climbs away from the threshold
        print(f'{r["airport"]} {end["ident"]}: glide path antenna set {gs_h + rise - RDH_MAX_M:.1f} m lower (path {gs_h + rise:.1f} m over the threshold)')
        gs_h = RDH_MAX_M - rise
    out = {
        "airport": r["airport"], "runway": end["ident"], "ident": ident, "freq_mhz": round(freq, 2),
        "course_true": round(math.degrees(math.atan2(ux, uy)) % 360.0, 2),
        "loc": {"x": round(end["x"] + ux * loc_along, 1), "y": round(end["y"] + uy * loc_along, 1), "h": far["h"]},
        "gs": {"x": round(end["x"] + ux * gs_along + uy * gs_right, 1), "y": round(end["y"] + uy * gs_along - ux * gs_right, 1),
               "h": round(gs_h, 2)},
        "threshold": thr,
        "gs_deg": gs_deg, "simulated": simulated,
    }
    if category:
        out["category"] = category
    if source:
        out["source"] = source
    return out


def pick_channel(k, blocked, taken):
    """The k-th channel of the cycle, or the next one a real ILS nearby does not use."""
    for n in range(len(FREQS)):
        f = round(FREQS[(k + n) % len(FREQS)], 2)
        if f not in blocked and f not in taken:
            return f
    return round(FREQS[k % len(FREQS)], 2)


def build(rw, airports, batch, recs, pages, fwd):
    """-> (ils list, log lines). rw: runways.json records; airports: ICAO -> (x, y); batch: ICAO -> its place in the order
    the simulated channels are handed out (0 when missing; batches())."""
    real, log = ils_real.match(rw, recs, fwd)
    out, k = [], 0
    real_ap = {a for a, _ in real}
    taken = {}  # airport -> frequencies of its own simulated ILS, so they stay distinct
    for r in sorted(rw, key=lambda r: (batch.get(r["airport"], 0), r["airport"], -r["length"])):
        ap = r["airport"]
        for i in (0, 1):
            end = r["ends"][i]["ident"]
            rec = real.get((ap, end))
            if rec is not None and r["ends"][i].get("landing", True):
                out.append(record(r, i, rec["ident"], rec["freq_mhz"], rec.get("gs_deg") or 3.0, False,
                                  rec.get("category"), rec.get("source"), rec, fwd))
        if r["length"] < MIN_LENGTH or not ap[:2] in ICAO_PREFIXES:
            continue
        sim_ok = ap not in real_ap and (ap not in pages or SIM_WHERE_AIP_HAS_NONE) and ap not in NO_SIMULATED
        for i in (0, 1):
            if sim_ok and r["ends"][i].get("landing", True):
                f = pick_channel(k, ils_real.blocked_freqs(real, airports, ap), taken.setdefault(ap, set()))
                taken[ap].add(f)
                out.append(record(r, i, "I" + ap[2:] + r["ends"][i]["ident"][:2], f, 3.0, True))
            k += 1
    return out, log


def batches(airports, orders):
    """ICAO -> 0 for Mumbai-Pune, 1 for the coast to Kochi and Ladakh (numbered together from the start), then every later
    region by itself: a new region never moves the simulated channels of the airports that were there before it."""
    return {a["icao"] or a["ident"]: max(orders[a["region"]] - 1, 1) for a in airports if a.get("region")}


def main():
    rw = json.loads((c.OUT / "runways.json").read_text())["runways"]
    ap = json.loads((c.OUT / "airports.json").read_text())
    airports = {a["icao"] or a["ident"]: (a["x"], a["y"]) for a in ap}
    aip_file = c.OUT / "ils_aip.json"
    aip = json.loads(aip_file.read_text()) if aip_file.exists() else None
    recs, pages = ils_real.records(aip, ils_real.load_overrides(c.ROOT / "tools" / "ils_overrides.json"))
    out, log = build(rw, airports, batches(ap, {r.id: r.order for r in c.REGISTRY.regions}), recs, pages, c.transformer())
    (c.OUT / "ils.json").write_text(json.dumps(out, indent=1))
    for line in log:
        print("ils: " + line)
    for s in out:
        tag = "simulated" if s["simulated"] else "REAL" + (f' CAT {s["category"]}' if s.get("category") else "")
        print(f'{s["airport"]} RWY {s["runway"]}: {s["ident"]} {s["freq_mhz"]:.2f} course {s["course_true"]:.0f}T ({tag})')
    n_real = sum(1 for s in out if not s["simulated"])
    print(f"ils: {n_real} real, {len(out) - n_real} simulated runway ends, {len({s['airport'] for s in out if not s['simulated']})} airports with a real ILS")


if __name__ == "__main__":
    main()
