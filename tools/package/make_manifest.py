#!/usr/bin/env python3
"""Write and sign update.json, the list the game reads to find a new version (game/core/update/update_feed.gd).

  python3 tools/package/make_manifest.py <build folder> <version> --notes docs/releases/<version>.md [--key <private key>]
  python3 tools/package/make_manifest.py --check <update.json>      does it hold against the key in update_key.gd?

The build folder holds make_release.sh's files. The notes' "- " lines (at most 6) are what the game's card shows. The
list is signed with the private key of make_update_key.sh (default ~/.config/libresim/update_key.pem); openssl asks for its
passphrase. Nothing is uploaded: publish_release.sh does that.
"""
import argparse
import base64
import hashlib
import json
import re
import subprocess
import sys
import tempfile
from datetime import date
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
REPO = "https://github.com/siddharth2798/libresim"
KEY = Path.home() / ".config/libresim/update_key.pem"
KEY_GD = ROOT / "game/core/update/update_key.gd"
GITHUB_MAX = 2 * 1024 ** 3  # GitHub: every file of a release must be under 2 GiB
VERSION = re.compile(r"^\d+\.\d+\.\d+(-[0-9A-Za-z.]+)?$")


def names(v: str) -> dict:
    """The update packages of a version by install kind; the scenery parts are found by pattern."""
    return {"macos": f"libresim-{v}-macos-program.tar.gz", "tar": f"libresim-{v}-linux-x86_64-program.tar.gz",
            "appimage": f"libresim-{v}-x86_64.AppImage"}


def entry(p: Path, base: str) -> dict:
    size = p.stat().st_size
    if not 0 < size < GITHUB_MAX:
        raise SystemExit(f"make_manifest: {p.name} is {size / 1e9:.2f} GB; GitHub takes files under 2 GiB")
    h = hashlib.sha256()
    with open(p, "rb") as f:
        while chunk := f.read(1 << 20):
            h.update(chunk)
    return {"name": p.name, "size": size, "sha256": h.hexdigest(), "url": base + p.name}


def note_lines(text: str) -> list:
    return [m.group(1).strip() for m in re.finditer(r"^[-*] (.+)$", text, re.M)][:6]


def payload(build: Path, v: str, notes: str, repo: str = REPO, downloads: str = "") -> dict:
    if not VERSION.match(v):
        raise SystemExit(f"make_manifest: {v} is not a version such as 0.2.0")
    base = downloads or f"{repo}/releases/download/v{v}/"
    packages = {}
    for kind, name in names(v).items():
        if not (build / name).is_file():
            raise SystemExit(f"make_manifest: {name} is missing in {build}: build the release first")
        packages[kind] = entry(build / name, base)
    sid = (build / "scenery-id.txt").read_text().strip()
    parts = sorted(build.glob(f"libresim-scenery-{sid}.tar.gz.*"))
    if not parts:
        raise SystemExit(f"make_manifest: no libresim-scenery-{sid}.tar.gz.* in {build}")
    lines = note_lines(notes)
    if not lines:
        raise SystemExit("make_manifest: the notes have no '- ' lines: the game would show an empty card")
    return {"version": v, "date": date.today().isoformat(), "notes": lines, "page": f"{repo}/releases/tag/v{v}",
            "scenery": {"id": sid, "files": [entry(p, base) for p in parts]}, "packages": packages}


def sign(text: str, key: Path) -> str:
    r = subprocess.run(["openssl", "dgst", "-sha256", "-sign", str(key)], input=text.encode(), stdout=subprocess.PIPE)
    if r.returncode != 0 or not r.stdout:
        raise SystemExit(f"make_manifest: openssl could not sign with {key}")
    return base64.b64encode(r.stdout).decode()


def game_key(gd: Path = KEY_GD) -> str:
    m = re.search(r'const PEM := "([^"]*)"', gd.read_text())
    return m.group(1).replace("\\n", "\n") if m else ""


def holds(update_json: Path, pem: str) -> bool:
    if not pem.strip():
        return False
    d = json.loads(update_json.read_text())
    with tempfile.TemporaryDirectory() as t:
        pub, sig = Path(t) / "pub.pem", Path(t) / "sig"
        pub.write_text(pem)
        sig.write_bytes(base64.b64decode(d["signature"]))
        r = subprocess.run(["openssl", "dgst", "-sha256", "-verify", str(pub), "-signature", str(sig)], input=d["payload"].encode(), capture_output=True)
    return r.returncode == 0


def main(argv) -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("build", type=Path, nargs="?")
    ap.add_argument("version", nargs="?")
    ap.add_argument("--notes", type=Path)
    ap.add_argument("--key", type=Path, default=KEY)
    ap.add_argument("--check", type=Path)
    a = ap.parse_args(argv)
    if a.check:
        ok = holds(a.check, game_key())
        print("signature holds" if ok else "NOT signed by the key in update_key.gd")
        return 0 if ok else 1
    if not (a.build and a.version and a.notes):
        ap.error("build folder, version and --notes are needed")
    if not a.key.is_file():
        raise SystemExit(f"make_manifest: no private key at {a.key}: run tools/package/make_update_key.sh once")
    text = json.dumps(payload(a.build, a.version, a.notes.read_text()), ensure_ascii=False)
    out = a.build / "update.json"
    out.write_text(json.dumps({"payload": text, "signature": sign(text, a.key)}, ensure_ascii=False) + "\n")
    if not holds(out, game_key()):
        out.unlink()
        raise SystemExit("make_manifest: the private key does not belong to the public one in update_key.gd: no game would accept this")
    print(f"wrote {out}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
