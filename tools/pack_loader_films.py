#!/usr/bin/env python3
"""Pack the loader films into the release asset that run.sh downloads (docs/USAGE.md "Loader films").

    python3 tools/pack_loader_films.py --version 1

Reads game/ui/loader/<clip>/000.jpg, 001.jpg, ... (shot by tools/shoot_loader_films.sh), writes
dist/loader-films-<version>.zip and rewrites tools/loader_films.env (URL, SHA-256, size, frame count), which run.sh
(tools/run_raw.sh) reads. Then it prints the two commands that publish the asset; nothing is uploaded here.
The zip is byte-for-byte reproducible (sorted entries, fixed time stamps, no compression: JPGs do not compress),
so the same frames always give the same SHA-256. Entries are ui/loader/<clip>/NNN.jpg, to be unpacked into game/.
A new set of films is a new version number (a new release tag), never an overwritten asset: older checkouts keep
the URL and SHA-256 they were committed with. Standard library only.
"""
import argparse
import hashlib
import sys
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
REPO = "siddharth2798/libresim"
JPEG = b"\xff\xd8\xff"


def clip_frames(loader: Path) -> dict[str, list[Path]]:
    """clip name -> its frames in order; every clip must run 000.jpg .. NNN.jpg without a gap and be a real JPEG."""
    clips = {}
    for d in sorted(p for p in loader.iterdir() if p.is_dir()):
        files = sorted(d.glob("*.jpg"))
        if not files:
            continue
        for i, f in enumerate(files):
            if f.name != "%03d.jpg" % i:
                raise SystemExit(f"{d.name}: expected {'%03d.jpg' % i} but found {f.name} (frames must be 000.jpg, 001.jpg, ... with no gap)")
            if f.read_bytes()[:3] != JPEG:
                raise SystemExit(f"{f} is not a JPEG")
        clips[d.name] = files
    if not clips:
        raise SystemExit(f"no frames under {loader} (shoot them with tools/shoot_loader_films.sh)")
    return clips


def pack(loader: Path, out_zip: Path) -> tuple[str, int, int]:
    """Write the zip; returns (sha256, bytes, frame count)."""
    clips = clip_frames(loader)
    out_zip.parent.mkdir(parents=True, exist_ok=True)
    n = 0
    with zipfile.ZipFile(out_zip, "w", zipfile.ZIP_STORED) as z:
        for clip, files in clips.items():
            for f in files:
                info = zipfile.ZipInfo(f"ui/loader/{clip}/{f.name}", date_time=(1980, 1, 1, 0, 0, 0))
                info.compress_type = zipfile.ZIP_STORED
                info.external_attr = 0o644 << 16
                z.writestr(info, f.read_bytes())
                n += 1
    data = out_zip.read_bytes()
    return hashlib.sha256(data).hexdigest(), len(data), n


def write_env(env: Path, url: str, sha: str, size: int, frames: int) -> None:
    env.write_text(
        "# The loader films run.sh downloads into game/ui/loader (tools/run_raw.sh). Written by tools/pack_loader_films.py: do not edit.\n"
        f"LOADER_FILMS_URL={url}\n"
        f"LOADER_FILMS_SHA256={sha}\n"
        f"LOADER_FILMS_BYTES={size}\n"
        f"LOADER_FILMS_FRAMES={frames}\n")


def main(argv: list[str]) -> int:
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--version", type=int, required=True, help="release number: tag loader-films-<N>")
    ap.add_argument("--repo", default=REPO, help="GitHub owner/name that hosts the release (default %(default)s)")
    ap.add_argument("--loader", type=Path, default=ROOT / "game/ui/loader")
    ap.add_argument("--out", type=Path, default=ROOT / "dist")
    ap.add_argument("--env", type=Path, default=ROOT / "tools/loader_films.env")
    a = ap.parse_args(argv)
    name = f"loader-films-{a.version}"
    zip_path = a.out / f"{name}.zip"
    sha, size, frames = pack(a.loader, zip_path)
    url = f"https://github.com/{a.repo}/releases/download/{name}/{name}.zip"
    write_env(a.env, url, sha, size, frames)
    print(f"{zip_path}  {size / 1e6:.1f} MB, {frames} frames, sha256 {sha}")
    print(f"wrote {a.env}")
    print("Publish it (before pushing the commit that changes the env file):")
    # --latest=false: the game looks for new versions at the release marked Latest (game/core/update/update_feed.gd)
    print(f"  gh release create {name} {zip_path} --repo {a.repo} --latest=false --title 'Loader films {a.version}' "
          "--notes 'Loading-screen film frames for libresim; ./run.sh downloads this.'")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
