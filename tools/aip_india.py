"""AAI eAIP -> tools/ref/aerodromes_india.json: the official facts of every aerodrome with an AD 2 page (134 in AIRAC 29-10-2026),
a committed extract. Run by hand for a new AIRAC (pages: aai_eaip.cached, data/raw/aai/<cycle>/); the build does not read it.
The rules that use it: docs/knowledge/airports/india_all_aerodromes.md; the check: tools/airport_rules.py.

    tools/.venv/bin/python tools/aip_india.py [DD-MM-YYYY]

Per aerodrome (null or an absent key = the AIP gives nothing, which is not the same as "none"):
  name, use        AD 1.3: name; "INTL - DOM IFR/VFR S - NS - P"
  category         AD 1.4: "CIVIL ENCLAVE" (a military airport that lets civil aircraft in), "DOMESTIC", ...; many are not listed
  military         AD 1.3: the service that runs the field (civil enclave), else absent
  licence          AD 1.5: [number, valid until as printed, remark] of the DGCA public-use licence, else null
  arp, elev_ft     AD 2.2; ref_temp_c
  rff              AD 2.6: highest fire category stated for normal hours; rff_text the words when they say more
  runways          one per runway: ends, length, width, surface, strip [l, w], resa {end: [l, w] or "NIL"}, stopway and clearway
                   {end: [l, w]}, ofz {end: words}, approach / slope / edge {end: AD 2.14 words}, thr {end: [lat, lon, elev ft]}, end {end: [lat, lon]}
                   the runway end in that direction
  beacon, wdi, power   AD 2.15 words
  helipad          AD 2.16 words when a helicopter landing area is established
  boundary         AD 2.10 rows that are the boundary: [lat, lon, top_m, kind, lit]; kind wall_fence | wall | fence | pids | gate
  boundary_side_m  [least, median, count] of the boundary points beside a runway: distance from its centreline, within 600 m
  boundary_end_m   the same past a runway's end (distance from the pavement's end), within 150 m of the extended centreline
  exemptions       AD 2.23: the sentences in which DGCA exempts the aerodrome from a CAR paragraph
Contacts, hours and people's names are left out on purpose.
"""
import json
import math
import re
import statistics
import sys

import aip_obstacles as ob

CYCLE = "29-10-2026"
NONE = {"", "NIL", "N/A", "NA", "NOT AVBL", "NOT AVAILABLE", "-", "--", "---", "NOT ESTABLISHED"}
ROMAN = {"I": 1, "II": 2, "III": 3, "IV": 4, "V": 5, "VI": 6, "VII": 7, "VIII": 8, "IX": 9, "X": 10}
SERVICE = re.compile(r"\[\s*(INDIAN AIR FORCE|INDIAN NAVY|COAST GUARD AIR STATION)\s*\]")
PAIR = re.compile(r"([\d.]+)\s*M?\s*[xX]\s*([\d.]+)")
DESIG = re.compile(r"^(?:RWY\s*)?(\d{2}[LCR]?)$")
EDGE = re.compile(r"\bBOUNDARY\b|\bFENC\w*|\bPIDS\b|\bPERIMETER\b|\bCOMPOUND WALL\b")
NOT_EDGE = re.compile(r"\bTREES?\b|\bTRAFFIC\b|\bLIGHTS?\b|\bPOLE\b|\bTOWER\b|\bBUILDING\b|\bMAST\b|\bROAD\b")


def section(page, name):
    """The HTML of section AD <name>. Only a heading counts: ob.section also stops at (or starts from) a cell that ends in
    "refer AD 2.23", which cut the remarks off eight pages. AD 2.2's heading is written differently: ob.section finds it."""
    marks = [(m.start(), "2." + m.group(1)) for m in re.finditer(r"(?<=>)AD 2\.(\d+)(?=\s*<)", page)] + [(len(page), "")]
    return next((page[a:b] for (a, n), (b, _) in zip(marks, marks[1:]) if n == name), None) or ob.section(page, name)


def rows(page, name):
    return [[ob.text_of(x) for x in re.findall(r"<t[dh]\b[^>]*>(.*?)</t[dh]>", tr, flags=re.S | re.I)]
            for tr in re.findall(r"<tr\b[^>]*>(.*?)</tr>", section(page, name), flags=re.S | re.I)]


