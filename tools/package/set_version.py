#!/usr/bin/env python3
"""Write a new version number into every file that holds it.

  python3 tools/package/set_version.py <version such as 0.2.0> [--date 2027-01-31]

game/project.godot is the one the game reads; game/export_presets.cfg and packaging/flatpak/ must say the same
(tests/test_updates.gd). The version must be newer than the one there, or the same (then nothing changes).
"""
import argparse
import re
import sys
from datetime import date
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
VERSION = re.compile(r"^(0|[1-9]\d*)\.(0|[1-9]\d*)\.(0|[1-9]\d*)$")  # macOS takes numbers only
PROJECT = "game/project.godot"
PRESETS = "game/export_presets.cfg"
FLATPAK = "packaging/flatpak/org.freesim.FreeSim.yml"
METAINFO = "packaging/flatpak/org.freesim.FreeSim.metainfo.xml"


def parts(v: str) -> tuple:
    m = VERSION.match(v)
    if m is None:
        raise SystemExit(f"set_version: '{v}' is not a version such as 0.2.0")
    return tuple(int(x) for x in m.groups())


def current(root: Path = ROOT) -> str:
    m = re.search(r'^config/version="([^"]*)"$', (root / PROJECT).read_text(), re.M)
    if m is None:
        raise SystemExit(f"set_version: no config/version in {PROJECT}")
    return m.group(1)


def swap(path: Path, pattern: str, new: str, times: int):
    text, n = re.subn(pattern, lambda _m: new, path.read_text(), flags=re.M)
    if n != times:
        raise SystemExit(f"set_version: {path.name}: expected {times} place(s) for {pattern}, found {n}")
    return text


def set_version(v: str, day: str, root: Path = ROOT) -> bool:
    """True when the files changed. Every file is worked out before the first is written."""
    old = current(root)
    if parts(v) < parts(old):
        raise SystemExit(f"set_version: {v} is older than {old}, the version in {PROJECT}")
    if v == old:
        return False
    o = re.escape(old)
    texts = {
        PROJECT: swap(root / PROJECT, rf'^config/version="{o}"$', f'config/version="{v}"', 1),
        PRESETS: swap(root / PRESETS, rf'(?<=version="){o}(?="$)', v, 2),
        FLATPAK: swap(root / FLATPAK, rf"(?<=libresim-){o}(?=-linux)", v, 1),
        METAINFO: swap(root / METAINFO, r"^  <releases>$", f'  <releases>\n    <release version="{v}" date="{day}"/>', 1),
    }
    for rel, text in texts.items():
        (root / rel).write_text(text)
    return True


def main(argv) -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("version")
    ap.add_argument("--date", default=date.today().isoformat())
    a = ap.parse_args(argv)
    print(f"version {a.version}" if set_version(a.version, a.date) else f"already version {a.version}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
