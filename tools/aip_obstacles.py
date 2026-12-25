"""AAI eAIP AD 2.10 (aerodrome obstacles) -> tools/ref/obstacles_aip.json, a committed extract. Run by hand when the AIRAC
in tools/ref/aerodromes_aip.json changes (pages: aai_eaip.cached, data/raw/aai/<cycle>/; the build itself reads only the
committed file, through building/aip_tops.py in step 10):

    tools/.venv/bin/python tools/aip_obstacles.py

One row per kept obstacle: [lat, lon, top_m, kind, body_m, rod, lit, marked]
  top_m   the published elevation (m AMSL) of its highest point
  kind    building | mast | pylon | pole | stack | tank | light (a lit thing the sim does not build: a glide path hut, a wind
          sock, a boundary wall, Leh's Gompa Hill; kept for its obstacle light only)
  body_m  the roof or parapet elevation when the remark gives it below the top (tanks, antennas and rods on the roof), else null
  rod     1: the highest point is a mast, antenna, rod or lightning arrester (thin), not the body
  lit     0 not lit, 1 the Marking/LGT column says LGTD, 2 only the remark says so ("(L)", "lighted", "obstruction light top")
  marked  1: the Marking/LGT column says MARKED (day marking: orange and white bands)
Left out and counted per aerodrome ("left_out"): trees (world/trees.gd grows its own), terrain (hills, ground levels: the DEM's),
traffic (mobile road and rail heights), small (signs, hoardings, fences, gates, approach lights, PAPI, cranes, floodlights and
other airfield fittings) unless they are lit. Amended text: <del> parts are dropped, <ins> parts kept.
"""
import html
import json
import re

FT = 0.3048
COORD = re.compile(r"(\d{6}(?:\.\d+)?)\s*N\s*(\d{7}(?:\.\d+)?)\s*E")
ELEV = re.compile(r"([\d.]+)\s*(FT|FEET|M)\b", re.I)
TREE = re.compile(r"\bTREES?\b")
TERRAIN = re.compile(r"^(HILL|GROUND|GROUND LEVEL|GROUND ELEVATION|HILL TOP|HILL LOCK)\b(?!.*\b(MAST|ANTENNA|TOWER)\b)")
TRAFFIC = re.compile(r"\bTRAFFIC\b")
SMALL = re.compile(r"\b(SIGN ?BOARD|HOARDING|FENC\w*|BOUNDARY WALL|GATE|APPROACH LIGHT|PAPI|TRANSMISSOMETER|BIRD|MARKER|JUNCTION BOX|"
                   r"WIND ?SOCK|WDI|FLOOD ?LIGHT|TRACTION|TRANSFORMER|CAMERA|CCTV|GP HUT|GP DME|LOC(ALIZER)?|MONITOR|RVR)\b")
OWN_LIGHTS = re.compile(r"\b(FLOOD ?LIGHT|PAPI|APPROACH LIGHT)\b")  # the sim builds these with their own lamps
SMALL_TYPES = {"SIGN", "FENCE", "WALL", "GATE", "CRANE", "ELECTRICAL SYSTEM"}
STACK = re.compile(r"\bCHIMNEY\b")
TANK = re.compile(r"^(OVER ?HEAD|ELEVATED)\b.*\bTANK\b|^OHWT\b|^WATER TANK$")
PYLON = re.compile(r"\bPYLON\b|\bH\.? ?T\.? ?TOWER\b")
ON_ROOF = re.compile(r"\bON\b.*\b(BUI?LDING|HANGAR|ATC|HOUSE|HUTMENT|BLOCK|TERMINAL)\b")
ROOFED = re.compile(r"\b(BUILDING|HOUSE|HUT|HUTS|HUTMENT|SHED|HANGAR|MOSQUE|TEMPLE|CHURCH|TERMINAL|HOTEL|ATC)\b")
THIN = re.compile(r"\b(MAST|ANTENNA+|ROD|ARRESTER|ARRESTOR|POLE)\b")
MAST = re.compile(r"\b(MAST|ANTENNA+|TOWER)\b")
BODY = re.compile(r"(?:BUILDING|HUTMENT|HOUSE|STRUCTURED|HUT|HANGAR|CHURCH|CHRUCH|SHED|BLOCK|MOSQUE|TEMPLE)\s*TOP\s*(?:\([A-Z ]*\))?"
                  r"\s*[:\-–= ]*\s*([\d.]*\d)\s*(M|FT|FEET)?\b")
LIT_TEXT = re.compile(r"\(L\)|\bLIGHTED\b|\bOBSTRUCTION LIGHT\b")


def text_of(fragment):
    fragment = re.sub(r"<del\b.*?</del>", " ", fragment, flags=re.S | re.I)
    return re.sub(r"\s+", " ", html.unescape(re.sub(r"<[^>]+>", " ", fragment))).strip()


def section(page, name="2.10"):
    """The HTML of section AD <name>: from its heading to the next AD 2.x heading."""
    marks = [(m.start(), "2." + m.group(1)) for m in re.finditer(r"AD 2\.(\d+)(?=\s*<)", page)]
    for i, (pos, n) in enumerate(marks):
        if n == name:
            return page[pos:marks[i + 1][0] if i + 1 < len(marks) else len(page)]
    return ""


def degrees(s, digits):
    return int(s[:digits]) + int(s[digits:digits + 2]) / 60 + float(s[digits + 2:]) / 3600


