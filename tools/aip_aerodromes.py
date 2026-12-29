"""AAI eAIP AD 2.2 / 2.12 / 2.13 / 2.14 / 2.15 -> entries of tools/ref/aerodromes_aip.json, read by script.

The first 15 aerodromes in that file were read by hand and stay as they are. Entries made here carry "auto": true and are
replaced on a re-run. Pages: aai_eaip.cached (data/raw/aai/<cycle>/). For simulation only, not navigation.

  tools/.venv/bin/python tools/aip_aerodromes.py --compare          every hand-read aerodrome against this reader
  tools/.venv/bin/python tools/aip_aerodromes.py VASU VAAH ...      write (or rewrite) these entries
  tools/.venv/bin/python tools/aip_aerodromes.py --all              every aerodrome of the archive, printed only

What is not decided by a script: the place of a landing T the AIP only describes in words (left out unless it gives
coordinates) and declared distances given for intersections. A PAPI without a side is taken as left (Annex 14's normal side).
"""
import json
import re
import sys

import aai_eaip as aai
import aip_obstacles as ob
import common as c

REF = c.ROOT / "tools" / "ref" / "aerodromes_aip.json"
PAGE = "IN-AD 2.1{icao}-en-GB.html"
RWY = re.compile(r"^(?:RWY\s*)?(\d{2}[LCR]?)$")
NONE = re.compile(r"^(NIL|N/?A|NOT AVBL|NOT AVAILABLE|NOT APPLICABLE|NONE|-*)\.?$", re.I)


def rows(page, sec):
    out = []
    for tr in re.findall(r"<tr\b[^>]*>(.*?)</tr>", ob.section(page, sec), flags=re.S | re.I):
        out.append([tidy(ob.text_of(x)) for x in re.findall(r"<t[dh]\b[^>]*>(.*?)</t[dh]>", tr, flags=re.S | re.I)])
    return [r for r in out if r]


def tidy(s):
    return re.sub(r"(\d)\s+\.\s*(\d)", r"\1.\2", s)  # VOBG: "125655 . 63N", "2877 .0FT"


def coord(s, tag=""):
    s = re.sub(r"(\d)\.\s+(\d)", r"\1.\2", s)  # VAPO: "183459. 09N"
    m = re.search(tag + r"\s*" + ob.COORD.pattern, s)
    return [round(ob.degrees(m[1], 2), 7), round(ob.degrees(m[2], 3), 7)] if m else None


def number(s):
    m = re.search(r"\d+(?:\.\d+)?", s or "")
    return float(m[0]) if m else None


def is_none(s):
    return bool(NONE.match((s or "").strip()))


def tables(rs):
    """Split a section's rows at its header rows (no digit-only cell, longer words): [[data rows], ...]; the rows that only
    number the columns are dropped."""
    out = []
    for r in rs:
        if all(re.fullmatch(r"\d{1,2}", x) for x in r) and len(r) > 2:
            out.append([])
        elif out:
            out[-1].append(r)
    return out


def header_free(table):
    """A table without the header row of the next one."""
    return [r for r in table if not re.match(r"(THR elevation|Dimensions of runway end|Length, spacing|Designations|Runway Designator)", r[0])]


def runway_table(page):
    """{ident: {thr, end, thr_elev_ft, stopway, size}} in AIP order."""
    ts = [header_free(t) for t in tables(rows(page, "2.12"))]
    if not ts:
        return {}
    ends, order = {}, []
    for r in ts[0]:
        m = RWY.match(r[0].strip()) if len(r) >= 5 else None
        thr = coord(r[4], "THR:") if m else None
        if thr:
            size = re.search(r"([\d.]+)\s*M?\s*[xX]\s*([\d.]+)", r[2])
            ends[m[1]] = {"thr": thr, "end": coord(r[4], "END:"), "_size": (float(size[1]), float(size[2])) if size else None}
            order.append(m[1])
    for i, r in zip(order, ts[1] if len(ts) > 1 else []):
        e = re.search(r"THR:\s*([\d.]+)\s*(FT|M)\b", r[0])
        if e:
            ends[i]["thr_elev_ft"] = round(float(e[1]) / (1.0 if e[2] == "FT" else ob.FT), 1)
        if len(r) > 2 and not is_none(r[2]) and number(r[2]):
            ends[i]["stopway"] = number(r[2])
    for i, r in zip(order, ts[2] if len(ts) > 2 else []):
        if ends[i]["_size"] is None:  # VABB 09/27: the size stands in the remarks
            m = re.search(r"RWY\s*(\d{3,4})\s*[xX]\s*(\d{2})\s*M", " ".join(r))
            ends[i]["_size"] = (float(m[1]), float(m[2])) if m else None
    return ends


