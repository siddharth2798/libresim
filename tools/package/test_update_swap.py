#!/usr/bin/env python3
"""The updater's swap script on this system: python3 tools/package/test_update_swap.py (macOS and Linux, no Godot).

Runs game/core/update/swap.sh on small fake installs in a temporary folder and checks, for each kind of install: the new
version replaces the old one and starts; scenery, recordings and override.cfg survive; a new version that does not start
is taken out again with everything back in place; a swap on quit starts nothing; an AppImage's own paths do not leak.
"""
import os
import subprocess
import sys
import tempfile
import time
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SWAP = ROOT / "game/core/update/swap.sh"
UNPACK = ROOT / "game/core/update/unpack.sh"
KINDS = ["tar", "macos", "appimage"]
GOOD = '#!/bin/sh\necho "run {v} ${{FREESIM_DATA:-none}}" >> "{log}"\n[ "$(cat "{state}")" = "trying {v}" ] && echo "started {v}" > "{state}"\nsleep 1\n'
BAD = '#!/bin/sh\necho "run {v} ${{FREESIM_DATA:-none}}" >> "{log}"\nexit 1\n'


def program(path: Path, text: str):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text)
    path.chmod(0o755)


class Swap(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory(prefix="libresim swap ")  # a space in the path, as in "Application Support"
        self.d = Path(self.tmp.name)
        self.log, self.state = self.d / "runs.txt", self.d / "state"
        # a fake .app has no Launch Services: start its program directly
        program(self.d / "open.sh", '#!/bin/sh\nexec "$1/Contents/MacOS/libresim"\n')

    def tearDown(self):
        self.tmp.cleanup()

    def make(self, kind, path: Path, v, good=True, data="old scenery"):
        text = (GOOD if good else BAD).format(v=v, log=self.log, state=self.state)
        if kind == "appimage":
            program(path, text)
            return path
        exe = path / ("Contents/MacOS/libresim" if kind == "macos" else "libresim.sh")
        program(exe, text)
        (path / "version.txt").write_text(v)
        if data:
            f = path / self.data(kind) / "tile.bin"
            f.parent.mkdir(parents=True)
            f.write_text(data)
        elif kind == "macos":
            (path / "Contents/Resources").mkdir(parents=True)
        return path

    @staticmethod
    def data(kind):
        return "Contents/Resources/data" if kind == "macos" else "data"

    def run_swap(self, kind, target, new, scenery="keep", after="open", pid=None, tries="8"):
        if pid is None:
            p = subprocess.Popen(["true"])
            p.wait()
            pid = p.pid  # a process that is gone
        env = dict(os.environ, SWAP_TRIES=tries, SWAP_OPEN=str(self.d / "open.sh").replace(" ", "?"),
                   FREESIM_DATA="/old/mount/data", APPDIR="/old/mount")
        return subprocess.run(["/bin/sh", str(SWAP), "swap", str(pid), kind, str(target), str(new), scenery, str(self.state), "0.2.0", after],
                              env=env, capture_output=True, text=True, timeout=60)

    def version(self, kind, p: Path):
        if kind == "appimage":
            return "0.2.0" if "run 0.2.0" in p.read_text() else "0.1.0"
        return (p / "version.txt").read_text()

    def leftovers(self, target):
        return [p.name for p in target.parent.iterdir() if "libresim-old" in p.name or "libresim-new" in p.name]

    def test_swaps_and_keeps_player_files(self):
        for kind in KINDS:
            with self.subTest(kind=kind):
                t = self.make(kind, self.d / f"{kind} install" / "libresim", "0.1.0")
                n = self.make(kind, self.d / f"{kind} new" / "libresim", "0.2.0", data="")
                kept = []
                if kind != "appimage":
                    res = t / ("Contents/Resources" if kind == "macos" else ".")
                    exe = t / ("Contents/MacOS" if kind == "macos" else ".")
                    (res / "recordings").mkdir()
                    (res / "recordings/flight.mkv").write_text("film")
                    (exe / "override.cfg").write_text("mobile")
                    kept = [res / "recordings/flight.mkv", exe / "override.cfg", t / self.data(kind) / "tile.bin"]
                r = self.run_swap(kind, t, n)
                self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
                self.assertEqual(self.version(kind, t), "0.2.0")
                self.assertEqual(self.state.read_text().strip(), "started 0.2.0")
                for k in kept:
                    self.assertTrue(k.is_file(), f"{k} was lost")
                self.assertEqual(self.leftovers(t), [])
                self.assertIn("run 0.2.0 none", self.log.read_text(), "the old scenery path leaked into the new version")

    def test_new_scenery_replaces_the_old(self):
        for kind in ["tar", "macos"]:
            with self.subTest(kind=kind):
                t = self.make(kind, self.d / f"{kind}1" / "libresim", "0.1.0")
                n = self.make(kind, self.d / f"{kind}2" / "libresim", "0.2.0", data="new scenery")
                self.assertEqual(self.run_swap(kind, t, n, scenery="new").returncode, 0)
                self.assertEqual((t / self.data(kind) / "tile.bin").read_text(), "new scenery")

    def test_version_that_does_not_start_is_taken_out(self):
        for kind in KINDS:
            with self.subTest(kind=kind):
                t = self.make(kind, self.d / f"{kind}1" / "libresim", "0.1.0")
                n = self.make(kind, self.d / f"{kind}2" / "libresim", "0.2.0", good=False, data="")
                self.assertEqual(self.run_swap(kind, t, n).returncode, 1)
                self.assertEqual(self.version(kind, t), "0.1.0")
                self.assertTrue(self.state.read_text().startswith("failed 0.2.0 "))
                if kind != "appimage":
                    self.assertEqual((t / self.data(kind) / "tile.bin").read_text(), "old scenery")
                self.assertEqual(self.leftovers(t), [])
                time.sleep(0.5)
                self.assertTrue(self.log.read_text().strip().endswith("run 0.1.0 none"), "the old version opens again")

    def test_on_quit_swaps_without_starting(self):
        t = self.make("tar", self.d / "a" / "libresim", "0.1.0")
        n = self.make("tar", self.d / "b" / "libresim", "0.2.0", data="")
        self.assertEqual(self.run_swap("tar", t, n, after="leave").returncode, 0)
        self.assertEqual(self.version("tar", t), "0.2.0")
        self.assertFalse(self.log.exists(), "nothing may start")
        self.assertEqual(self.state.read_text().strip(), "swapped 0.2.0")
        self.assertEqual(self.leftovers(t), ["libresim.libresim-old"])
        subprocess.run(["/bin/sh", str(SWAP), "clean", str(t)], check=True)
        self.assertEqual(self.leftovers(t), [])

    def test_waits_for_the_game_and_never_swaps_under_it(self):
        t = self.make("tar", self.d / "a" / "libresim", "0.1.0")
        n = self.make("tar", self.d / "b" / "libresim", "0.2.0", data="")
        game = subprocess.Popen(["sleep", "30"])
        try:
            self.assertEqual(self.run_swap("tar", t, n, pid=game.pid, tries="1").returncode, 1)
        finally:
            game.kill()
            game.wait()
        self.assertEqual(self.version("tar", t), "0.1.0")
        self.assertTrue(n.exists())

    def test_folder_without_write_access_changes_nothing(self):
        if os.geteuid() == 0:
            self.skipTest("root writes everywhere")
        t = self.make("tar", self.d / "a" / "libresim", "0.1.0")
        n = self.make("tar", self.d / "b" / "libresim", "0.2.0", data="")
        t.parent.chmod(0o555)
        try:
            self.assertEqual(self.run_swap("tar", t, n, after="leave").returncode, 1)
            self.assertEqual(self.version("tar", t), "0.1.0")
        finally:
            t.parent.chmod(0o755)

    def test_unpack_joins_parts(self):
        src = self.d / "src/data"
        src.mkdir(parents=True)
        (src / "tile.bin").write_bytes(os.urandom(300_000))
        whole = self.d / "s.tar.gz"
        subprocess.run(["tar", "-C", str(src.parent), "-czf", str(whole), "data"], check=True)
        raw = whole.read_bytes()
        parts = [self.d / "s.1", self.d / "s.2"]
        parts[0].write_bytes(raw[:100_000])
        parts[1].write_bytes(raw[100_000:])
        subprocess.run(["/bin/sh", str(UNPACK), str(self.d / "out dir"), *map(str, parts)], check=True)
        self.assertEqual((self.d / "out dir/data/tile.bin").read_bytes(), (src / "tile.bin").read_bytes())
        bad = subprocess.run(["/bin/sh", str(UNPACK), str(self.d / "out2"), str(parts[0])], capture_output=True)
        self.assertNotEqual(bad.returncode, 0, "a cut archive must fail")


if __name__ == "__main__":
    sys.exit(unittest.main(verbosity=1))
