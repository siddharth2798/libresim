#!/usr/bin/env python3
"""The loader films are a release asset, not part of git (run by hand: python3 tools/test_loader_films.py).

Covers tools/pack_loader_films.py (a reproducible zip and the env file) and the part of tools/run_raw.sh that downloads,
checks, unpacks and stamps it (a file:// URL stands in for the release; no network). The films are optional: every
failure must leave run.sh going. Needs bash 4 for the second half (run_raw.sh uses associative arrays). Standard library.
"""
import hashlib
import os
import subprocess
import sys
import tempfile
import unittest
import zipfile
from pathlib import Path

HERE = Path(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, str(HERE))
import pack_loader_films as plf  # noqa: E402

JPG = b"\xff\xd8\xff\xe0" + b"frame"


def make_loader(root: Path, clips=("a_gate", "b_ghats"), frames=3) -> Path:
    loader = root / "game/ui/loader"
    for c in clips:
        (loader / c).mkdir(parents=True)
        for i in range(frames):
            (loader / c / ("%03d.jpg" % i)).write_bytes(JPG + c.encode() + bytes([i]))
    return loader


def find_bash4():
    for b in ("/opt/homebrew/bin/bash", "/usr/local/bin/bash", "/bin/bash", "/usr/bin/bash"):
        if os.path.exists(b) and subprocess.run([b, "-c", "((BASH_VERSINFO[0] >= 4))"]).returncode == 0:
            return b
    return None


class Pack(unittest.TestCase):
    def test_zip_is_reproducible_and_rooted_at_ui_loader(self):
        with tempfile.TemporaryDirectory() as t:
            loader = make_loader(Path(t))
            sha1, size, n = plf.pack(loader, Path(t) / "one.zip")
            sha2, _, _ = plf.pack(loader, Path(t) / "two.zip")
            self.assertEqual(sha1, sha2)  # same frames, same bytes: the SHA-256 in the env file stays valid
            self.assertEqual(sha1, hashlib.sha256((Path(t) / "one.zip").read_bytes()).hexdigest())
            self.assertEqual(n, 6)
            names = zipfile.ZipFile(Path(t) / "one.zip").namelist()
            self.assertEqual(names[0], "ui/loader/a_gate/000.jpg")
            self.assertEqual(len(names), 6)

    def test_a_gap_or_a_non_jpeg_is_refused(self):
        with tempfile.TemporaryDirectory() as t:
            loader = make_loader(Path(t))
            (loader / "a_gate/001.jpg").unlink()
            with self.assertRaises(SystemExit) as e:
                plf.pack(loader, Path(t) / "x.zip")
            self.assertIn("no gap", str(e.exception))
        with tempfile.TemporaryDirectory() as t:
            loader = make_loader(Path(t))
            (loader / "b_ghats/002.jpg").write_bytes(b"not a jpeg")
            with self.assertRaises(SystemExit):
                plf.pack(loader, Path(t) / "x.zip")

    def test_main_writes_the_env_file_run_sh_reads(self):
        with tempfile.TemporaryDirectory() as t:
            loader = make_loader(Path(t))
            env = Path(t) / "loader_films.env"
            rc = plf.main(["--version", "7", "--repo", "o/r", "--loader", str(loader), "--out", t, "--env", str(env)])
            self.assertEqual(rc, 0)
            kv = dict(line.split("=", 1) for line in env.read_text().splitlines() if line and not line.startswith("#"))
            self.assertEqual(kv["LOADER_FILMS_URL"], "https://github.com/o/r/releases/download/loader-films-7/loader-films-7.zip")
            self.assertEqual(kv["LOADER_FILMS_FRAMES"], "6")
            self.assertEqual(kv["LOADER_FILMS_SHA256"], hashlib.sha256((Path(t) / "loader-films-7.zip").read_bytes()).hexdigest())

    def test_the_committed_env_file_is_complete(self):
        env = HERE / "loader_films.env"
        self.assertTrue(env.exists(), "tools/loader_films.env is the pointer run.sh follows (python3 tools/pack_loader_films.py --version N)")
        kv = dict(line.split("=", 1) for line in env.read_text().splitlines() if line and not line.startswith("#"))
        self.assertEqual(set(kv), {"LOADER_FILMS_URL", "LOADER_FILMS_SHA256", "LOADER_FILMS_BYTES", "LOADER_FILMS_FRAMES"})
        self.assertRegex(kv["LOADER_FILMS_SHA256"], r"^[0-9a-f]{64}$")
        self.assertTrue(kv["LOADER_FILMS_URL"].startswith("https://"))


