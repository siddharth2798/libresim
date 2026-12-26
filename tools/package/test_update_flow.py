#!/usr/bin/env python3
"""Scenery downloads and whole updates on this system, without GitHub: python3 tools/package/test_update_flow.py (macOS and
Linux, needs Godot).

A local server stands in for the releases. The real game code (headless, tests/debug_update_flow.tscn) installs scenery
regions (download, pause, a brought file, remove), and reads the signed list, downloads, checks, unpacks and hands over to
swap.sh, which replaces a small fake install and starts the new one. Also covers the maintainer's side: the key pair
(make_update_key.sh), signing and checking (make_manifest.py) and the draft check; packing alone is test_scenery_pack.py.
Skipped where Godot is not installed. Muted, no window.
"""
import http.server
import json
import os
import shutil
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
from test_scenery_pack import TILES, make_data  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
GODOT = Path(os.environ.get("GODOT", Path.home() / ".local/bin/godot"))
V = "99.0.0"
NEW = '#!/bin/sh\necho "{v} $*" >> "{log}"\n[ "$(cat "{state}")" = "trying {v}" ] && echo "started {v}" > "{state}"\nsleep 1\n'
PROGRAM = {"macos": "Contents/MacOS/libresim", "tar": "libresim.sh"}
BIG = 20_000_000
STEP = 1_000_000  # bytes between two pauses of a slow server
BASE, SOUTH = "mumbai_pune", "kerala"