def declared(page, ends):
    for r in rows(page, "2.13"):
        m = RWY.match(r[0].strip())
        if not m or m[1] not in ends or len(r) < 5 or "tora" in ends[m[1]]:
            continue  # only the full-length row, not the intersections that follow
        for k, v in zip(("tora", "toda", "asda", "lda"), r[1:5]):
            ends[m[1]][k] = None if is_none(v) else number(v)


def approach(s):
    s = s.upper()
    if is_none(s) or not re.search(r"\d|CAT|SALS", s):
        return {"approach": "none"}
    kind = "cat2" if re.search(r"CAT[\s-]*(II|III|2|3)\b", s) else "cat1" if re.search(r"CAT[\s-]*(I|1)\b", s) else "sals"
    m = re.search(r"(\d{3,4})\s*M\b", s)
    return {"approach": kind, **({"approach_m": int(m[1])} if m else {})}


def papi(s, remark):
    s = s.upper()
    if "PAPI" not in s and "VASI" not in s:
        return {"papi": "none"}
    side = next((k for k in ("BOTH", "LEFT", "RIGHT") if k in s), "LEFT").lower()
    m = re.search(r"([\d.]+)\s*DEG", s)
    out = {"papi": side, "papi_deg": float(m[1]) if m else 3.0}
    m = re.search(r"PAPI[^.;]{0,60}?(\d{3})\s*M\s+FROM\s+THR", remark.upper())
    return {**out, **({"papi_m": int(m[1])} if m else {})}


def lights(page, ends):
    ts = [header_free(t) for t in tables(rows(page, "2.14"))]
    if not ts:
        return
    order = []
    for r in ts[0]:
        m = RWY.match(r[0].strip())
        if m and m[1] in ends and len(r) >= 5:
            order.append((m[1], r))
    for (i, r), q in zip(order, (ts[1] if len(ts) > 1 else []) + [["", "", "", "", ""]] * len(order)):
        q = q + [""] * (5 - len(q))
        cl = re.findall(r"(\d+)\s*M\b", q[0].upper())
        d = {**approach(r[1]), **papi(r[3], q[4]), "centreline": bool(cl), "tdz": bool(number(r[4])) and not is_none(r[4])}
        if len(cl) > 1:
            d["centre_m"] = int(cl[1])
        if re.search(r"\bW\s?BAR|WING", r[2].upper()) and not re.search(r"NOT|NIL", r[2].upper()):
            d["wing"] = True
        if is_none(q[1]) and q[1].strip():
            d["edge_m"] = 0
        ends[i]["lights"] = d


def beacon(page):
    s = next((" ".join(r[r.index("ABN") + 1:]) for r in rows(page, "2.15") if "ABN" in r), "")
    if is_none(s) or not s:
        return None
    s = s.upper()
    every = re.search(r"EV(?:ERY)?\s*(\d+)\s*SEC", s)
    turns = re.search(r"RPM\s*(\d+)", s) or re.search(r"(\d+)\s*RPM", s)  # a lamp with two beams: two flashes a turn
    m = re.search(r"(\d+)\s*(?:/\s*\d+\s*)?(?:FPM|FLASHES|FLG|TIMES|PER MIN)", s)
    fpm = 60 // int(every[1]) if every else 2 * int(turns[1]) if turns else int(m[1]) if m else 0
    only_white = "WHITE" in s and not re.search(r"GREEN|ALTERNAT", s)  # Annex 14: a land aerodrome's beacon is white and green
    return {"fpm": fpm if 10 <= fpm <= 60 else 24, "colours": "w" if only_white else "wg"}


def aerodrome(page):
    """The file's entry of one aerodrome page, None when it publishes no runway."""
    head = rows(page, "2.2")
    text = {r[0]: r[-1] for r in head if len(r) >= 3}
    ends = runway_table(page)
    arp, el = coord(text.get("1", "")), re.search(r"([\d.]+)\s*(FT|M)\b", text.get("3", ""))
    if not ends or not arp or not el:
        return None
    declared(page, ends)
    lights(page, ends)
    pairs, left = [], list(ends)
    while left:
        a = left.pop(0)
        n = (int(a[:2]) + 17) % 36 + 1
        b = f"{n:02d}" + {"L": "R", "R": "L", "C": "C"}.get(a[2:], "")
        if b in left:
            left.remove(b)
        pairs.append([a, b] if b in ends else [a])
    out = {"elev_ft": round(float(el[1]) / (1.0 if el[2] == "FT" else ob.FT), 1), "arp": arp,
           "lights": {"beacon": beacon(page)}, "runways": []}
    ldi = next((r for r in rows(page, "2.15") if "LDI" in r), None)
    at = coord(ldi[-1]) if ldi else None
    if at:
        out["lights"]["ldi"] = {"lit": bool(re.search(r"ILLUM|LIT\b|LIGHTED|LGTD", ldi[-1].upper())), "at": at}
    for p in pairs:
        sizes = [ends[i]["_size"] for i in p if ends[i]["_size"]]
        rec = {"length": max(s[0] for s in sizes) if sizes else None, "width": sizes[0][1] if sizes else None, "ends": {}}
        out["runways"].append(rec)
        for i in sorted(p):
            rec["ends"][i] = {k: v for k, v in ends[i].items() if k != "_size" and (v is not None or k in ("tora", "lda", "toda", "asda"))}
    return out


