"""The rules every airport, strip and helipad in India has to follow, applied to one aerodrome or checked over all of them.
Read docs/knowledge/airports/india_all_aerodromes.md first (its section 11 is the order of work); CLAUDE.md makes it binding.

    tools/.venv/bin/python tools/airport_rules.py VOML        # one aerodrome: class, official facts, heights allowed, sheet
    tools/.venv/bin/python tools/airport_rules.py --audit     # every aerodrome with a runway in the built data (needs data/)

Reads tools/ref/airport_rules.json (the rules), aerodromes_india.json (the AIP's facts, by aip_india.py) and
airport_sheets.json (what was found and built, one sheet per aerodrome). The audit fails (exit 1) on an aerodrome without a
complete sheet and on a built runway that differs from the official one, unless the sheet lists the difference under "known".
Test: tools/test_airport_rules.py.
"""
import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
from building import ols  # noqa: E402

ROOT = Path(__file__).parent.parent
REF = ROOT / "tools" / "ref"
WIDTH_TOL_M = 1.0
LENGTH_TOL = 0.02  # OSM pavement against the published length
BESIDE = (150, 200, 250, 300, 400)  # m from the centreline
OUT = (500, 1000, 2000, 3000, 5000)  # m from the landing threshold


def read(name):
    return json.loads((REF / name).read_text())


def rules():
    return read("airport_rules.json")


def facts():
    return read("aerodromes_india.json")["aerodromes"]


def sheets():
    return read("airport_sheets.json")["aerodromes"]


def classify(ident, aip, kind=""):
    """The class of an aerodrome from its AIP facts (None = not in the AIP) and its OurAirports type."""
    if aip:
        if aip.get("military") or "CIVIL ENCLAVE" in (aip.get("category") or ""):
            return "defence"
        return "licensed" if aip.get("licence") else "published"
    if kind == "heliport":
        return "heliport"
    return "water" if kind == "seaplane_base" else "unlicensed"


def sheet_problems(ident, sheet, aip, rl=None):
    """What is missing or wrong in one sheet ([] when it is complete)."""
    rl = rl or rules()
    out = []
    cls = sheet.get("class")
    if cls not in rl["classes"]:
        out.append(f"{ident}: unknown class {cls!r}")
    elif aip and cls != classify(ident, aip):
        out.append(f"{ident}: class {cls}, but the AIP makes it {classify(ident, aip)}")
    if not sheet.get("official"):
        out.append(f"{ident}: no official source recorded (write where you looked if there is none)")
    if not sheet.get("checked"):
        out.append(f"{ident}: no date or AIRAC under 'checked'")
    topics = sheet.get("topics", {})
    for t in rl["topics"]:
        v = topics.get(t)
        if not v:
            out.append(f"{ident}: topic {t} is missing")
        elif len(v) != 2 or v[0] not in rl["status"] or not str(v[1]).strip():
            out.append(f"{ident}: topic {t} needs [status, note] with a status of {', '.join(rl['status'])}")
    out += [f"{ident}: unknown topic {t}" for t in topics if t not in rl["topics"]]
    return out


def official_runways(sheet, aip):
    """[{ends, length, width, max}] from the AIP, else from the sheet's "runways" (an operator's own figures). max: the longest
    pavement the published figures allow, since a stopway or the strip's paved ends may be drawn with the runway."""
    out = []
    for r in (aip or {}).get("runways", []):
        if r.get("length"):
            stop = sum(v[0] for v in r.get("stopway", {}).values() if isinstance(v, list))
            strip = r["strip"][0] if isinstance(r.get("strip"), list) else 0.0
            out.append({"ends": r["ends"], "length": r["length"], "width": r.get("width"), "max": max(r["length"] + stop, strip)})
    if not out:
        for k, v in sheet.get("runways", {}).items():
            out.append({"ends": k.split("/"), "length": v[0], "width": v[1], "max": v[0]})
    return out


def runway_problems(ident, built, official):
    """[(key, text)] of a built runway (runways.json record) against the official ones; the key goes under "known" in the sheet."""
    ends = [e["ident"] for e in built["ends"]]
    name = "/".join(sorted(ends))
    o = next((x for x in official if set(x["ends"]) & set(ends)), None)
    if o is None:
        return [(f"runway {name}", f"{ident} {name}: not among the official runways")] if official else []
    out = []
    if o["width"] and abs(built["width"] - o["width"]) > WIDTH_TOL_M:
        out.append((f"width {name}", f"{ident} {name}: {built['width']:.0f} m wide, official {o['width']:.0f} m"))
    if not o["length"] * (1 - LENGTH_TOL) <= built["length"] <= o["max"] * (1 + LENGTH_TOL):
        out.append((f"length {name}", f"{ident} {name}: {built['length']:.0f} m long, official {o['length']:.0f} m "
                                      f"(at most {o['max']:.0f} m with stopways and strip)"))
    return out


