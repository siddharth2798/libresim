"""Airport research for the India map (docs/research/india/): check the files, show progress, render the phase pages.

  python3 tools/india_research.py --check [ICAO ...]   problems per file (exit 1 when there are any)
  python3 tools/india_research.py --status             how many of each phase are done
  python3 tools/india_research.py --render             docs/research/india/phase-<n>.md from the files
Format: docs/research/india/FORMAT.md. No data/ files needed.
"""
import json
import re
import sys
from pathlib import Path

DIR = Path(__file__).resolve().parent.parent / "docs" / "research" / "india"
LOOKS = set(json.loads((DIR.parents[2] / "tools" / "ref" / "building_styles.json").read_text())["palettes"])  # the looks that exist
TOP = ("icao", "iata", "name", "city", "state", "researched", "status", "terminals", "tower", "field", "look", "height_limit",
       "landmarks", "ground", "flying", "sources", "gaps")
TERMINAL = ("name", "status", "opened", "roof_top_m", "eaves_m", "storeys", "length_m", "width_m", "floor_area_m2", "roof_form",
            "roof_colour_hex", "facade_colour_hex", "glass_share", "jet_bridges", "model", "confidence")
HEX = re.compile(r"^#[0-9a-fA-F]{6}$")


def phases():
    """[(phase dict, [icao, ...])] in building order: a batch's airports, moved by phase_of."""
    d = json.loads((DIR / "phases.json").read_text())
    moved = {k: v for k, v in d["phase_of"].items() if k != "_doc"}
    where = {i: moved.get(i, p["n"]) for p in d["phases"] for b in p["batches"] for i in b}
    return [(p, [i for i, n in where.items() if n == p["n"]]) for p in d["phases"]]


def load(icao):
    f = DIR / "airports" / f"{icao}.json"
    return json.loads(f.read_text()) if f.exists() else None


def _hexes(node, path=""):
    if isinstance(node, dict):
        for k, v in node.items():
            if (k == "hex" or k.endswith("_hex")) and v is not None and not HEX.match(str(v)):
                yield f"{path}{k}: {v!r} is not #rrggbb"
            yield from _hexes(v, f"{path}{k}.")
    elif isinstance(node, list):
        for i, v in enumerate(node):
            yield from _hexes(v, f"{path}{i}.")


def problems(icao, d):
    out = [f"missing {k}" for k in TOP if k not in d]
    if out:
        return out
    if d["icao"] != icao:
        out.append(f"icao is {d['icao']!r}")
    for t in d["terminals"]:
        out += [f"terminal {t.get('name')}: missing {k}" for k in TERMINAL if k not in t]
        m = t.get("model") or {}
        if not m.get("basis") or not isinstance(m.get("eaves_m"), (int, float)) or not isinstance(m.get("roof_top_m"), (int, float)):
            out.append(f"terminal {t.get('name')}: model needs eaves_m, roof_top_m and basis")
        elif not 3.0 <= m["eaves_m"] <= m["roof_top_m"] <= 60.0:
            out.append(f"terminal {t.get('name')}: model heights out of order")
        if m.get("roof") not in ("flat", "curved", "pitched"):
            out.append(f"terminal {t.get('name')}: model.roof {m.get('roof')!r}")
    lk = d["look"]
    if (lk.get("fits_existing") is None) == (lk.get("proposed_id") is None):
        out.append("look: give either fits_existing or proposed_id")
    if lk.get("fits_existing") not in LOOKS | {None}:
        out.append(f"look: no look {lk['fits_existing']!r}")
    walls = lk.get("walls") or []
    if not 3 <= len(walls) <= 5 or abs(sum(w["share"] for w in walls) - 1.0) > 0.011:
        out.append("look: 3 to 5 walls whose shares sum to 1")
    pitched = (lk.get("roofs") or {}).get("pitched") or {}
    if abs(sum(pitched.values()) - 1.0) > 0.011:
        out.append("look: roofs.pitched must sum to 1")
    if not lk.get("basis"):
        out.append("look: no basis")
    if d["height_limit"].get("m") is not None and not d["height_limit"].get("source"):
        out.append("height_limit without a source")
    for m in d["landmarks"]:
        if not (6.0 < m.get("lat", 0) < 36.0 and 68.0 < m.get("lon", 0) < 98.0) or not m.get("source"):
            out.append(f"landmark {m.get('name')}: needs a position in India and a source")
    src = d["sources"]
    if len(src) < 4 or any(not str(s.get("url", "")).startswith("http") for s in src):
        out.append("fewer than four sources with a url")
    if not any("terminals" in s.get("used_for", []) for s in src) or sum("look" in s.get("used_for", []) for s in src) < 2:
        out.append("sources: one for terminals and two for look")
    return out + list(_hexes(d))


