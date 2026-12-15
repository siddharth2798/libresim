#!/usr/bin/env python3
"""The first start and whole updates on this system, without GitHub: python3 tools/package/test_update_flow.py (macOS and
Linux, needs Godot).

A local server stands in for the releases. The real game code (headless, tests/debug_update_flow.tscn) installs the scenery
(download, pause, a brought file), and reads the signed list, downloads, checks, unpacks and hands over to swap.sh, which
replaces a small fake install and starts the new one. Also covers the maintainer's side: the key pair
(make_update_key.sh), packing the scenery (scenery_pack.py), signing and checking (make_manifest.py) and the draft check.
Skipped where Godot is not installed. Muted, no window.
"""
import http.server
import json
import os
import subprocess
import sys
import tarfile
import tempfile
import threading
import time
import unittest
import zipfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import check_draft  # noqa: E402
import make_manifest as mm  # noqa: E402
import scenery_pack  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
GODOT = Path(os.environ.get("GODOT", Path.home() / ".local/bin/godot"))
V = "99.0.0"
NEW = '#!/bin/sh\necho "{v} $*" >> "{log}"\n[ "$(cat "{state}")" = "trying {v}" ] && echo "started {v}" > "{state}"\nsleep 1\n'
PROGRAM = {"macos": "Contents/MacOS/libresim", "tar": "libresim.sh"}
BIG = 20_000_000  # more than one 16 MB piece


class Handler(http.server.BaseHTTPRequestHandler):
    folder: Path
    drops = 0  # answer this many piece requests with an error first
    seen: list = []

    def do_GET(self):
        p = self.folder / self.path.rsplit("/", 1)[-1]
        rng = self.headers.get("Range")
        Handler.seen.append((p.name, rng, self.headers.get("User-Agent")))
        if not p.is_file():
            return self.send_error(404)
        raw = p.read_bytes()
        if rng and Handler.drops > 0 and not rng.startswith("bytes=0-"):
            Handler.drops -= 1
            return self.send_error(503)
        if rng:
            a, b = (int(x) for x in rng.split("=")[1].split("-"))
            self.send_response(206)
            self.send_header("Content-Range", f"bytes {a}-{b}/{len(raw)}")
            raw = raw[a:b + 1]
        else:
            self.send_response(200)
        self.send_header("Content-Length", str(len(raw)))
        self.end_headers()
        self.wfile.write(raw)

    def log_message(self, *_a):
        pass


def put(p: Path, text: str, mode=0o644):
    p.parent.mkdir(parents=True, exist_ok=True)
    p.write_text(text)
    p.chmod(mode)