def audit(runways, all_sheets, all_facts, rl=None):
    """(problems, known differences) of the built runways (the "runways" list of runways.json)."""
    rl = rl or rules()
    bad, known = [], []
    for ident in sorted({r["airport"] for r in runways}):
        sheet, aip = all_sheets.get(ident), all_facts.get(ident)
        if sheet is None:
            bad.append(f"{ident}: no sheet in tools/ref/airport_sheets.json (india_all_aerodromes.md section 11)")
            continue
        bad += sheet_problems(ident, sheet, aip, rl)
        official, seen = official_runways(sheet, aip), set()
        for r in runways:
            for key, text in runway_problems(ident, r, official) if r["airport"] == ident else []:
                seen.add(key)
                why = sheet.get("known", {}).get(key)
                (known if why else bad).append(text + (f" [known: {why}]" if why else ""))
        bad += [f"{ident}: '{k}' is listed as known but no longer differs: remove it" for k in sheet.get("known", {}) if k not in seen]
    return bad, known


def heights(length):
    """({m from the centreline: m above the runway}, {m out from the threshold: m above it}); None = no limit from these two
    surfaces, 0 = inside the strip. The figures ols.py caps generated buildings with."""
    p = ols._params(length)
    side = {}
    for y in BESIDE:
        h = max(0.0, (y - p["strip"]) * p["trans"])
        side[y] = None if h > ols.INNER_H else h
    out = {}
    for x in OUT:
        z, rest = 0.0, max(0.0, x - 60.0)
        for run, slope in p["sections"]:
            z += min(rest, run) * slope
            rest -= min(rest, run)
        out[x] = z if rest <= 0.0 else None
    return side, out


def show(ident):
    """Print everything the rules and the official sources say about one aerodrome."""
    rl, aip, sheet = rules(), facts().get(ident), sheets().get(ident, {})
    cls = sheet.get("class") or classify(ident, aip)
    c = rl["classes"][cls]
    print(f"{ident} {(aip or {}).get('name') or sheet.get('name', '')}\nclass: {cls} ({c['is']})")
    if not aip:
        print("AIP: no page. Look for what the operator, the state, DGCA or AAIB publishes.")
        if not sheet:
            print("class: a guess without its type; a helipad is 'heliport', a military field 'defence'.")
    else:
        for k in ("use", "category", "military", "licence", "elev_ft", "rff", "rff_text", "beacon", "wdi", "power", "helipad",
                  "boundary_side_m", "boundary_end_m", "exemptions"):
            if aip.get(k) is not None:
                print(f"  {k}: {aip[k]}")
        print(f"  boundary points published: {len(aip.get('boundary', []))}")
    for r in (aip or {}).get("runways", []) or official_runways(sheet, None):
        print("runway " + "/".join(r["ends"]) + ": " + ", ".join(f"{k} {v}" for k, v in r.items() if k not in ("ends", "thr", "end")))
        if c["surfaces"]:
            side, out = heights(r["length"])
            say = lambda d: ", ".join(f"{k} m: " + ("no limit here" if v is None else f"{v:.0f} m") for k, v in d.items())  # noqa: E731
            print("  height allowed beside it, from the centreline: " + say(side))
            print("  under the approach, out from the threshold: " + say(out))
    b = c["boundary"]
    size = f"{b['wall_m']} m wall + {b['top_m']} m fence" if b["wall_m"] else "no height published"
    print(f"boundary: {b['kind']}, {size}; {b['source']}")
    cat = rl["rff"]["categories"].get(str((aip or {}).get("rff")))
    if cat:
        print("fire cover: " + ", ".join(f"{k} {v}" for k, v in zip(rl["rff"]["keys"], cat)))
    if cls == "heliport":
        print("helipad: " + ", ".join(f"{k} {v}" for k, v in rl["helipad"].items()))
    print("sheet:" if sheet else "sheet: NONE. Add one to tools/ref/airport_sheets.json; topics:")
    for t, text in rl["topics"].items():
        print(f"  {t}: " + (" | ".join(sheet["topics"][t]) if sheet.get("topics", {}).get(t) else text))
    for p in sheet_problems(ident, sheet, aip, rl) if sheet else []:
        print("  PROBLEM " + p)


def main(args):
    if args != ["--audit"]:
        if not args:
            raise SystemExit(__doc__)
        for a in args:
            show(a.upper())
        return 0
    path = ROOT / "data" / "processed" / "runways.json"
    if not path.exists():
        raise SystemExit(f"{path} is missing: the audit needs the built data (run.sh)")
    bad, known = audit(json.loads(path.read_text())["runways"], sheets(), facts())
    for x in known:
        print("known    " + x)
    for x in bad:
        print("PROBLEM  " + x)
    print(f"{len(bad)} problems, {len(known)} known differences")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