def words(s):
    s = s.strip(" .;")
    return None if s.upper() in NONE else s


def pair(s):
    m = PAIR.search(s)
    return [float(m.group(1)), float(m.group(2))] if m else ("NIL" if s.strip().upper() in NONE - {""} else None)


def labelled(page, name, *needles):
    """The last cell of the first row of the section whose label has every needle."""
    for r in rows(page, name):
        if len(r) >= 2 and all(n in r[-2].lower() for n in needles):
            return r[-1]
    return ""


def category(text):
    """Fire category for normal hours: the first one stated (upgrades on request and off-hours figures come after it)."""
    m = re.search(r"CAT\s*[-–]?\s*(\d{1,2}|[IVX]+)\b", text.upper())
    if not m:
        return None
    v = m.group(1)
    return int(v) if v.isdigit() else ROMAN.get(v)


def points(text):
    """[(lat, lon)] of a THR / RWY END cell; the AIP sometimes prints a space after the decimal point."""
    return [(ob.degrees(a, 2), ob.degrees(b, 3)) for a, b in ob.COORD.findall(re.sub(r"(?<=\d)\.\s+(?=\d)", ".", text))]


def runways(page):
    tables, cur = [], None
    for r in rows(page, "2.12"):
        if r and all(x.isdigit() for x in r) and len(r) >= 4 and r[0] in ("1", "6", "11"):
            cur = []
            tables.append((r[0], cur))
        elif cur is not None and r and not re.match(r"(THR elevation|Dimensions of runway end|Designations)", r[0]):
            cur.append(r)
    t = dict(tables)
    ends = [r for r in t.get("1", []) if len(r) == 5 and DESIG.match(r[0])]
    mid, last = t.get("6", []), t.get("11", [])
    light = {}
    for r in rows(page, "2.14"):
        if len(r) == 5 and DESIG.match(r[0]):
            light[DESIG.match(r[0]).group(1)] = [words(r[1]), words(r[3])]
    out = []
    for i, r in enumerate(ends):
        d = DESIG.match(r[0]).group(1)
        opp = reciprocal(d)
        m = mid[i] if len(mid) == len(ends) else [""] * 5
        tail = last[i] if len(last) == len(ends) else [""] * 4
        rw = next((x for x in out if x["ends"] == [opp]), None)
        if rw is None:
            size = pair(r[2])
            size = size if isinstance(size, list) else remark(tail[-1], r"RWY") or [None, None]
            surf = re.sub(r".*/[A-Z]/\s*[A-Z]\s*/\s*[A-Z]\s*/\s*[A-Z]\s*", "", r[3]).strip()
            rw = {"ends": [], "length": size[0], "width": size[1], "surface": surf or None, "strip": None, "resa": {}, "stopway": {},
                  "clearway": {}, "ofz": {}, "approach": {}, "slope": {}, "thr": {}, "end": {}}
            out.append(rw)
        rw["ends"].append(d)
        pts = points(r[4])
        z = re.search(r"THR:\s*([\d.]+)\s*FT", m[0])
        if pts:
            rw["thr"][d] = [round(pts[0][0], 6), round(pts[0][1], 6), float(z.group(1)) if z else None]
        if len(pts) > 1:
            rw["end"][d] = [round(v, 6) for v in pts[1]]
        strip = pair(m[-1])
        strip = strip if isinstance(strip, list) else remark(tail[-1], r"strips?") or strip
        if isinstance(strip, list) and isinstance(rw["strip"], list):
            strip = [max(a, b) for a, b in zip(strip, rw["strip"])]
        rw["strip"] = strip or rw["strip"]
        for key, val in (("stopway", pair(m[2])), ("clearway", pair(m[3])), ("resa", pair(tail[0])), ("ofz", words(tail[2])),
                         ("approach", light.get(d, [None, None])[0]), ("slope", light.get(d, [None, None])[1])):
            if val and not (val == "NIL" and key != "resa"):
                rw[key][d] = val
    return [{k: v for k, v in rw.items() if v not in (None, {}, [])} for rw in out]


def remark(text, what):
    """[a, b] of "Dimensions of RWY: 1956 x 30 M" / "RWY Dimension: 4110 M X 60 M" / "Dimension of Strip : 3308 X 280M"."""
    for pat in (rf"Dimensions?\s*of\s*{what}\s*:?\s*", rf"{what}\s*Dimensions?\s*:?\s*"):
        m = re.search(pat + r"(?=[\d.]+\s*M?\s*[xX])", text, re.I)
        if m:
            return pair(text[m.end():])
    return None