def render(phase, icaos):
    done = [(i, load(i)) for i in icaos]
    ready = sum(d is not None for _, d in done)
    o = [f"# Phase {phase['n']}: {phase['title']}", "", phase["about"], "",
         f"Map frame: {phase['frame']}. Researched: {ready} of {len(icaos)}. Made by `tools/india_research.py --render` from "
         "`airports/*.json`: edit those, not this page. Colours, shares and heights marked estimate are judged from photos.", "",
         "| Airport | Place | Terminals | Building look |", "|---|---|---|---|"]
    for i, d in done:
        if d is None:
            o.append(f"| {i} | not researched yet | | |")
            continue
        lk = d["look"]
        o.append(f"| [{i}](airports/{i}.json) {d['name']} | {d['city']}, {d['state']} | {len(d['terminals'])} | "
                 f"{lk['fits_existing'] or 'new: ' + lk['proposed_id']} |")
    for i, d in done:
        if d is None:
            continue
        lk, tw = d["look"], d["tower"]
        o += ["", f"## {i} {d['name']}", ""]
        o.append(f"- **Use:** military: {d['status'].get('military')}. {d['status'].get('airlines_note') or ''}".rstrip())
        for t in d["terminals"]:
            m = t["model"]
            facts = [f"{t[k]} {u}" for k, u in (("floor_area_m2", "m² of floor"), ("storeys", "storeys"), ("jet_bridges", "jet bridges")) if t.get(k) is not None]
            o.append(f"- **{t['name']}** ({t['status']}{', opened ' + str(t['opened']) if t.get('opened') else ''}): "
                     f"{', '.join(facts) or 'no published size'}. {t.get('roof_form') or 'Roof not known'}. "
                     f"Build at {m['eaves_m']:g} m eaves, {m['roof_top_m']:g} m top (estimate: {m['basis']}).")
        if tw.get("height_m") or tw.get("look"):
            o.append(f"- **Tower:** {str(tw['height_m']) + ' m. ' if tw.get('height_m') else ''}{tw.get('look') or ''}")
        o.append(f"- **Around the field:** {d['field'].get('surroundings') or 'not found'}")
        o.append(f"- **Buildings:** {lk['summary']} Look: {lk['fits_existing'] or lk['proposed_id']}. {lk.get('fits_reason') or ''}".rstrip())
        if d["landmarks"]:
            o.append("- **Landmarks:** " + "; ".join(m["name"] + (f" ({m['height_m']:g} m)" if m.get("height_m") else "") for m in d["landmarks"]))
        o.append(f"- **Flying:** {d['flying'].get('terrain') or ''} {d['flying'].get('known_for') or ''}".rstrip())
        if d["gaps"]:
            o.append("- **Not found:** " + "; ".join(d["gaps"]))
    return "\n".join(o) + "\n"


def main():
    args = sys.argv[1:]
    todo = phases()
    if "--check" in args:
        want = [a for a in args if not a.startswith("--")] or [i for _, ii in todo for i in ii if load(i) is not None]
        bad = 0
        for i in want:
            try:
                d = load(i)
                p = ["no file"] if d is None else problems(i, d)
            except (ValueError, TypeError, KeyError, AttributeError) as e:
                p = [f"unreadable: {e!r}"]
            bad += bool(p)
            print(f"{i}: " + ("ok" if not p else "; ".join(p)))
        return 1 if bad else 0
    if "--render" in args:
        for p, ii in todo:
            (DIR / f"phase-{p['n']}.md").write_text(render(p, ii))
    for p, ii in todo:
        print(f"phase {p['n']} {p['title']}: {sum(load(i) is not None for i in ii)} of {len(ii)}")
    print("total", sum(len(ii) for _, ii in todo))
    return 0


if __name__ == "__main__":
    sys.exit(main())
