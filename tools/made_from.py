"""What each kept file was made from: a step that keeps finished tiles keeps only those whose inputs did not change.

A tile used to be kept because its file existed, so after a change upstream 20_roads_rivers.py and 21_shore.py kept the old
lakes (2026-12-17). Now a step takes a fingerprint of everything that goes into a tile and compares it with the one the
tile was made from. Same: kept. Different, or none to compare with: made again.

  made = Made("21_shore", __file__)                 the record, data/.stamps/made_from/21_shore.json, and the step's code
  job = (..., made.before(key))                     what the tile was made from, None = unknown
  now = fingerprint(array, {...}, text)             in the worker, of what it is about to use
  if unchanged(before, now, dst): keep it           dst is there, or was rightly not written (an empty tile)
  made.done({key: (now, wrote)}, every=True)        at the end; every=True: these are all tiles, so others are deleted

A changed script counts as a change of every tile (code_hash.py: not its comments). An interrupted run saves nothing, so
its tiles are made again.
"""
import hashlib
import json
import os
from pathlib import Path

import numpy as np

import check_requirements as cr
import code_hash
import common as c
import osm_regions as R

STAMPS = c.ROOT / "data" / ".stamps"
REGION_FILES = sorted((c.ROOT / "tools" / "regions").glob("*.json"))  # what the OSM extracts are cut to
SHARED = {"common.py", "regions.py", "osm_regions.py", "region_defs.py",  # as in test_run_inputs.py: nearly every step
          "made_from.py", "code_hash.py", "check_requirements.py"}
EMPTY = " empty"


def fingerprint(*parts):
    """One hash of arrays, bytes, texts and anything json can write."""
    h = hashlib.sha1()
    for p in parts:
        if isinstance(p, np.ndarray):
            h.update(f"{p.dtype.str}{p.shape}".encode())
            h.update(np.ascontiguousarray(p).tobytes())
        elif isinstance(p, (bytes, bytearray)):
            h.update(p)
        else:
            h.update(json.dumps(p, sort_keys=True, default=str).encode())
        h.update(b"\0")
    return h.hexdigest()


def files(paths):
    """The contents of files as [[name, hash]], big ones remembered by size and time."""
    cache = code_hash.Cache(str(STAMPS / "file_hashes.json"), write=True)
    out = [[Path(p).name, cache.hash(str(p)) if Path(p).exists() else None] for p in paths]
    cache.save()
    return out


def code_of(script):
    """The code of a script and of the tools/ modules it imports (but not those every step shares)."""
    seen, todo = set(), [Path(script).resolve()]
    while todo:
        p = todo.pop()
        if p in seen or p.name in SHARED:
            continue
        seen.add(p)
        todo.extend(Path(f).resolve() for f in cr.local_imports(p)[0])
    return fingerprint(sorted([p.name, code_hash.file_hash(p)] for p in seen))


def unchanged(before, now, dst):
    return before == now + EMPTY or (before == now and dst.exists())


class Made:
    def __init__(self, step, script, force=False):
        self.path = STAMPS / "made_from" / f"{step}.json"
        self.code = code_of(script)
        try:
            d = json.loads(self.path.read_text())
        except (OSError, ValueError):
            d = {}
        self.old = d.get("tiles", {})
        self.known = {} if force or d.get("code") != self.code else self.old

    def before(self, key):
        return self.known.get(key)

    def done(self, tiles, every=False, path_of=None):
        """`tiles`: {key: (fingerprint, is there a file)}. With `every`, files of tiles that are no longer made (path_of
        gives them) are deleted; returns how many."""
        now = {k: f if wrote else f + EMPTY for k, (f, wrote) in tiles.items()}
        gone = 0
        if every and path_of is not None:
            for k in set(self.old) - {k for k, (_, wrote) in tiles.items() if wrote}:
                if path_of(k).exists():
                    path_of(k).unlink()
                    gone += 1
        keep = {} if every else self.known  # --only: the others stay as they were
        self.path.parent.mkdir(parents=True, exist_ok=True)
        tmp = self.path.with_name(self.path.name + ".part")
        tmp.write_text(json.dumps({"code": self.code, "tiles": {**keep, **now}}))
        os.replace(tmp, self.path)
        return gone


def extract_is_current(name, script, dst):
    """For one kept file read from the OSM extracts (osm_regions.iter_osm): (is it current, call this when it is written).
    It is made from every extract iter_osm may read, a far region's own one too, whether or not that is fetched yet: until
    2026-12-25 the callers named the files and left those out, so Ladakh came out without roads."""
    made = Made(name, script)
    now = fingerprint(files(R.PBFS + R.REGION_PBFS + REGION_FILES))
    return unchanged(made.before(dst.name), now, dst), lambda: made.done({dst.name: (now, True)})
