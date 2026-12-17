#!/usr/bin/env python3
"""Fingerprints for the data pipeline: has a script or a data file really changed? (run.sh through run_stale.sh, and
made_from.py for single tiles)

  code_hash.py [--cache FILE [--write]] FILE...   prints "<sha1>  <path>" per file
  code_hash.py --tag                              prints "# code 2 layout N", the first line of a step's record
  code_hash.py --legacy FILE... | --legacy-tag    the same as records before 2026-12-17 ("# python X.Y layout N")

A .py file is hashed by its code: comments, docstrings, blank lines and formatting do not count, and neither does the Python
version that reads it. (The first scheme hashed ast.dump, which differs between Pythons; after an upgrade nothing could be
compared, run.sh recorded the new hashes as if all were built, and a changed step was skipped.) Any other file, or a .py
that does not parse, is hashed by its bytes; a gzip file without the time in its header.

LAYOUT numbers the file layout of tools/. A record with another layout is written again without rebuilding. Raise it in a
commit that only moves helper modules and rewrites their import lines (the hashes change, the output does not), so nobody
re-runs a 20 min step for a move. Never raise it in a commit that also changes what a script computes: that edit would go
unnoticed.
  1  flat tools/ (before the building/, terminal/ and airport/ packages)
  2  helper modules of steps 04, 10, 11, 13, 15, 16, 17 moved into those packages

--cache FILE remembers the hashes of big files by size and time, so gigabytes are read once. It only saves time: without it
every file is read again. --write lets this call add to it.
"""
import ast
import hashlib
import json
import os
import sys

LAYOUT = 2
DEFS = (ast.Module, ast.ClassDef, ast.FunctionDef, ast.AsyncFunctionDef)
NOT_CODE = {"ctx", "kind", "type_comment", "type_ignores"}  # say nothing the rest does not, or only comments
BIG = 1 << 20  # bytes: smaller files are read every time


def drop_docstrings(tree):
    for node in ast.walk(tree):
        if not isinstance(node, DEFS):
            continue
        first = node.body[0] if node.body else None
        if isinstance(first, ast.Expr) and isinstance(first.value, ast.Constant) \
                and isinstance(first.value.value, str):
            node.body = node.body[1:] or [ast.Pass()]


def empty(name, v):
    return v is None or (isinstance(v, list) and not v) or (name.startswith("is_") and v == 0)


def canon(node):
    """The tree as text without its empty fields: newer Pythons add fields (type_params in 3.12, is_lazy of an import in
    3.15), which are empty or 0 in code that does not use them. tools/test_code_hash.py compares the Pythons it finds."""
    if isinstance(node, ast.AST):
        parts = [f"{name}={canon(v)}" for name, v in ast.iter_fields(node) if name not in NOT_CODE and not empty(name, v)]
        return f"{type(node).__name__}({','.join(parts)})"
    if isinstance(node, list):
        return "[" + ",".join(canon(v) for v in node) + "]"
    return repr(node)


def parse(data, path):
    tree = ast.parse(data, filename=path)
    drop_docstrings(tree)
    return tree


def bytes_hash(path):
    h = hashlib.sha1()
    with open(path, "rb") as f:
        head = f.read(BIG)
        if head[:2] == b"\x1f\x8b":
            head = head[:4] + bytes(4) + head[8:]  # gzip: the time it was written is not content
        while head:
            h.update(head)
            head = f.read(BIG)
    return h.hexdigest()


def file_hash(path, legacy=False):
    path = str(path)
    if path.endswith(".py"):
        with open(path, "rb") as f:
            data = f.read()
        try:
            tree = parse(data, path)
            return hashlib.sha1((ast.dump(tree) if legacy else canon(tree)).encode()).hexdigest()
        except (SyntaxError, ValueError):
            pass
    return bytes_hash(path)


class Cache:
    """{absolute path: [size, time, hash]} of big files; a file that cannot be read or written is an empty cache."""

    def __init__(self, path=None, write=False):
        self.path, self.write, self.new = path, write, False
        try:
            with open(path, encoding="utf-8") as f:
                self.known = json.load(f)
        except (OSError, ValueError, TypeError):
            self.known = {}

    def hash(self, path):
        s = os.stat(path)
        if s.st_size < BIG:
            return file_hash(path)
        key, now = os.path.realpath(path), [s.st_size, s.st_mtime_ns]
        old = self.known.get(key)
        if old is None or old[:2] != now:
            self.known[key] = old = now + [file_hash(path)]
            self.new = True
        return old[2]

    def save(self):
        if not (self.path and self.write and self.new):
            return
        tmp = f"{self.path}.{os.getpid()}"
        try:
            with open(tmp, "w", encoding="utf-8") as f:
                json.dump(self.known, f)
            os.replace(tmp, self.path)
        except OSError:
            pass


def tag(legacy=False):
    return ("# python %d.%d layout %d" % (*sys.version_info[:2], LAYOUT)) if legacy else f"# code 2 layout {LAYOUT}"


def main(argv):
    if argv in (["--tag"], ["--legacy-tag"]):
        print(tag(argv == ["--legacy-tag"]))
        return 0
    legacy, cache, files = False, None, []
    write = "--write" in argv
    todo = iter(a for a in argv if a != "--write")
    for a in todo:
        if a == "--legacy":
            legacy = True
        elif a == "--cache":
            cache = next(todo)
        else:
            files.append(a)
    c = Cache(cache, write)
    for path in files:
        print(f"{file_hash(path, True) if legacy else c.hash(path)}  {path}")
    c.save()
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