def table(fragment):
    """[(type, lat, lon, top m, marking text, remark)] of the obstacle rows; texts in upper case."""
    out = []
    for tr in re.findall(r"<tr\b[^>]*>(.*?)</tr>", fragment, flags=re.S | re.I):
        cells = [text_of(x).upper() for x in re.findall(r"<t[dh]\b[^>]*>(.*?)</t[dh]>", tr, flags=re.S | re.I)]
        i = next((k for k, x in enumerate(cells) if COORD.search(x)), None)
        if i is None or i < 1 or i + 1 >= len(cells):
            continue
        el = ELEV.search(cells[i + 1])
        if not el:
            continue
        c = COORD.search(cells[i])
        rest = cells[i + 2:] + ["", ""]
        out.append((cells[i - 1], degrees(c.group(1), 2), degrees(c.group(2), 3),
                    float(el.group(1)) * (1.0 if el.group(2) == "M" else FT), rest[0], rest[1]))
    return out


def kind_of(typ, rem):
    """(kind, None) or (None, reason left out) of an obstacle type and remark (upper case)."""
    if typ == "TREE" or TREE.search(rem):
        return None, "trees"
    if TRAFFIC.search(rem):
        return None, "traffic"
    if TANK.search(rem) or typ == "TANK":
        return "tank", None
    if ON_ROOF.search(rem) or typ in ("BUILDING", "BRIDGE"):
        return "building", None
    if STACK.search(rem) or typ == "STACK":
        return "stack", None
    if PYLON.search(rem) or typ == "TRANSMISSION LINE":
        return "pylon", None
    if typ == "NATURAL HIGHPOINT" or TERRAIN.search(rem):
        return None, "terrain"
    if typ in SMALL_TYPES or SMALL.search(rem):
        return None, "small"
    if ROOFED.search(rem):
        return "building", None
    if typ == "POLE":
        return ("mast" if MAST.search(rem) else "pole"), None
    if typ in ("ANTENNA", "TOWER") or MAST.search(rem) or (typ == "NAVAID" and "GLIDE" in rem):
        return "mast", None
    return None, "small"


def body_of(rem, top):
    """The roof elevation (m) the remark gives, when it lies between 0.3 and 45 m below the top, else None."""
    best = None
    for v, unit in BODY.findall(rem):
        z = float(v) * (FT if unit in ("FT", "FEET") else 1.0)
        if top - 45.0 <= z <= top - 0.3 and (best is None or z > best):
            best = z
    return best


def row(typ, lat, lon, top, mark, rem):
    """(extract row, None) or (None, reason)."""
    lit = 1 if "LGTD" in mark else 2 if LIT_TEXT.search(rem) else 0
    kind, why = kind_of(typ, rem)
    if kind is None and lit and (why == "terrain" or why == "small" and not OWN_LIGHTS.search(rem) and typ != "CRANE"):
        kind = "light"  # cranes are temporary
    if kind is None:
        return None, why
    body = body_of(rem, top) if kind == "building" else None
    first = re.split(r"\bTOP\b|\(", rem)[0]  # "Lightning Arrester Top: 152 ft, Dish Antenna Top ..." lists the highest first
    rod = int(kind == "building" and bool(THIN.search(first)) and "DISH" not in first)
    return [round(lat, 6), round(lon, 6), round(top, 1), kind, None if body is None else round(body, 1), rod, lit,
            int("MARKED" in mark)], None


def extract(page):
    """{"res_s": coordinate resolution in seconds, "left_out": {reason: n}, "rows": [...]} of one eAIP AD 2 page."""
    frag = section(page)
    rows, left, seen = [], {}, set()
    whole = True
    for rec in table(frag):
        whole = whole and all(abs(v * 3600 - round(v * 3600)) < 1e-3 for v in rec[1:3])
        r, why = row(*rec)
        if r is None:
            left[why] = left.get(why, 0) + 1
        elif tuple(r) not in seen:
            seen.add(tuple(r))
            rows.append(r)
    return {"res_s": 1.0 if whole else 0.1, "left_out": left, "rows": rows}


def main():
    import aai_eaip
    import common as c
    ref = c.ROOT / "tools" / "ref"
    aip = json.loads((ref / "aerodromes_aip.json").read_text())
    cycle = aip["cycle"]
    parts = []
    for icao in aip["aerodromes"]:
        a = extract(aai_eaip.cached(cycle, f"IN-AD 2.1{icao}-en-GB.html").decode("utf-8", "replace"))
        n = {}
        for r in a["rows"]:
            n[r[3]] = n.get(r[3], 0) + 1
        print(f"{icao}: {len(a['rows'])} kept {n}, lit {sum(1 for r in a['rows'] if r[6])}, left out {a['left_out']}")
        rows = ",\n".join("   " + json.dumps(r, separators=(",", ":")) for r in a["rows"])
        parts.append(f'  "{icao}": {{"res_s": {a["res_s"]}, "left_out": {json.dumps(a["left_out"])}, "rows": [\n{rows}\n  ]}}')
    doc = ("AAI eAIP India AD 2.10, aerodrome obstacles, AIRAC " + cycle + ". Rows [lat, lon, top_m, kind, body_m, rod, lit, marked]: "
           "positions, elevations and lighting are the AIP's; kind, body_m and rod are read from its type and remark columns. "
           "Key list, and what is left out: tools/aip_obstacles.py, which writes this file. Not for navigation.")
    (ref / "obstacles_aip.json").write_text(
        '{\n "_doc": ' + json.dumps(doc) + f',\n "cycle": "{cycle}",\n "aerodromes": {{\n' + ",\n".join(parts) + "\n }\n}\n")


if __name__ == "__main__":
    main()
