#!/usr/bin/env python3
"""Pack a staged data/ folder into the scenery archive players download once.

  python3 tools/package/scenery_pack.py <folder that holds data/> <output folder> <need.json to write>

1. Names the scenery by its content: data/scenery.json {"id": 16 hex, "files", "bytes"}; the id is a hash of every file's
   path and bytes, so the same data has the same id on any computer.
2. Writes <output>/libresim-scenery-<id>.tar.gz, always the same bytes for the same data (sorted names, no times or owners),
   or parts .aa, .ab ... when it would be over GitHub's 2 GiB a file.
3. Writes need.json {id, count, bytes, files: [{name, size, sha256, url}]}: make_release.sh puts it into the packages
   (game/core/scenery/scenery_store.gd reads it) and make_manifest.py into the update list.
The files live in their own GitHub release, scenery-<id>, so later versions with the same scenery point to it.
"""
import gzip
import hashlib
import json
import sys
import tarfile
from pathlib import Path

NAME = "scenery.json"
REPO = "https://github.com/siddharth2798/libresim"
PART = 2000 * 1024 * 1024  # under GitHub's 2 GiB with room to spare


def files_of(data: Path) -> list:
    return sorted((p for p in data.rglob("*") if p.is_file() and p != data / NAME and p.name != ".DS_Store"),
                  key=lambda p: p.relative_to(data).as_posix())


def scenery(data: Path) -> dict:
    h, total = hashlib.sha256(), 0
    files = files_of(data)
    for p in files:
        one = hashlib.sha256()
        with open(p, "rb") as f:
            while chunk := f.read(1 << 20):
                one.update(chunk)
                total += len(chunk)
        h.update(f"{p.relative_to(data).as_posix()}\0{one.hexdigest()}\n".encode())
    return {"id": h.hexdigest()[:16], "files": len(files), "bytes": total}


def name(data: Path) -> dict:
    d = scenery(data)
    if d["files"] == 0:
        raise SystemExit(f"scenery_pack: {data} is empty")
    (data / NAME).write_text(json.dumps(d) + "\n")
    return d


class Parts:
    """A write-only file that goes on in <base>.ab, .ac ... after `limit` bytes and hashes every part."""

    def __init__(self, base: Path, limit: int):
        self.base, self.limit, self.out, self.done = base, limit, None, []

    def write(self, b) -> int:
        view = memoryview(b)
        while len(view):
            if self.out is None or self.size == self.limit:
                self._next()
            n = min(len(view), self.limit - self.size)
            self.out.write(view[:n])
            self.hash.update(view[:n])
            self.size += n
            view = view[n:]
        return len(b)

    def _next(self):
        self._end()
        self.path = Path(f"{self.base}.a{chr(97 + len(self.done))}")
        self.out, self.hash, self.size = open(self.path, "wb"), hashlib.sha256(), 0

    def _end(self):
        if self.out is not None:
            self.out.close()
            self.done.append((self.path, self.size, self.hash.hexdigest()))
            self.out = None

    def flush(self):
        pass

    def close(self) -> list:
        self._end()
        if len(self.done) == 1:  # one file needs no part name
            p, size, sha = self.done[0]
            self.done = [(p.rename(self.base), size, sha)]
        return self.done


def pack(data: Path, out: Path, sid: str, limit: int = PART) -> list:
    parts = Parts(out / f"libresim-scenery-{sid}.tar.gz", limit)
    with gzip.GzipFile(filename="", mode="wb", fileobj=parts, compresslevel=6, mtime=0) as gz:
        with tarfile.open(fileobj=gz, mode="w|", format=tarfile.USTAR_FORMAT) as tar:
            for p in [data / NAME, *files_of(data)]:
                info = tarfile.TarInfo("data/" + p.relative_to(data).as_posix())
                info.size, info.mode, info.mtime = p.stat().st_size, 0o644, 0
                with open(p, "rb") as f:
                    tar.addfile(info, f)
    return parts.close()


def need(d: dict, packed: list, downloads: str = "") -> dict:
    base = downloads or f"{REPO}/releases/download/scenery-{d['id']}/"
    return {"id": d["id"], "count": d["files"] + 1, "bytes": d["bytes"],
            "files": [{"name": p.name, "size": size, "sha256": sha, "url": base + p.name} for p, size, sha in packed]}


def main(argv) -> int:
    if len(argv) != 3 or not (Path(argv[0]) / "data").is_dir():
        print(__doc__)
        return 2
    data, out = Path(argv[0]) / "data", Path(argv[1])
    d = name(data)
    n = need(d, pack(data, out, d["id"]))
    Path(argv[2]).write_text(json.dumps(n, indent=1) + "\n")
    print(f"scenery {d['id']}: {d['files']} files, {d['bytes'] / 1e9:.2f} GB, packed " + ", ".join(f"{f['name']} {f['size'] / 1e9:.2f} GB" for f in n["files"]))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
