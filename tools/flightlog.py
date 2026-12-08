#!/usr/bin/env python3
"""Read a libresim flight log without opening the raw files (standard library only, no venv).

The game writes, per flight, <stem>.summary.md / .summary.json (the digest, plain) and <stem>.log.gz (the samples, the events and
the header, gzipped; a flight still running or killed has plain <stem>.csv / .events.jsonl / .header.json instead). This tool reads
either. Start with `summary latest`, look at its FLAGS, then `window` around a flagged t. Output is compact, tab separated.

  flightlog.py list                                   one line per flight: stem, date, aircraft, id, outcome, score
  flightlog.py summary [STEM|latest]                  the digest (about 60 lines)
  flightlog.py window STEM --t0 T --t1 T [--cols a,b]  the sample rows and the events between two times (columns: see `cols`)
  flightlog.py touchdowns STEM                         touchdown / wheel / bounce events as a table
  flightlog.py compare STEM1 STEM2                     key numbers of two flights side by side (human against probe, A320 against C172)
  flightlog.py cols STEM                               the column names and units of a flight's csv
STEM may be a part of the name when it is unique ("xwind"). --dir FOLDER overrides the flightlogs folder (default: the game's user
data folder; env FLIGHTLOG_DIR also works). In a csv a blank cell is the value of the row above; this tool fills it in ("-" = none).
"""
import argparse
import csv
import glob
import gzip
import json
import os
import sys

PROJECT = "libresim"  # config/name in game/project.godot: the folder name under app_userdata


def default_dir():
    home = os.path.expanduser("~")
    if sys.platform == "darwin":
        base = os.path.join(home, "Library", "Application Support", "Godot", "app_userdata", PROJECT)
    elif sys.platform.startswith("win"):
        base = os.path.join(os.environ.get("APPDATA", home), "Godot", "app_userdata", PROJECT)
    else:
        base = os.path.join(os.environ.get("XDG_DATA_HOME", os.path.join(home, ".local", "share")), "godot", "app_userdata", PROJECT)
    return os.path.join(base, "flightlogs")


def stems(folder):
    out = set()
    for p in glob.glob(os.path.join(folder, "*")):
        n = os.path.basename(p)
        if n.startswith("latest."):
            continue
        for k in (".log.gz", ".summary.md", ".summary.json", ".csv"):
            if n.endswith(k):
                out.add(n[: -len(k)])
    return sorted(out)


def resolve(folder, name):
    if name in (None, "latest"):
        p = os.path.join(folder, "latest.stem")
        if not os.path.exists(p):
            sys.exit("no latest.stem in %s" % folder)
        return open(p).read().strip()
    found = [s for s in stems(folder) if name in s]
    if name in found:
        return name
    if len(found) != 1:
        sys.exit("%s: %s" % ("no flight matches " + name if not found else "ambiguous, matches", ", ".join(found)))
    return found[0]


def sections(folder, stem):
    """{"header.json": text, "csv": text, "events.jsonl": text} from the .log.gz or the plain files."""
    out = {}
    gz = os.path.join(folder, stem + ".log.gz")
    if os.path.exists(gz):
        key = None
        for line in gzip.open(gz, "rt", encoding="utf-8").read().split("\n"):
            if line.startswith("#file "):
                key = line[6:].strip()
                out[key] = []
            elif key:
                out[key].append(line)
        return {k: "\n".join(v) for k, v in out.items()}
    for k in ("header.json", "csv", "events.jsonl"):
        p = os.path.join(folder, stem + "." + k)
        if os.path.exists(p):
            out[k] = open(p, encoding="utf-8").read()
    return out


def rows(text):
    """(columns, units, [dict of column -> float or None]) with blank cells filled from the row above."""
    cols, units, data, last = None, "", [], {}
    for line in text.split("\n"):
        if line.startswith("# units:"):
            units = line[8:].strip()
        elif not line or line.startswith("#"):
            continue
        elif cols is None:
            cols = line.split(",")
        else:
            row = {}
            for c, v in zip(cols, next(csv.reader([line]))):
                if v == "":
                    row[c] = last.get(c)
                else:
                    row[c] = None if v == "-" else float(v)
            last = row
            data.append(row)
    return cols or [], units, data


def events(text):
    return [json.loads(l) for l in (text or "").split("\n") if l.strip()]


def fmt(v):
    return "-" if v is None else ("%g" % v if isinstance(v, float) else str(v))


def ev_line(e):
    rest = " ".join("%s=%s" % (k, json.dumps(v, separators=(",", ":")) if isinstance(v, (dict, list)) else v) for k, v in e.items() if k not in ("t", "type"))
    return "%s\t%s\t%s" % (e.get("t"), e.get("type"), rest)