def reciprocal(d):
    n = (int(d[:2]) + 17) % 36 + 1
    return f"{n:02d}" + {"L": "R", "R": "L", "C": "C"}.get(d[2:], "")


def edge_kind(typ, rem):
    """Boundary kind of an AD 2.10 obstacle (type and remark in upper case), or None."""
    t = f"{typ} {rem}"
    if NOT_EDGE.search(rem) or not (EDGE.search(t) or typ in ("FENCE", "WALL")):
        return None
    if "PIDS" in t:
        return "pids"
    if "GATE" in t:
        return "gate"
    if "WALL" in t:
        return "wall_fence" if re.search(r"FENC|\bF/T\b", rem) else "wall"
    return "fence"


def boundary(page, rws):
    out, seen = [], set()
    for typ, lat, lon, top, mark, rem in ob.table(section(page, "2.10")):
        k = edge_kind(typ, rem)
        r = [round(lat, 6), round(lon, 6), round(top, 1), k, int("LGTD" in mark)]
        if k and tuple(r) not in seen:
            seen.add(tuple(r))
            out.append(r)
    side, end = distances(out, rws)
    return out, side, end


def distances(edge, rws):
    """([least, median, count] beside a runway, the same past a runway's end) of the boundary points, m, or None. The median is
    the figure to trust: a single point can be a slip in the AIP (VAJB prints one of ten at the runway's centreline)."""
    side, end = [], []
    for rw in rws:
        thr, far = rw.get("thr", {}), rw.get("end", {})
        if len(thr) != 2:
            continue
        d, e = rw["ends"]  # the pavement runs from the runway end of the reciprocal to the runway end of d
        a, b = far.get(e, thr[d]), far.get(d, thr[e])
        k = math.cos(math.radians(a[0]))
        dx, dy = (b[1] - a[1]) * 111320 * k, (b[0] - a[0]) * 110574
        n = math.hypot(dx, dy)
        for lat, lon, *_ in edge:
            x, y = (lon - a[1]) * 111320 * k, (lat - a[0]) * 110574
            along, off = (x * dx + y * dy) / n, abs(x * dy - y * dx) / n
            if 0 <= along <= n and off <= 600:
                side.append(off)
            elif off <= 150 and -1500 <= along <= n + 1500:
                end.append(-along if along < 0 else along - n)
    return tuple([round(min(v)), round(statistics.median(v)), len(v)] if v else None for v in (side, end))


def exemptions(page):
    text = ob.text_of(section(page, "2.23"))
    text = re.sub(r"(?<=\d)\s*\.\s*(?=\d)", ".", re.sub(r"\s+([.,])", r"\1", text))
    parts = re.split(r"(?<=[a-z0-9)])(?<!Ref)(?<!Engg)\.\s+(?=\d+\s*\.|[A-Z]|\((?![ivx]+\)))|;\s", text)
    # the number of the next list item sticks to the end ("... 31.12.2025.2", "... 2026. iii")
    return [re.sub(r"(?<=\d{4})\.\s*(\d{1,2}|[ivx]+)$", "", s.strip())[:1200] for s in parts
            if re.search(r"\bexempt", s, re.I) and re.search(r"DGCA|CAR", s)]


def aerodrome(page):
    arp = points(labelled(page, "2.2", "reference point") + " ")
    el = labelled(page, "2.2", "elevation")
    ft, temp = re.search(r"([\d.]+)\s*FT", el), re.search(r"([\d.]+)\s*DEG\s*C", el)
    rff = labelled(page, "2.6", "category")
    rws = runways(page)
    edge, side, end = boundary(page, rws)
    heli = [words(r[-1]) for r in rows(page, "2.16")[:1]]
    a = {"arp": [round(v, 5) for v in arp[0]] if arp else None, "elev_ft": float(ft.group(1)) if ft else None,
         "ref_temp_c": float(temp.group(1)) if temp else None, "rff": category(rff), "runways": rws,
         "beacon": words(labelled(page, "2.15", "abn")), "wdi": words(labelled(page, "2.15", "ldi")),
         "power": words(labelled(page, "2.15", "secondary power")),
         "helipad": heli[0] if heli and heli[0] and not re.match(r"no\b|not\b|sep", heli[0], re.I) else None}
    if not re.fullmatch(r"(Within ATS HR:\s*)?CAT\s*-?\s*[\dIVX]+", rff.strip()) and words(rff):
        a["rff_text"] = rff.strip()[:200]
    a.update(boundary=edge, boundary_side_m=side, boundary_end_m=end, exemptions=exemptions(page))
    return a


