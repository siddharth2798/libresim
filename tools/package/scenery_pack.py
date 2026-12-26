#!/usr/bin/env python3
"""Pack a staged data/ folder into one scenery archive per region (game/core/scenery/regions.json).

  python3 tools/package/scenery_pack.py <folder that holds data/> <output folder> <need.json to write>

For every region:
1. the files that belong to it (region_of): what terrain/meta.json lists, every coarse tile and every shared file go to the
   starter, the other tiles to the region their place is in. No file is in two regions;
2. its id: 16 hex of a hash of every file's path and bytes, so the same data has the same id on any computer;
3. <output>/libresim-scenery-<region>-<id>.tar.gz with the files under data/ and packs/<region>.json {region, id, bytes,
   files: [paths]} (the game's list of what it installed). Always the same bytes for the same data (sorted names, no times
   or owners); parts .aa, .ab ... when it would be over GitHub's 2 GiB a file.
Then need.json {packs: [{region, id, count, bytes, files: [{name, size, sha256, url}]}]}: make_release.sh puts it into the
packages (core/scenery/scenery_store.gd reads it) and make_manifest.py into the update list. Each pack lives in its own GitHub
release, scenery-<region>-<id>, so a later version points to the packs that did not change.
"""
import gzip
import hashlib
import io
import json
import re
import sys
import tarfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
REGIONS = ROOT / "game/core/scenery/regions.json"
REPO = "https://github.com/siddharth2798/libresim"
PART = 2000 * 1024 * 1024  # under GitHub's 2 GiB with room to spare
TILE = re.compile(r"^(-?\d+)_(-?\d+)\.")
LICENCES = "DATA-LICENSES.txt"  # belongs to the starter's files, and travels at the top of every pack as well


def regions(path: Path = REGIONS) -> list:
    return json.loads(path.read_text())["regions"]


def tile_of(rel: str):
    """(level, x, y) of a tile file (terrain/<layer>/<level>/<x>_<y>.*, buildings/<x>_<y>.*), None for any other file."""
    parts = rel.split("/")
    m = TILE.match(parts[-1])
    if m is None:
        return None
    if parts[0] == "terrain" and len(parts) == 4:
        return int(parts[2]), int(m[1]), int(m[2])
    return (0, int(m[1]), int(m[2])) if parts[0] == "buildings" else None


def region_at(e: float, n: float, regs: list) -> str:
    """The region of a place (metres): the first with a box round it, else by the south_m lines (scenery_regions.gd at())."""
    for r in regs:
        if any(b[0] <= e < b[2] and b[1] <= n < b[3] for b in r.get("boxes", [])):
            return r["id"]
    return next(r["id"] for r in regs if "south_m" in r and n >= float(r["south_m"]))


def region_of(rel: str, meta: dict, regs: list) -> str:
    starter = next(r["id"] for r in regs if r.get("starter"))
    t = tile_of(rel)
    if t is None:
        return starter
    level, x, y = t
    base = {int(lv.get("level", i)): lv["tiles"] for i, lv in enumerate(meta["levels"])}
    if f"{x}_{y}" in base.get(level, {}):
        return starter
    size = float(meta["tile_size_m"]) * 2 ** level
    return region_at((x + 0.5) * size, (y + 0.5) * size, regs)


def split(data: Path, regs: list) -> dict:
    """{region id: [sorted relative paths]} of every file under data/."""
    meta = json.loads((data / "terrain/meta.json").read_text())
    out = {r["id"]: [] for r in regs}
    for rel in sorted(p.relative_to(data).as_posix() for p in data.rglob("*") if p.is_file() and p.name != ".DS_Store"):
        out[region_of(rel, meta, regs)].append(rel)
    return out


def licences(data: Path, region: str, regs: list) -> bytes:
    """The licence text at the top of a region's pack: the shared one and the region's own "licence" lines, for data only it
    holds. Kept apart so that a new source in one region does not give every other region a new id (and a new download)."""
    text = (data / LICENCES).read_bytes() if (data / LICENCES).is_file() else b""
    own = next((r.get("licence", []) for r in regs if r["id"] == region), [])
    return text + "".join(line + "\n" for line in own).encode()


def name(data: Path, region: str, files: list, text: bytes = b"") -> dict:
    """The pack's own list: {region, id, bytes, files}. `text`: its licences()."""
    h, total = hashlib.sha256(region.encode()), 0
    h.update(text)
    for rel in files:
        one = hashlib.sha256()
        with open(data / rel, "rb") as f:
            while chunk := f.read(1 << 20):
                one.update(chunk)
                total += len(chunk)
        h.update(f"{rel}\0{one.hexdigest()}\n".encode())
    return {"region": region, "id": h.hexdigest()[:16], "bytes": total, "files": files}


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


def pack(data: Path, out: Path, d: dict, limit: int = PART, text: bytes = b"") -> list:
    parts = Parts(out / f"libresim-scenery-{d['region']}-{d['id']}.tar.gz", limit)

    def info(path: str, size: int):
        i = tarfile.TarInfo(path)
        i.size, i.mode, i.mtime = size, 0o644, 0
        return i

    with gzip.GzipFile(filename="", mode="wb", fileobj=parts, compresslevel=6, mtime=0) as gz:
        with tarfile.open(fileobj=gz, mode="w|", format=tarfile.USTAR_FORMAT) as tar:
            own = json.dumps(d).encode()
            tar.addfile(info(f"packs/{d['region']}.json", len(own)), io.BytesIO(own))
            if text:
                tar.addfile(info(LICENCES, len(text)), io.BytesIO(text))
            for rel in d["files"]:
                with open(data / rel, "rb") as f:
                    tar.addfile(info("data/" + rel, (data / rel).stat().st_size), f)
    return parts.close()


def need(d: dict, packed: list, downloads: str = "") -> dict:
    base = downloads or f"{REPO}/releases/download/scenery-{d['region']}-{d['id']}/"
    return {"region": d["region"], "id": d["id"], "count": len(d["files"]) + 1, "bytes": d["bytes"],
            "files": [{"name": p.name, "size": size, "sha256": sha, "url": base + p.name} for p, size, sha in packed]}


def pack_all(data: Path, out: Path, regs: list, downloads: str = "", limit: int = PART) -> dict:
    packs = []
    for region, files in split(data, regs).items():
        if not files:
            raise SystemExit(f"scenery_pack: no files for {region} in {data}")
        text = licences(data, region, regs)
        d = name(data, region, files, text)
        packs.append(need(d, pack(data, out, d, limit, text), downloads))
    return {"packs": packs}


def main(argv) -> int:
    if len(argv) != 3 or not (Path(argv[0]) / "data/terrain/meta.json").is_file():
        print(__doc__)
        return 2
    n = pack_all(Path(argv[0]) / "data", Path(argv[1]), regions())
    Path(argv[2]).write_text(json.dumps(n, indent=1) + "\n")
    for p in n["packs"]:
        print(f"{p['region']:12} {p['id']}  {p['count']:6} files  {p['bytes'] / 1e9:5.2f} GB, packed {sum(f['size'] for f in p['files']) / 1e9:5.2f} GB")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