@unittest.skipUnless(GODOT.exists(), "Godot is not installed")
class Flow(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.tmp = tempfile.TemporaryDirectory(prefix="libresim flow ")
        cls.d = Path(cls.tmp.name)
        cls.key, cls.gd = cls.d / "key.pem", cls.d / "update_key.gd"
        cls.gd.write_text((ROOT / "game/core/update/update_key.gd").read_text())
        env = dict(os.environ, UPDATE_KEY=str(cls.key), UPDATE_KEY_GD=str(cls.gd), UPDATE_KEY_PASS="only for this test")
        cls.keygen = [subprocess.run([str(ROOT / "tools/package/make_update_key.sh")], env=env, capture_output=True, text=True) for _ in range(2)]
        # the same key without its passphrase, so openssl does not ask
        cls.plain = cls.d / "plain.pem"
        subprocess.run(["openssl", "pkey", "-in", str(cls.key), "-passin", "env:UPDATE_KEY_PASS", "-out", str(cls.plain)], env=env, check=True)
        (cls.d / "pub.pem").write_text(mm.game_key(cls.gd))
        cls.server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Handler)
        threading.Thread(target=cls.server.serve_forever, daemon=True).start()
        cls.url = f"http://127.0.0.1:{cls.server.server_port}/r/"

    @classmethod
    def tearDownClass(cls):
        cls.server.shutdown()
        cls.tmp.cleanup()

    def setUp(self):
        self.w = self.d / self._testMethodName
        self.rel = self.w / "release"
        self.rel.mkdir(parents=True)
        self.log, self.dl, self.store = self.w / "runs.txt", self.w / "down loads", self.w / "game data" / "scenery"
        self.state = self.dl / "state"
        self.need = self.rel / "scenery-need.json"
        Handler.folder, Handler.drops, Handler.seen = self.rel, 0, []

    def install(self, kind):
        t = self.w / "installed" / ("libresim.app" if kind == "macos" else "libresim.AppImage" if kind == "appimage" else "libresim")
        put(t if kind == "appimage" else t / PROGRAM[kind], "#!/bin/sh\n# old\n", 0o755)
        return t

    def scenery(self, text="scenery", size=BIG, limit=scenery_pack.PART):
        """A packed scenery on the server, as make_release.sh makes it; its need.json."""
        src = self.w / f"src {text}"
        put(src / "data/airports.json", text)
        (src / "data/terrain").mkdir()
        (src / "data/terrain/tile.bin").write_bytes(os.urandom(size))
        d = scenery_pack.name(src / "data")
        n = scenery_pack.need(d, scenery_pack.pack(src / "data", self.rel, d["id"], limit), self.url)
        self.need.write_text(json.dumps(n))
        return n

    def release(self):
        """Packages of version V, as make_release.sh lays them out."""
        prog = NEW.format(v=V, log=self.log, state=self.state)
        pad = os.urandom(BIG)
        src = self.w / "src"
        for kind, top in [("macos", "libresim.app"), ("tar", "libresim")]:
            put(src / kind / top / PROGRAM[kind], prog, 0o755)
            (src / kind / top / "pad.bin").write_bytes(pad)
        with tarfile.open(self.rel / mm.names(V)["tar"], "w:gz", compresslevel=1) as t:
            t.add(src / "tar/libresim", "libresim")
        with zipfile.ZipFile(self.rel / mm.names(V)["macos"], "w") as z:
            for p in sorted((src / "macos").rglob("*")):
                z.write(p, p.relative_to(src / "macos"))
        put(self.rel / mm.names(V)["appimage"], prog + "exit 0\n" + "#" * 100, 0o755)
        self.sign()

    def sign(self, key=None):
        text = json.dumps(mm.payload(self.rel, V, "# Notes\n- Softer touchdowns\n", downloads=self.url))
        (self.rel / "update.json").write_text(json.dumps({"payload": text, "signature": mm.sign(text, key or self.plain)}))

    def run_game(self, how, kind="tar", target="", have="", files=()):
        env = dict(os.environ, UPDATE_DIR=str(self.dl), UPDATE_URL=self.url, UPDATE_PEM=str(self.d / "pub.pem"), UPDATE_KIND=kind,
                   UPDATE_TARGET=str(target), UPDATE_HOW=how, UPDATE_HAVE=have, SCENERY_ROOT=str(self.store), SCENERY_NEED=str(self.need),
                   SCENERY_FILES="\n".join(map(str, files)), SWAP_TRIES="20", SWAP_OPEN=str(self.w / "open.sh").replace(" ", "?"))
        put(self.w / "open.sh", '#!/bin/sh\nexec "$1/Contents/MacOS/libresim"\n', 0o755)
        r = subprocess.run([str(GODOT), "--headless", "--audio-driver", "Dummy", "--path", str(ROOT / "game"), "res://tests/debug_update_flow.tscn"],
                           env=env, capture_output=True, text=True, timeout=120)
        return r.returncode, r.stdout + r.stderr

    def wait_state(self, want):
        for _ in range(100):
            if self.state.is_file() and self.state.read_text().strip() == want:
                return
            time.sleep(0.2)
        self.fail(f"state is {self.state.read_text() if self.state.is_file() else 'missing'}, not {want}")

    def program(self, kind, t):
        return (t if kind == "appimage" else t / PROGRAM[kind]).read_text()

    def installed(self, n):
        return (self.store / n["id"] / "data/airports.json").read_text()

    # the first start

    def test_first_start_downloads_the_scenery(self):
        n = self.scenery()
        self.assertEqual([f["name"] for f in n["files"]], [f"libresim-scenery-{n['id']}.tar.gz"])
        code, out = self.run_game("scenery")
        self.assertEqual(code, 0, out)
        self.assertEqual(self.installed(n), "scenery")
        self.assertEqual([p.name for p in self.store.iterdir() if p.is_dir()], [n["id"]], "the archive and leftovers are gone")
        self.assertTrue(all(s[2] == "libresim" for s in Handler.seen))

    def test_first_start_goes_on_after_pause_and_lost_connection(self):
        n = self.scenery(size=2 * BIG)
        Handler.drops = 1
        code, out = self.run_game("pause")
        self.assertEqual(code, 0, out)
        self.assertIn("FLOW paused", out)
        self.assertEqual(self.installed(n), "scenery")
        first = [s for s in Handler.seen if s[1] and s[1].startswith("bytes=0-")]
        self.assertEqual(len(first), 1, "nothing is downloaded twice")

    def test_brought_files_in_any_order_and_the_wrong_one(self):
        n = self.scenery(limit=8_000_000)
        files = [self.rel / f["name"] for f in n["files"]]
        self.assertEqual([f.suffix for f in files], [".aa", ".ab", ".ac"])
        code, out = self.run_game("file", files=[files[2], files[0]])
        self.assertEqual(code, 7, out)
        self.assertFalse((self.store / n["id"]).exists())
        code, out = self.run_game("file", files=[files[2], files[0], files[1]])
        self.assertEqual(code, 0, out)
        self.assertEqual(self.installed(n), "scenery")
        self.assertEqual(Handler.seen, [], "a brought file needs no internet")
        self.assertTrue(all(f.is_file() for f in files), "the player's files stay")

    def test_damaged_scenery_is_refused(self):
        n = self.scenery(size=1000)
        f = self.rel / n["files"][0]["name"]
        raw = bytearray(f.read_bytes())
        raw[500] ^= 1
        f.write_bytes(raw)
        code, out = self.run_game("scenery")
        self.assertEqual(code, 5, out)
        self.assertFalse((self.store / n["id"]).exists())

    # updates

    def test_every_kind_updates_and_starts(self):
        n = self.scenery(size=1000)
        self.release()
        for kind in ["tar", "macos", "appimage"]:
            with self.subTest(kind=kind):
                self.state.unlink(missing_ok=True)
                Handler.seen = []
                t = self.install(kind)
                code, out = self.run_game("restart", kind, t, n["id"])
                self.assertEqual(code, 0, out)
                self.wait_state(f"started {V}")
                self.assertIn(V, self.program(kind, t))
                self.assertFalse(any("scenery" in s[0] for s in Handler.seen), "the same scenery must not be downloaded again")
                self.assertTrue(all(s[2] == "libresim" for s in Handler.seen), "nothing about the player in the requests")

    def test_new_scenery_comes_with_the_update(self):
        old = self.scenery("old", size=1000)
        self.assertEqual(self.run_game("scenery")[0], 0)
        new = self.scenery("new", size=5000, limit=3000)
        self.release()
        t = self.install("appimage")
        code, out = self.run_game("restart", "appimage", t, old["id"])
        self.assertEqual(code, 0, out)
        self.wait_state(f"started {V}")
        self.assertEqual(self.installed(new), "new")
        self.assertEqual(self.installed(old), "old", "the old one stays until the new version has cleaned up: it may be taken back")

    def test_lost_connection_goes_on_with_the_next_piece(self):
        n = self.scenery(size=1000)
        self.release()
        Handler.drops = 2
        code, out = self.run_game("restart", "tar", self.install("tar"), n["id"])
        self.assertEqual(code, 0, out)
        self.wait_state(f"started {V}")
        ranges = [s[1] for s in Handler.seen if s[1]]
        self.assertEqual(sum(r.startswith("bytes=0-") for r in ranges), 1, f"the first piece is fetched once: {ranges}")
        self.assertEqual(len(ranges), 4, f"two errors, then the rest: {ranges}")

    def test_when_i_quit_swaps_and_starts_nothing(self):
        n = self.scenery(size=1000)
        self.release()
        t = self.install("tar")
        code, out = self.run_game("quit", "tar", t, n["id"])
        self.assertEqual(code, 0, out)
        self.wait_state(f"swapped {V}")
        self.assertIn(V, self.program("tar", t))
        self.assertFalse(self.log.exists())

    def test_tampered_file_and_foreign_list_change_nothing(self):
        n = self.scenery(size=1000)
        self.release()
        t = self.install("tar")
        f = self.rel / mm.names(V)["tar"]
        raw = bytearray(f.read_bytes())
        raw[1000] ^= 1
        f.write_bytes(raw)
        code, out = self.run_game("restart", "tar", t, n["id"])
        self.assertEqual(code, 5, out)
        self.assertIn("damaged", out)
        self.assertNotIn(V, self.program("tar", t))
        other = self.w / "other.pem"
        subprocess.run(["openssl", "genpkey", "-algorithm", "RSA", "-pkeyopt", "rsa_keygen_bits:2048", "-out", str(other)], check=True, capture_output=True)
        self.sign(other)
        code, out = self.run_game("check", "tar", t, n["id"])
        self.assertIn("not signed", out)
        self.assertNotIn("FLOW available", out)

    def test_no_release_is_up_to_date(self):
        code, out = self.run_game("check", "tar", self.install("tar"), "x")
        self.assertEqual(code, 0, out)
        self.assertIn("Up to date.", out)

    # the maintainer's side

    def test_key_manifest_and_draft_checks(self):
        self.assertEqual(self.keygen[0].returncode, 0, self.keygen[0].stderr)
        self.assertNotEqual(self.keygen[1].returncode, 0, "an existing key is never replaced")
        self.assertIn("ENCRYPTED PRIVATE KEY", self.key.read_text())
        self.scenery(size=1000)
        self.release()
        u = self.rel / "update.json"
        self.assertTrue(mm.holds(u, mm.game_key(self.gd)))
        self.assertFalse(mm.holds(u, ""))
        d = json.loads(u.read_text())
        files = json.loads(d["payload"])

        def assets(fs):
            return {"assets": [{"name": f["name"], "size": f["size"], "digest": "sha256:" + f["sha256"]} for f in fs]}
        game, land = assets(files["packages"].values()), assets(files["scenery"]["files"])
        self.assertEqual(check_draft.problems(d, V, game, land), [])
        self.assertEqual(len(check_draft.problems(d, "1.0.0", assets([]), assets([]))), 5)
        land["assets"][0]["digest"] = "sha256:0"
        self.assertEqual(len(check_draft.problems(d, V, game, land)), 1)

    def test_scenery_packs_the_same_every_time(self):
        src = self.w / "src"
        put(src / "data/b/x.bin", "x" * 5000)
        put(src / "data/a.json", "{}")
        outs = []
        for name in ["one", "two"]:
            (self.w / name).mkdir()
            os.utime(src / "data/a.json", (time.time() + len(outs) * 999, 1000 + len(outs)))
            d = scenery_pack.name(src / "data")
            outs.append((d["id"], scenery_pack.pack(src / "data", self.w / name, d["id"])[0][2]))
        self.assertEqual(outs[0], outs[1])
        put(src / "data/a.json", "[]")
        self.assertNotEqual(scenery_pack.name(src / "data")["id"], outs[0][0])


if __name__ == "__main__":
    sys.exit(unittest.main(verbosity=1))
