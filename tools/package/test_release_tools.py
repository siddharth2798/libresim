#!/usr/bin/env python3
"""The scripts behind the Release button (.github/workflows/release.yml) and "Publish release.command", without GitHub: a
stand-in `gh` answers from a folder. Setting the version, the list of published scenery, signing a draft, making it public.
  python3 tools/package/test_release_tools.py        needs openssl; no network, nothing is published"""
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import check_draft  # noqa: E402
import make_manifest as mm  # noqa: E402
import set_version as sv  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
V = "99.0.0"
SHA = "ab" * 32

GH = '''#!{python}
import json, pathlib, shutil, sys
d, a = pathlib.Path({folder!r}), sys.argv[1:]
with open(d / "calls.txt", "a") as f:
    f.write(" ".join(a) + "\\n")
def out(s): print(s); sys.exit(0)
if a[0] == "auth": sys.exit(0)
if a[:2] == ["release", "list"]: out((d / "draft.txt").read_text())
if a[0] == "api" and a[1].endswith("/latest"): out((d / "latest.txt").read_text())
if a[0] == "api": out("c0ffee1234567" if "/commits/" in a[1] else (d / "scenery.json").read_text())
p = d / (a[2] + ".json")
if a[:2] == ["release", "view"]:
    if not p.is_file(): sys.exit(1)
    if "body" in a: out((d / "notes.md").read_text())
    if "--jq" in a: out("  files")
    out(p.read_text())
if a[:2] == ["release", "upload"]:
    shutil.copy(a[3], d / "update.json")
    r = json.loads(p.read_text())
    r["assets"].append({{"name": "update.json", "size": 1, "state": "uploaded"}})
    p.write_text(json.dumps(r))
'''


def assets(files):
    return {"assets": [{"name": f["name"], "size": f["size"], "state": "uploaded", "digest": "sha256:" + f["sha256"]} for f in files]}


class SceneryFiles(unittest.TestCase):
    """pack_scenery of make_release.sh, on a small stand-in for data/processed (the packing itself is test_scenery_pack.py)."""

    def test_the_optional_files_travel_when_they_exist(self):
        text = (Path(__file__).parent / "make_release.sh").read_text()
        body = text[text.index("pack_scenery() {"):]
        body = body[:body.index("\n}\n") + 3]
        optional = {"airways.json", "procedures.json", "obstacles.json"}  # the game runs without them, and shows less
        for there in (True, False):
            with self.subTest(there=there), tempfile.TemporaryDirectory() as tmp:
                w = Path(tmp)
                data = w / "processed"
                for rel in ["terrain/meta.json", "buildings/0_0.col", "terminals/VABB_model.json", "airports.json", "navaids.json",
                            "runways.json", "airport_ops.json", "ils.json", *(optional if there else [])]:
                    (data / rel).parent.mkdir(parents=True, exist_ok=True)
                    (data / rel).write_text("{}")
                (w / "out/scenery/data").mkdir(parents=True)
                head = f'set -euo pipefail; python3() {{ :; }}; DATA="{data}"; B="{w}/out"; ROOT="{ROOT}"; PUBLISHED=/dev/null; V=0\n'
                r = subprocess.run(["bash", "-c", head + body + "pack_scenery\n"], capture_output=True, text=True)
                self.assertEqual(r.returncode, 0, r.stderr)
                got = {p.name for p in (w / "out/scenery/data").iterdir()}
                self.assertEqual(got & optional, optional if there else set())
                self.assertIn("runways.json", got)