def cmd_list(a, folder):
    for s in stems(folder):
        d = load_json(folder, s)
        f, o = d.get("flight", {}), d.get("outcome", {})
        print("\t".join([s, str(f.get("date", "-")), str(f.get("aircraft", "-")), str(f.get("id") or "free"), str(o.get("kind", "no digest")), str(o.get("score", "-"))]))


def load_json(folder, stem):
    p = os.path.join(folder, stem + ".summary.json")
    return json.load(open(p)) if os.path.exists(p) else {}


def cmd_summary(a, folder):
    stem = resolve(folder, a.stem)
    p = os.path.join(folder, stem + ".summary.md")
    if not os.path.exists(p):
        sys.exit("no digest for %s (the flight did not end cleanly): try `window %s --t0 0 --t1 999`" % (stem, stem))
    sys.stdout.write(open(p).read())


def cmd_window(a, folder):
    stem = resolve(folder, a.stem)
    sec = sections(folder, stem)
    cols, units, data = rows(sec.get("csv", ""))
    want = a.cols.split(",") if a.cols else cols
    bad = [c for c in want if c not in cols]
    if bad:
        sys.exit("unknown column(s) %s; columns are %s" % (",".join(bad), ",".join(cols)))
    want = ["t"] + [c for c in want if c != "t"]
    print("\t".join(want))
    for r in data:
        if a.t0 <= r["t"] <= a.t1:
            print("\t".join(fmt(r[c]) for c in want))
    print("# events")
    for e in events(sec.get("events.jsonl")):
        if a.t0 <= e.get("t", 0) <= a.t1:
            print(ev_line(e))


def cmd_touchdowns(a, folder):
    stem = resolve(folder, a.stem)
    evs = events(sections(folder, stem).get("events.jsonl"))
    keys = ["t", "type", "wheel", "n", "sink_fpm", "vlat_ms", "vlong_ms", "slip_deg", "pitch_deg", "bank_deg", "ias_kt", "along_m", "cross_m", "air_s", "peak_ft"]
    print("\t".join(keys))
    for e in evs:
        if e.get("type") in ("touchdown", "wheel", "bounce"):
            print("\t".join(fmt(e.get(k)) for k in keys))


def flat(d, prefix=""):
    out = {}
    for k, v in d.items():
        if isinstance(v, dict):
            out.update(flat(v, prefix + k + "."))
        elif not isinstance(v, list):
            out[prefix + k] = v
    return out


def cmd_compare(a, folder):
    s1, s2 = resolve(folder, a.stem1), resolve(folder, a.stem2)
    d1, d2 = load_json(folder, s1), load_json(folder, s2)
    f1, f2 = {}, {}
    for part in ("flight", "outcome", "touchdown", "extremes", "events"):
        f1.update(flat(d1.get(part, {}), part + "."))
        f2.update(flat(d2.get(part, {}), part + "."))
    print("key\t%s\t%s" % (s1, s2))
    for k in sorted(set(f1) | set(f2)):
        if k.startswith("flight.date") or k.startswith("flight.game"):
            continue
        print("%s\t%s\t%s" % (k, fmt(f1.get(k)), fmt(f2.get(k))))
    print("flags\t%s\t%s" % ("; ".join("t=%s %s" % (x["t"], x["code"]) for x in d1.get("flags", [])) or "-", "; ".join("t=%s %s" % (x["t"], x["code"]) for x in d2.get("flags", [])) or "-"))


def cmd_cols(a, folder):
    sec = sections(folder, resolve(folder, a.stem))
    cols, units, _ = rows(sec.get("csv", ""))
    print("\t".join(cols))
    print(units)


def main(argv=None):
    ap = argparse.ArgumentParser(description="Read a libresim flight log (see the module docstring).", formatter_class=argparse.RawDescriptionHelpFormatter, epilog=__doc__)
    ap.add_argument("--dir", default=os.environ.get("FLIGHTLOG_DIR") or default_dir(), help="the flightlogs folder")
    sub = ap.add_subparsers(dest="cmd", required=True)
    sub.add_parser("list")
    sub.add_parser("summary").add_argument("stem", nargs="?", default="latest")
    w = sub.add_parser("window")
    w.add_argument("stem")
    w.add_argument("--t0", type=float, required=True)
    w.add_argument("--t1", type=float, required=True)
    w.add_argument("--cols", default="")
    sub.add_parser("touchdowns").add_argument("stem")
    c = sub.add_parser("compare")
    c.add_argument("stem1")
    c.add_argument("stem2")
    sub.add_parser("cols").add_argument("stem")
    a = ap.parse_args(argv)
    if not os.path.isdir(a.dir):
        sys.exit("no flight log folder at %s (fly once, or pass --dir)" % a.dir)
    {"list": cmd_list, "summary": cmd_summary, "window": cmd_window, "touchdowns": cmd_touchdowns, "compare": cmd_compare, "cols": cmd_cols}[a.cmd](a, a.dir)


if __name__ == "__main__":
    main()