def variation(page):
    """(degrees east +, year, annual change east +) of AD 2.2 item 4, or None."""
    s = next((r[-1] for r in rows(page, "2.2") if r[0] == "4"), "").upper()
    m = re.search(r"([\d.]+)\s*(?:DEG|°)?\s*([EW])\s*\(?\s*(\d{4})?\)?", s)
    if not m:
        return None
    y = re.search(r"/\s*([\d.]+)\s*(?:DEG|°)?\s*([EW])", s)
    return (float(m[1]) * (1 if m[2] == "E" else -1), int(m[3] or 0), float(y[1]) * (1 if y[2] == "E" else -1) if y else 0.0)


def dump(entry):
    """One entry in the file's layout: a line per aerodrome head, runway and end."""
    head = {k: v for k, v in entry.items() if k != "runways"}
    rw = []
    for r in entry["runways"]:
        es = ",\n".join(f'    {json.dumps(i)}: {json.dumps(e, ensure_ascii=False)}' for i, e in r["ends"].items())
        rw.append(f'   {{"length": {json.dumps(r["length"])}, "width": {json.dumps(r["width"])}, "ends": {{\n{es}\n   }}}}')
    return json.dumps(head, ensure_ascii=False)[:-1] + ', "runways": [\n' + ",\n".join(rw) + "\n  ]}"


def keep_placed(old, e):
    """e with what a person added to the old entry: a landing T placed from the AIP's words ("est" or "from"), lit windsocks."""
    was = (old or {}).get("lights", {})
    kept = {k: was[k] for k in ("ldi", "wdi_lit") if k in was and k not in e["lights"]}
    return {**e, "lights": {**e["lights"], **kept}}


def write(new):
    text = REF.read_text()
    old = json.loads(text)
    for k, e in new.items():
        if k in old["aerodromes"] and not old["aerodromes"][k].get("auto"):
            print(f"{k}: read by hand, left alone")
            continue
        old["aerodromes"][k] = {**keep_placed(old["aerodromes"].get(k), e), "auto": True}
    hand = text[:text.index(' "aerodromes": {')]
    body = ",\n".join(f'  "{k}": {dump(e)}' for k, e in old["aerodromes"].items())
    REF.write_text(f'{hand} "aerodromes": {{\n{body}\n }}\n}}\n')
    assert json.loads(REF.read_text()) == old


def page_of(icao, cycle):
    return aai.cached(cycle, PAGE.format(icao=icao)).decode("utf-8", "replace")


def differences(hand, got, path=""):
    for k, v in hand.items():
        g = got.get(k) if isinstance(got, dict) else None
        if isinstance(v, dict) and isinstance(g, dict):
            yield from differences(v, g, f"{path}{k}.")
        elif isinstance(v, list) and v and isinstance(v[0], dict):
            for i, x in enumerate(v):
                yield from differences(x, (g or [])[i] if g and i < len(g) else {}, f"{path}{k}{i}.")
        elif isinstance(v, list) and isinstance(g, list) and all(abs(a - b) < 2e-6 for a, b in zip(v, g)):
            continue
        elif v != g:
            yield f"{path}{k}: hand {v}, read {g}"


def main():
    ref = json.loads(REF.read_text())
    cycle, args = ref["cycle"], sys.argv[1:]
    if "--compare" in args:
        for k, e in ref["aerodromes"].items():
            if not e.get("auto"):
                ds = [d for d in differences(e, aerodrome(page_of(k, cycle)) or {}) if ".ldi" not in d and "wdi" not in d]
                print(k, "same" if not ds else ds)
        return 0
    if "--all" in args:
        from pathlib import Path
        for f in sorted((c.RAW / "aai" / cycle).glob("IN-AD_2.1*-en-GB.html")):
            icao = Path(f).name[9:13]
            e = aerodrome(f.read_text(errors="replace"))
            print(icao, "no runway table" if e is None else [(r["length"], r["width"], *(f"{i} {x.get('lights', {}).get('approach')} {x.get('tora')}/{x.get('lda')}" for i, x in r["ends"].items())) for r in e["runways"]])
        return 0
    if not args:
        print(__doc__)
        return 2
    write({k: aerodrome(page_of(k, cycle)) for k in args})
    return 0


if __name__ == "__main__":
    sys.exit(main())