class Handler(http.server.BaseHTTPRequestHandler):
    folder: Path
    drops = 0  # answer this many requests that go on in a file with an error first
    cut = 0  # hang up after this many bytes of a file, once
    pace = 0.0  # s of pause after every STEP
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
        if rng and 0 < Handler.cut < len(raw):
            raw, Handler.cut = raw[:Handler.cut], 0
        try:
            for i in range(0, len(raw), STEP):
                self.wfile.write(raw[i:i + STEP])
                time.sleep(Handler.pace)
        except OSError:
            pass  # the game paused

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
        cls.keygen = [subprocess.run([str(ROOT / "tools/package/make_update_key.sh")], env=env, stdin=subprocess.DEVNULL, capture_output=True, text=True) for _ in range(2)]
        # the same key without its passphrase, so openssl does not ask
        cls.plain = cls.d / "plain.pem"
        subprocess.run(["openssl", "pkey", "-in", str(cls.key), "-passin", "env:UPDATE_KEY_PASS", "-out", str(cls.plain)], env=env, stdin=subprocess.DEVNULL, check=True)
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
        Handler.folder, Handler.drops, Handler.cut, Handler.pace, Handler.seen = self.rel, 0, 0, 0.0, []

    def install(self, kind):
        t = self.w / "installed" / ("libresim.app" if kind == "macos" else "libresim.AppImage" if kind == "appimage" else "libresim")
        put(t if kind == "appimage" else t / PROGRAM[kind], "#!/bin/sh\n# old\n", 0o755)
        return t

    def scenery(self, text="scenery", big=0, limit=scenery_pack.PART):
        """The packed regions on the server, as make_release.sh makes them: {region: its entry of need.json}."""
        data = self.w / "src data"
        make_data(data, text, big)
        n = scenery_pack.pack_all(data, self.rel, scenery_pack.regions(), self.url, limit)
        self.need.write_text(json.dumps(n))
        return {p["region"]: p for p in n["packs"]}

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
        put(self.rel / mm.names(V)["rpm"], "a Fedora package: dnf installs it, the game only names it")
        self.sign()

    def sign(self, key=None):
        text = json.dumps(mm.payload(self.rel, V, "# Notes\n- Softer touchdowns\n", downloads=self.url))
        (self.rel / "update.json").write_text(json.dumps({"payload": text, "signature": mm.sign(text, key or self.plain)}))

    def run_game(self, how, kind="tar", target="", regions=(BASE,), files=(), need=None):
        env = dict(os.environ, UPDATE_DIR=str(self.dl), UPDATE_URL=self.url, UPDATE_PEM=str(self.d / "pub.pem"), UPDATE_KIND=kind,
                   UPDATE_TARGET=str(target), UPDATE_HOW=how, SCENERY_ROOT=str(self.store), SCENERY_NEED=str(need or self.need),
                   SCENERY_REGIONS=",".join(regions), SCENERY_FILES="\n".join(map(str, files)), SWAP_TRIES="20",
                   SWAP_OPEN=str(self.w / "open.sh").replace(" ", "?"))
        put(self.w / "open.sh", '#!/bin/sh\nexec "$1/Contents/MacOS/libresim"\n', 0o755)
        r = subprocess.run([str(GODOT), "--headless", "--audio-driver", "Dummy", "--path", str(ROOT / "game"), "res://tests/debug_update_flow.tscn"],
                           env=env, capture_output=True, text=True, timeout=120)
        return r.returncode, r.stdout + r.stderr

    def get(self, *regions):
        code, out = self.run_game("scenery", regions=regions)
        self.assertEqual(code, 0, out)

    def wait_state(self, want):
        """Also until swap.sh is through: it reads the state for another moment, and a test that went on and deleted the
        file made it say "It did not start." and take the new version out again (2026-12-17)."""
        log = self.dl / "swap.log"
        for _ in range(100):
            if self.state.is_file() and self.state.read_text().strip() == want:
                if not want.startswith("started ") or log.read_text().rstrip().endswith(f"done: {want.split()[1]} started"):
                    return
            time.sleep(0.2)
        self.fail(f"state is {self.state.read_text() if self.state.is_file() else 'missing'}, not {want}")

    def program(self, kind, t):
        return (t if kind == "appimage" else t / PROGRAM[kind]).read_text()

    def tile(self, region):
        p = self.store / f"data/terrain/h/0/{TILES[region]}.r16"
        return p.read_text() if p.is_file() else None

    def ids(self):
        return {p.stem: json.loads(p.read_text())["id"] for p in (self.store / "packs").glob("*.json")} if (self.store / "packs").is_dir() else {}

    def downloaded(self):
        return {s[0] for s in Handler.seen if "scenery" in s[0] and s[0].endswith(".gz")}

    # the regions

    def test_first_start_then_another_region(self):
        n = self.scenery()
        self.get(BASE)
        self.assertEqual(self.ids(), {BASE: n[BASE]["id"]})
        self.assertEqual((self.tile(BASE), self.tile(SOUTH)), ("scenery", None))
        self.assertEqual(self.downloaded(), {n[BASE]["files"][0]["name"]}, "only what was asked for")
        self.get(SOUTH, BASE)
        self.assertEqual(self.ids(), {BASE: n[BASE]["id"], SOUTH: n[SOUTH]["id"]})
        self.assertEqual((self.tile(BASE), self.tile(SOUTH)), ("scenery", "kerala"))
        left = sorted(p.relative_to(self.store).as_posix() for p in self.store.rglob("*") if p.is_file() and p.parts[-2] not in ("packs",) and "data" not in p.parts)
        self.assertEqual([x for x in left if not x.endswith(".sh")], [], "the archives and leftovers are gone")
        self.assertTrue(all(s[2] == "libresim" for s in Handler.seen), "nothing about the player in the requests")

    def test_remove_gives_the_space_back_and_it_can_come_again(self):
        self.scenery()
        self.get(BASE, SOUTH)
        self.assertEqual(self.run_game("remove", regions=[SOUTH, BASE])[0], 0)
        self.assertEqual(list(self.ids()), [BASE], "the starter stays")
        self.assertEqual((self.tile(BASE), self.tile(SOUTH)), ("scenery", None))
        self.get(SOUTH)
        self.assertEqual(self.tile(SOUTH), "kerala")

    def test_download_goes_on_after_pause_and_lost_connection(self):
        self.scenery(big=2 * BIG)
        Handler.drops, Handler.pace = 1, 0.04  # 40 MB in 1.6 s
        code, out = self.run_game("pause", regions=[SOUTH])
        self.assertEqual(code, 0, out)
        self.assertIn("FLOW paused", out)
        self.assertEqual(self.tile(SOUTH), "kerala")
        first = [s for s in Handler.seen if s[1] and s[1].startswith("bytes=0-")]
        self.assertEqual(len(first), 1, "nothing is downloaded twice")

    def test_the_numbers_move_all_the_time_over_one_connection(self):
        self.scenery(big=2 * BIG)
        Handler.pace = 0.04
        code, out = self.run_game("scenery", regions=[SOUTH])
        self.assertEqual(code, 0, out)
        steps = int(out.split("FLOW steps ")[1].split()[0])
        self.assertGreaterEqual(steps, 8, "the player sees it move, not a jump every 16 MB")
        self.assertEqual(len([s for s in Handler.seen if s[1]]), 1, f"one request for the whole file: {Handler.seen}")

    def test_brought_files_in_any_order_and_the_wrong_one(self):
        n = self.scenery(big=BIG, limit=8_000_000)
        files = [self.rel / f["name"] for f in n[SOUTH]["files"]]
        self.assertEqual([f.suffix for f in files], [".aa", ".ab", ".ac"])
        base = self.rel / n[BASE]["files"][0]["name"]
        code, out = self.run_game("file", files=[files[2], files[0]])
        self.assertEqual(code, 7, out)
        self.assertEqual(self.ids(), {})
        code, out = self.run_game("file", files=[files[2], base, files[0], files[1]])
        self.assertEqual(code, 0, out)
        self.assertEqual(set(self.ids()), {BASE, SOUTH}, "two regions at once")
        self.assertEqual(Handler.seen, [], "a brought file needs no internet")
        self.assertTrue(all(f.is_file() for f in files), "the player's files stay")

    def test_damaged_scenery_is_refused(self):
        n = self.scenery()
        f = self.rel / n[BASE]["files"][0]["name"]
        raw = bytearray(f.read_bytes())
        raw[300] ^= 1
        f.write_bytes(raw)
        code, out = self.run_game("scenery")
        self.assertEqual(code, 5, out)
        self.assertEqual((self.ids(), self.tile(BASE)), ({}, None))

    # updates

    def test_every_kind_updates_and_starts(self):
        self.scenery()
        self.get(BASE)
        self.release()
        for kind in ["tar", "macos", "appimage"]:
            with self.subTest(kind=kind):
                self.state.unlink(missing_ok=True)
                Handler.seen = []
                t = self.install(kind)
                code, out = self.run_game("restart", kind, t)
                self.assertEqual(code, 0, out)
                self.wait_state(f"started {V}")
                self.assertIn(V, self.program(kind, t))
                self.assertNotIn("failed", (self.dl / "swap.log").read_text())
                self.assertEqual(self.downloaded(), set(), "the same scenery must not be downloaded again")
                self.assertTrue(all(s[2] == "libresim" for s in Handler.seen), "nothing about the player in the requests")

    def test_update_brings_the_changed_region_only(self):
        old = self.scenery("old")
        self.get(BASE, SOUTH)
        before = self.w / "old need.json"
        shutil.copy(self.need, before)
        new = self.scenery("new")
        self.assertEqual([r for r in new if new[r]["id"] != old[r]["id"]], [BASE])
        self.release()
        Handler.seen = []
        code, out = self.run_game("restart", "appimage", self.install("appimage"), need=before)
        self.assertEqual(code, 0, out)
        self.wait_state(f"started {V}")
        self.assertEqual(self.downloaded(), {new[BASE]["files"][0]["name"]}, "not Kerala (the same), nor regions the player does not have")
        self.assertEqual((self.tile(BASE), self.ids()[BASE]), ("old", old[BASE]["id"]), "the old version still has its own: it may be taken back")
        self.assertEqual(self.run_game("start")[0], 0)
        self.assertEqual((self.tile(BASE), self.tile(SOUTH)), ("new", "kerala"))
        self.assertEqual(self.ids(), {BASE: new[BASE]["id"], SOUTH: new[SOUTH]["id"]})

    def test_update_taken_back_keeps_the_old_scenery(self):
        old = self.scenery("old")
        self.get(BASE)
        before = self.w / "old need.json"
        shutil.copy(self.need, before)
        self.scenery("new")
        self.release()
        self.assertEqual(self.run_game("restart", "tar", self.install("tar"), need=before)[0], 0)
        self.wait_state(f"started {V}")
        code, out = self.run_game("start", need=before)  # the version before starts again
        self.assertIn(f"FLOW installed {BASE}", out)
        self.assertEqual((self.tile(BASE), self.ids()), ("old", {BASE: old[BASE]["id"]}))

    def test_lost_connection_goes_on_where_it_stopped(self):
        self.scenery()
        self.get(BASE)
        self.release()
        Handler.cut, Handler.drops, Handler.seen = BIG // 2, 2, []
        code, out = self.run_game("restart", "tar", self.install("tar"))
        self.assertEqual(code, 0, out)
        self.wait_state(f"started {V}")
        ranges = [s[1] for s in Handler.seen if s[1]]
        self.assertEqual(sum(r.startswith("bytes=0-") for r in ranges), 1, f"the first half is fetched once: {ranges}")
        self.assertEqual(len(ranges), 4, f"half of it, two errors, then the rest: {ranges}")

    def test_when_i_quit_swaps_and_starts_nothing(self):
        self.scenery()
        self.get(BASE)
        self.release()
        t = self.install("tar")
        code, out = self.run_game("quit", "tar", t)
        self.assertEqual(code, 0, out)
        self.wait_state(f"swapped {V}")
        self.assertIn(V, self.program("tar", t))
        self.assertFalse(self.log.exists())

    def test_tampered_file_and_foreign_list_change_nothing(self):
        self.scenery()
        self.get(BASE)
        self.release()
        t = self.install("tar")
        f = self.rel / mm.names(V)["tar"]
        raw = bytearray(f.read_bytes())
        raw[1000] ^= 1
        f.write_bytes(raw)
        code, out = self.run_game("restart", "tar", t)
        self.assertEqual(code, 5, out)
        self.assertIn("damaged", out)
        self.assertNotIn(V, self.program("tar", t))
        other = self.w / "other.pem"
        subprocess.run(["openssl", "genpkey", "-algorithm", "RSA", "-pkeyopt", "rsa_keygen_bits:2048", "-out", str(other)], check=True, capture_output=True)
        self.sign(other)
        code, out = self.run_game("check", "tar", t)
        self.assertIn("not signed", out)
        self.assertNotIn("FLOW available", out)

    def test_no_release_is_up_to_date(self):
        code, out = self.run_game("check", "tar", self.install("tar"))
        self.assertEqual(code, 0, out)
        self.assertIn("Up to date.", out)

    # the maintainer's side

    def test_key_manifest_and_draft_checks(self):
        self.assertEqual(self.keygen[0].returncode, 0, self.keygen[0].stderr)
        self.assertNotEqual(self.keygen[1].returncode, 0, "an existing key is never replaced")
        self.assertIn("ENCRYPTED PRIVATE KEY", self.key.read_text())
        packs = self.scenery()
        self.release()
        u = self.rel / "update.json"
        self.assertTrue(mm.holds(u, mm.game_key(self.gd)))
        self.assertFalse(mm.holds(u, ""))
        d = json.loads(u.read_text())
        files = json.loads(d["payload"])

        def assets(fs):
            return {"assets": [{"name": f["name"], "size": f["size"], "digest": "sha256:" + f["sha256"]} for f in fs]}
        game, land = assets(files["packages"].values()), {check_draft.tag(p): assets(p["files"]) for p in packs.values()}
        self.assertEqual(check_draft.problems(d, V, game, land), [])
        scenery_files = sum(len(p["files"]) for p in json.loads(d["payload"])["scenery"]["packs"])  # every region's files
        self.assertEqual(len(check_draft.problems(d, "1.0.0", assets([]), {})), 1 + len(mm.names(V)) + scenery_files)
        land[check_draft.tag(packs[SOUTH])]["assets"][0]["digest"] = "sha256:0"
        self.assertEqual(len(check_draft.problems(d, V, game, land)), 1)


if __name__ == "__main__":
    sys.exit(unittest.main(verbosity=1))
