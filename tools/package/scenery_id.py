#!/usr/bin/env python3
"""Name a package's scenery by its content: python3 tools/package/scenery_id.py <staged data folder>

Writes <folder>/scenery.json {"id": "<16 hex>", "files": n, "bytes": n} and prints the id. The id is a hash of every
file's path and bytes, so two releases built from the same data have the same id on any computer, and the game
(core/update/update_install.gd) then downloads the program only. make_release.sh runs it on the staged data.
"""
import hashlib
import json
import sys
from pathlib import Path

NAME = "scenery.json"


def scenery(root: Path) -> dict:
    h = hashlib.sha256()
    files = sorted((p for p in root.rglob("*") if p.is_file() and p != root / NAME and p.name != ".DS_Store"),
                   key=lambda p: p.relative_to(root).as_posix())
    total = 0
    for p in files:
        one = hashlib.sha256()
        with open(p, "rb") as f:
            while chunk := f.read(1 << 20):
                one.update(chunk)
                total += len(chunk)
        h.update(f"{p.relative_to(root).as_posix()}\0{one.hexdigest()}\n".encode())
    return {"id": h.hexdigest()[:16], "files": len(files), "bytes": total}


def main(argv) -> int:
    if len(argv) != 1 or not Path(argv[0]).is_dir():
        print(__doc__)
        return 2
    root = Path(argv[0])
    d = scenery(root)
    if d["files"] == 0:
        print(f"scenery_id: {root} is empty", file=sys.stderr)
        return 1
    (root / NAME).write_text(json.dumps(d) + "\n")
    print(d["id"])
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