class Version(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.w = Path(self.tmp.name)
        for rel in [sv.PROJECT, sv.PRESETS, sv.FLATPAK, sv.METAINFO]:
            (self.w / rel).parent.mkdir(parents=True, exist_ok=True)
            shutil.copy(ROOT / rel, self.w / rel)

    def tearDown(self):
        self.tmp.cleanup()

    def texts(self):
        return {rel: (self.w / rel).read_text() for rel in [sv.PROJECT, sv.PRESETS, sv.FLATPAK, sv.METAINFO]}

    def test_every_file_gets_the_version_and_nothing_else_changes(self):
        old, before = sv.current(self.w), self.texts()
        self.assertTrue(sv.set_version(V, "2027-01-31", self.w))
        after = self.texts()
        self.assertIn(f'config/version="{V}"', after[sv.PROJECT])
        self.assertEqual(after[sv.PRESETS].count(f'version="{V}"'), 2)
        self.assertIn(f"libresim-{V}-linux-x86_64.tar.gz", after[sv.FLATPAK])
        self.assertIn(f'<release version="{V}" date="2027-01-31"/>', after[sv.METAINFO])
        self.assertIn(f'<release version="{old}"', after[sv.METAINFO], "older releases stay listed")
        for rel in before:
            changed = [a for a, b in zip(before[rel].splitlines(), after[rel].splitlines()) if a != b]
            self.assertTrue(rel == sv.METAINFO or all(old in line for line in changed), f"{rel}: {changed}")

    def test_same_version_changes_nothing_and_bad_ones_stop(self):
        before = self.texts()
        self.assertFalse(sv.set_version(sv.current(self.w), "2027-01-31", self.w))
        for bad in ["0.0.1", "1.2", "v1.2.3", "1.2.3-beta", "1.2.3; rm x", "01.2.3"]:
            with self.assertRaises(SystemExit):
                sv.set_version(bad, "2027-01-31", self.w)
        self.assertEqual(self.texts(), before)


class Scenery(unittest.TestCase):
    def test_published_list_names_every_region_on_our_releases(self):
        all_regions = json.loads((ROOT / "game/core/scenery/regions.json").read_text())["regions"]
        packs = json.loads((ROOT / "packaging/scenery.json").read_text())["packs"]
        published = [p["region"] for p in packs]
        # every region in order; an add-on (Ladakh) may wait for its first upload: the game calls it "not out yet"
        self.assertEqual(published, [r["id"] for r in all_regions if r["id"] in published])
        self.assertEqual([r["id"] for r in all_regions if r["id"] not in published and not r.get("addon")], [])
        for p in packs:
            self.assertRegex(p["id"], r"^[0-9a-f]{16}$")
            for f in p["files"]:
                self.assertEqual(f["url"], f"{mm.REPO}/releases/download/{check_draft.tag(p)}/{f['name']}")
                self.assertRegex(f["sha256"], r"^[0-9a-f]{64}$")


class Workflow(unittest.TestCase):
    def test_release_workflow_uses_no_secret(self):
        for f in (ROOT / ".github/workflows").glob("*.yml"):
            self.assertIsNone(re.search(r"secrets\s*[.\[:]", f.read_text()), f"{f.name}: the key stays with its owner")
        run = (ROOT / "run.sh").read_text()
        v = re.search(r'GODOT_VERSION: "([^"]+)"', (ROOT / ".github/workflows/release.yml").read_text()).group(1)
        self.assertRegex(run, rf'GODOT_VERSION="?{re.escape(v)}', "the same Godot as run.sh")


@unittest.skipUnless(shutil.which("openssl"), "needs openssl")
class Sign(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.w = Path(self.tmp.name)
        self.gh = self.w / "gh"
        self.gh.mkdir()
        (self.w / "bin").mkdir()
        (self.w / "bin/gh").write_text(GH.format(python=sys.executable, folder=str(self.gh)))
        (self.w / "bin/gh").chmod(0o755)
        self.key, self.gd = self.w / "key.pem", self.w / "key.gd"
        subprocess.run(["openssl", "genpkey", "-algorithm", "RSA", "-pkeyopt", "rsa_keygen_bits:2048", "-out", str(self.key)], check=True, capture_output=True)
        self.public(self.key)
        packs = json.loads((ROOT / "packaging/scenery.json").read_text())
        (self.gh / "scenery.json").write_text(json.dumps(packs))
        for p in packs["packs"]:
            (self.gh / f"{check_draft.tag(p)}.json").write_text(json.dumps(assets(p["files"])))
        self.packages = [{"name": n, "size": 1000 + i, "sha256": SHA} for i, n in enumerate(mm.names(V).values())]
        (self.gh / f"v{V}.json").write_text(json.dumps(assets(self.packages)))
        (self.gh / "draft.txt").write_text(f"v{V}")
        (self.gh / "latest.txt").write_text("")  # signed already
        (self.gh / "notes.md").write_text("# New\n- Softer touchdowns\n")

    def tearDown(self):
        self.tmp.cleanup()

    def public(self, key):
        pem = subprocess.run(["openssl", "pkey", "-in", str(key), "-pubout"], check=True, capture_output=True, text=True).stdout
        self.gd.write_text('const PEM := "%s"\n' % pem.replace("\n", "\\n"))

    def sign(self, answers, *args):
        env = dict(os.environ, PATH=f"{self.w / 'bin'}:{os.environ['PATH']}", UPDATE_KEY=str(self.key), UPDATE_KEY_GD=str(self.gd))
        r = subprocess.run([str(ROOT / "tools/package/sign_release.sh"), *args], input=answers, env=env, capture_output=True, text=True)
        calls = (self.gh / "calls.txt").read_text().splitlines() if (self.gh / "calls.txt").is_file() else []
        return r.returncode, r.stdout + r.stderr, [c for c in calls if c.startswith(("release upload", "release edit"))]

    def test_signs_what_github_holds_and_publishes_after_two_yeses(self):
        code, out, changes = self.sign("y\ny\n")
        self.assertEqual(code, 0, out)
        self.assertTrue(mm.holds(self.gh / "update.json", mm.game_key(self.gd)))
        d = json.loads(json.loads((self.gh / "update.json").read_text())["payload"])
        self.assertEqual((d["version"], d["notes"]), (V, ["Softer touchdowns"]))
        self.assertEqual({p["name"]: p["sha256"] for p in d["packages"].values()}, {p["name"]: SHA for p in self.packages})
        published = json.loads((ROOT / "packaging/scenery.json").read_text())["packs"]  # every pack this version uses
        self.assertEqual(len(d["scenery"]["packs"]), len(published))
        self.assertEqual([c.split()[1] for c in changes], ["upload", "edit"])
        self.assertIn("--draft=false --latest", changes[1])

    def test_no_means_no(self):
        code, out, changes = self.sign("n\n")
        self.assertEqual((code, changes), (0, []), out)
        code, out, changes = self.sign("y\nn\n")
        self.assertEqual((code, [c.split()[1] for c in changes]), (0, ["upload"]), out)

    def test_a_release_published_without_signature_is_found(self):
        (self.gh / "draft.txt").write_text("")
        (self.gh / "latest.txt").write_text(f"v{V}")
        code, out, changes = self.sign("y\ny\n")
        self.assertEqual((code, [c.split()[1] for c in changes]), (0, ["upload", "edit"]), out)

    def test_stops_before_signing_when_something_is_wrong(self):
        half = assets(self.packages)
        half["assets"].pop()
        cases = {
            "a package is missing": lambda: (self.gh / f"v{V}.json").write_text(json.dumps(half)),
            "no draft": lambda: (self.gh / "draft.txt").write_text(""),
            "a region is not uploaded": lambda: next(self.gh.glob("scenery-*.json")).unlink(),
            "the notes are empty": lambda: (self.gh / "notes.md").write_text("Nothing in a list"),
            "another key": lambda: subprocess.run(["openssl", "genpkey", "-algorithm", "RSA", "-pkeyopt", "rsa_keygen_bits:2048", "-out", str(self.key)], check=True, capture_output=True),
        }
        for what, spoil in cases.items():
            with self.subTest(what):
                self.tearDown()
                self.setUp()
                spoil()
                code, out, changes = self.sign("y\ny\n")
                self.assertNotEqual(code, 0, out)
                self.assertEqual(changes, [], out)


if __name__ == "__main__":
    unittest.main(verbosity=1)
