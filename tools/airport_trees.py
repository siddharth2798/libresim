"""The trees AAI surveyed round an aerodrome (eAIP AD 2.10) -> game/world/airport_trees.json (committed; read by
world/tree_clear.gd). Run by hand when the AIRAC changes, or to add an aerodrome to AIRPORTS:

    tools/.venv/bin/python tools/airport_trees.py

The sim keeps trees off a runway strip and out of the approach and transitional surfaces, sized by the runway's length.
Where the AIP itself lists trees standing through them, the published fact wins (CLAUDE.md, "Every airport follows the
official rules"): there trees may stand as tall as the published ones, outside the published strip. Only the aerodromes in
AIRPORTS are written. Other aerodromes publish trees too (Mumbai 990, Thiruvananthapuram 520): each needs a look
in the game and a landing before it is added.
Per aerodrome: strip = [half width, length past each runway end] in m, as published; trees = [[east, north, top m AMSL]].
"""
import json

import aip_obstacles as AO
import common as c

REF = c.ROOT / "tools" / "ref"
OUT = c.ROOT / "game" / "world" / "airport_trees.json"
AIRPORTS = ["VOAT"]  # Agatti: a palm island 100 to 300 m wide; the palms begin 200 m past the runway's end


def trees(page, fwd):
    """[[east, north, top]] of the obstacle rows that are trees, sorted, without repeats."""
    out = {(round(x, 1), round(y, 1), round(r[3], 1)) for r in AO.table(AO.section(page))
           if AO.kind_of(r[0], r[5])[1] == "trees" for x, y in [fwd(r[2], r[1])[:2]]}
    return [list(t) for t in sorted(out)]


def strip(runway):
    """[half width, length past each end] of a published strip [length, width]."""
    length, width = runway["strip"]
    return [width / 2, (length - runway["length"]) / 2]


def main():
    import aai_eaip
    cycle = json.loads((REF / "aerodromes_aip.json").read_text())["cycle"]
    facts = json.loads((REF / "aerodromes_india.json").read_text())["aerodromes"]
    fwd, rows = c.transformer(), []
    for icao in AIRPORTS:
        t = trees(aai_eaip.cached(cycle, f"IN-AD 2.1{icao}-en-GB.html").decode("utf-8", "replace"), fwd)
        rows.append(f'  "{icao}": ' + json.dumps({"strip": strip(facts[icao]["runways"][0]), "trees": t}, separators=(",", ":")))
        print(f"{icao}: {len(t)} trees, tops {min(x[2] for x in t)} to {max(x[2] for x in t)} m")
    doc = (f"AAI eAIP India AD 2.10, trees, AIRAC {cycle}, and the published runway strip. Written by tools/airport_trees.py, "
           "which explains it. Not for navigation.")
    OUT.write_text('{\n "_doc": ' + json.dumps(doc) + f',\n "cycle": "{cycle}",\n "airports": {{\n' + ",\n".join(rows) + "\n }\n}\n")


if __name__ == "__main__":
    main()
