#!/usr/bin/env python3
"""Did a pipeline step change any file of the finished maps? run.sh asks after every step (run_stale.sh): when a step was
redone and everything came out as before, the steps after it have nothing new to read.

  what_changed.py FOLDER RECORD     prints how many files differ from the record in content, came or went, then up to
                                    three of them; the record is brought up to date

RECORD is {path: [size, time, hash]}. A file whose size and time are as recorded is not read again, so this takes a
moment. The time a gzip file was written is not content (code_hash.py).
"""
import json
import os
import sys

import code_hash


def look(folder, known):
    """({path: [size, time, hash]} of the folder now, [paths that differ from `known`])."""
    now, differ = {}, []
    for top, _dirs, names in os.walk(folder):
        for name in names:
            path = os.path.join(top, name)
            try:
                s = os.stat(path)
            except OSError:
                continue
            rel = os.path.relpath(path, folder)
            old = known.get(rel)
            same_file = old is not None and old[:2] == [s.st_size, s.st_mtime_ns]
            now[rel] = old if same_file else [s.st_size, s.st_mtime_ns, code_hash.bytes_hash(path)]
            if old is None or old[2] != now[rel][2]:
                differ.append(rel)
    differ.extend(rel for rel in known if rel not in now)
    return now, sorted(differ)


def main(argv):
    if len(argv) != 2:
        print(__doc__)
        return 2
    folder, record = argv
    try:
        with open(record, encoding="utf-8") as f:
            known = json.load(f)
    except (OSError, ValueError):
        known = {}
    now, differ = look(folder, known)
    tmp = f"{record}.part"
    with open(tmp, "w", encoding="utf-8") as f:
        json.dump(now, f)
    os.replace(tmp, record)
    print(len(differ), *differ[:3])
    return 0


if __name__ == "__main__":
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    sys.exit(main(sys.argv[1:]))