class Install(unittest.TestCase):
    def setUp(self):
        self.bash = find_bash4()
        if self.bash is None:
            self.skipTest("needs bash 4")

    def run_raw(self, w: Path, env: dict, body: str) -> subprocess.CompletedProcess:
        (w / "tools").mkdir(exist_ok=True)
        (w / "tools/22_a320_fetch.sh").write_text("PIN=" + "0" * 40 + "\n")  # run_raw.sh reads the A320 pin from it
        script = ('set -Eeuo pipefail; STAMPS=data/.stamps; A320=0; note() { echo "note: $*"; }; fetch_begin() { :; }; dl_credit() { :; }\n'
                  f'source "{HERE}/run_raw.sh"\n{body}\n')
        return subprocess.run([self.bash, "-c", script], cwd=w, capture_output=True, text=True, env={**os.environ, **env})

    def pack_into(self, root: Path):
        loader = make_loader(root / "src")
        sha, size, n = plf.pack(loader, root / "films.zip")
        return {"LOADER_FILMS_URL": f"file://{root / 'films.zip'}", "LOADER_FILMS_SHA256": sha, "LOADER_FILMS_FRAMES": str(n)}

    def test_download_unpack_keep_imports_stamp_and_stale_frames(self):
        with tempfile.TemporaryDirectory() as t:
            w = Path(t)
            env = self.pack_into(w)
            old = w / "game/ui/loader/a_gate"
            old.mkdir(parents=True)
            (old / "009.jpg").write_bytes(JPG)  # a frame of an older, longer version
            (old / "009.jpg.import").write_text("x")
            r = self.run_raw(w, env, 'films_done && echo DONE_BEFORE || echo NOT_DONE_BEFORE; films_get; films_done && echo DONE_AFTER; films_files | wc -l')
            self.assertEqual(r.returncode, 0, r.stderr)
            self.assertIn("NOT_DONE_BEFORE", r.stdout)
            self.assertIn("DONE_AFTER", r.stdout)
            self.assertIn("loader films installed", r.stdout)
            self.assertTrue((w / "game/ui/loader/b_ghats/002.jpg").exists())
            self.assertIn('importer="keep"', (w / "game/ui/loader/b_ghats/002.jpg.import").read_text())
            self.assertFalse((old / "009.jpg").exists(), "a frame the new version does not have must go (the film would play it)")
            self.assertFalse((old / "009.jpg.import").exists())
            self.assertEqual((w / "data/.stamps/loader_films.sha256").read_text().strip(), env["LOADER_FILMS_SHA256"])
            self.assertFalse((w / "data/raw/loader_films/films.zip").exists(), "the zip is removed once unpacked")
            self.assertTrue(r.stdout.strip().endswith("0"), "nothing left to download once the stamp matches")

    def test_a_wrong_hash_or_a_missing_release_never_stops_the_run(self):
        with tempfile.TemporaryDirectory() as t:
            w = Path(t)
            env = self.pack_into(w)
            for what, bad in (("hash", {**env, "LOADER_FILMS_SHA256": "0" * 64}),
                              ("url", {**env, "LOADER_FILMS_URL": f"file://{w}/nonexistent.zip"})):
                r = self.run_raw(w, bad, "films_get; echo AFTER")
                self.assertEqual(r.returncode, 0, f"{what}: {r.stderr}")
                self.assertIn("AFTER", r.stdout)
                self.assertIn("WARNING: the loader films were not installed", r.stdout, what)
                self.assertFalse((w / "data/.stamps/loader_films.sha256").exists(), what)
                self.assertFalse((w / "game/ui/loader/a_gate/000.jpg").exists(), what)

    def test_films_that_came_with_an_old_checkout_count_as_installed_until_the_version_changes(self):
        with tempfile.TemporaryDirectory() as t:
            w = Path(t)
            env = self.pack_into(w)
            make_loader(w)  # six frames in place, no stamp
            r = self.run_raw(w, env, "films_done && echo DONE || echo NOT_DONE; films_files | wc -l")
            self.assertIn("DONE", r.stdout.splitlines()[0])
            self.assertTrue(r.stdout.strip().endswith("0"))
            (w / "data/.stamps").mkdir(parents=True)
            (w / "data/.stamps/loader_films.sha256").write_text("1" * 64 + "\n")  # a stamp of another version: fetch again
            r = self.run_raw(w, env, "films_done && echo DONE || echo NOT_DONE")
            self.assertEqual(r.stdout.strip(), "NOT_DONE")

    def test_the_films_are_skipped_on_request_and_without_a_pointer(self):
        with tempfile.TemporaryDirectory() as t:
            w = Path(t)
            env = self.pack_into(w)
            r = self.run_raw(w, {**env, "LOADER_FILMS": "0"}, "raw_active films && echo ACTIVE || echo SKIPPED")
            self.assertEqual(r.stdout.strip(), "SKIPPED")
            r = self.run_raw(w, {**env, "LOADER_FILMS_URL": ""}, "raw_active films && echo ACTIVE || echo SKIPPED")
            self.assertEqual(r.stdout.strip(), "SKIPPED")
            r = self.run_raw(w, env, "raw_active films && echo ACTIVE || echo SKIPPED")
            self.assertEqual(r.stdout.strip(), "ACTIVE")


if __name__ == "__main__":
    unittest.main()