def coded(page):
    """[(cells, index of the ICAO cell)] of the table rows that name an aerodrome by its location indicator."""
    out = []
    for r in re.findall(r"<tr\b[^>]*>(.*?)</tr>", page, flags=re.S | re.I):
        c = [ob.text_of(x) for x in re.findall(r"<t[dh]\b[^>]*>(.*?)</t[dh]>", r, flags=re.S | re.I)]
        i = next((k for k, x in enumerate(c) if re.fullmatch(r"V[AEIO][A-Z]{2}", x)), None)
        if i and i + 1 < len(c):
            out.append((c, i))
    return out


def index(page):
    """{ICAO: (name, service or None, use)} of AD 1.3."""
    out = {}
    for c, i in coded(page):
        s = SERVICE.search(c[i - 1].upper())
        out[c[i]] = (re.sub(r"\s*\[.*?\]", "", c[i - 1]).strip(), s.group(1).title() if s else None, " ".join(c[i + 1:-1]).strip())
    return out


def categories(page):
    """{ICAO: "DOMESTIC" | "CIVIL ENCLAVE" | ...} of the AD 1.4 list of airports by category."""
    return {c[i]: re.sub(r"\s*-\s*", " - ", c[i + 1]) for c, i in coded(page) if re.search(r"DOM|INTER|CUST|ENCL", c[i + 1])}


def licences(page):
    """{ICAO: [number, valid until, remark]} of AD 1.5."""
    out = {}
    for c, i in coded(page):
        m = re.search(r"(AL/PUB\w*/\s*\d+)\s*(.*)", " ".join(c[i + 3:]), re.I)
        if m and len(c) > i + 2:
            out[c[i]] = [m.group(1), re.sub(r"\s+", "", c[i + 2]), m.group(2).strip(" .") or None]
    return out


def main():
    import aai_eaip
    import common as c
    cycle = sys.argv[1] if len(sys.argv) > 1 else CYCLE

    def page(name):
        return aai_eaip.cached(cycle, f"IN-{name}-en-GB.html").decode("utf-8", "replace")

    idx, lic, cat = index(page("AD 1.3")), licences(page("AD 1.5")), categories(page("AD 1.4"))
    bare = {k: v for k, v in lic.items() if k not in idx}  # licensed, but no AD 2 page yet: the licence is all the AIP gives
    lines = []
    for icao in sorted(idx):
        name, service, use = idx[icao]
        a = {"name": name, "use": use, "category": cat.get(icao), **({"military": service} if service else {}), "licence": lic.get(icao),
             **aerodrome(page(f"AD 2.1{icao}"))}
        lines.append(f'  "{icao}": ' + json.dumps({k: v for k, v in a.items() if v not in (None, [], {}) or k == "licence"},
                                                 ensure_ascii=False, separators=(",", ":")))
    lines += [f'  "{k}": ' + json.dumps({"licence": v, "no_ad2": 1}, separators=(",", ":")) for k, v in sorted(bare.items())]
    doc = (f"AAI eAIP India, AIRAC {cycle}: AD 1.3, 1.4, 1.5 and every AD 2 page. Keys and what is left out: tools/aip_india.py, which "
           "writes this file; never edit it by hand. boundary_side_m and boundary_end_m are measured from the published "
           "coordinates (1 second is about 30 m). Not for navigation.")
    path = c.ROOT / "tools" / "ref" / "aerodromes_india.json"
    path.write_text('{\n "_doc": ' + json.dumps(doc) + f',\n "cycle": "{cycle}",\n "aerodromes": {{\n' + ",\n".join(lines) + "\n }\n}\n")
    print(f"{len(lines)} aerodromes, {path.stat().st_size // 1024} KB; licence only, no AD 2 page: {sorted(bare)}")


if __name__ == "__main__":
    main()
