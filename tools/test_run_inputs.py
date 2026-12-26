#!/usr/bin/env python3
"""run.sh tracks exactly the helper modules each pipeline step imports (run by hand: python3 tools/test_run_inputs.py).

run.sh rebuilds a step when a script in its IN[..] list changes. A helper the step imports but IN leaves out never
rebuilds it (stale data); a helper IN lists but the step does not import rebuilds it for nothing (a 20 min step for
an edit it cannot see). So for every step: the local modules its scripts import, followed through their own imports,
must equal the .py files of IN (a glob like tools/building/*.py counts as its files). common, regions, osm_regions and
region_defs are shared by nearly every step and stay untracked (INFRA). Steps 06 and 06a (the committed aircraft json)
are left out: they are rebuilt only by hand. Also: every local import in tools/ resolves to a file, and a step that reads
every OSM extract lists each far region's own one.
Standard library only (check_requirements.py, next to this file, does the import reading).
"""
import ast
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

HERE = Path(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, str(HERE))
import check_requirements as cr  # noqa: E402

INFRA = {"common.py", "regions.py", "osm_regions.py", "region_defs.py",
         "made_from.py", "code_hash.py", "check_requirements.py"}  # made_from.SHARED: they decide what is redone, not how
SKIP_STEPS = {"06", "06a"}


def py_files():
    return sorted(p for p in HERE.rglob("*.py") if ".venv" not in p.parts and "__pycache__" not in p.parts
                  and "package" not in p.parts and "blender" not in p.parts and "a320_spike" not in p.parts)


def closure(roots):
    seen, todo = set(), list(roots)
    while todo:
        p = todo.pop()
        if p in seen:
            continue
        seen.add(p)
        todo.extend(cr.local_imports(p)[0])
    return seen


def pkg(p):
    return p.relative_to(HERE).as_posix()


class RunInputs(unittest.TestCase):
    def test_every_local_import_resolves(self):
        broken = {}
        for p in py_files():
            _, bad = cr.local_imports(p)
            if bad:
                broken[pkg(p)] = sorted(bad)
        self.assertEqual(broken, {}, "imports of tools/ modules that do not exist (a moved or renamed helper?)")

    def test_each_step_tracks_what_it_imports(self):
        steps = cr.in_entries(HERE.parent / "run.sh")
        self.assertGreater(len(steps), 15)  # guards the reader: an empty table would pass for nothing
        problems = []
        for step, entries in sorted(steps.items()):
            if step in SKIP_STEPS:
                continue
            tracked = {p for e in entries for p in cr.expand_entry(e)}
            roots = {p for p in tracked if p.name[:2].isdigit()}
            self.assertTrue(roots, f"step {step} lists no numbered script")
            needed = closure(roots) - roots
            needed = {p for p in needed if p.name not in INFRA and p.name != "__init__.py"}
            tracked = {p for p in tracked - roots if p.name != "__init__.py"}
            for p in sorted(needed - tracked):
                problems.append(f"step {step} imports {pkg(p)} but IN[{step}] does not list it (an edit would not rebuild it)")
            for p in sorted(tracked - needed):
                problems.append(f"step {step} lists {pkg(p)} but never imports it (an edit would rebuild it for nothing)")
        self.assertEqual(problems, [], "\n" + "\n".join(problems))

    def test_steps_that_read_every_extract_track_the_far_regions(self):
        """Until 2026-12-25 no step listed Ladakh's own OSM file, so fetching it rebuilt nothing."""
        run_sh = HERE.parent / "run.sh"
        regions = [json.loads(p.read_text()) for p in sorted((HERE / "regions").glob("*.json"))]
        far = {f"data/raw/{r['osm']}" for r in regions if r.get("osm")}
        far |= {f"data/raw/osm/{z}-latest.osm.pbf" for r in regions for z in r.get("extracts", ())}
        self.assertTrue(far)
        lists = dict(re.findall(r'^IN\[(\w+)\]="([^"]*)"', run_sh.read_text(), re.M))
        readers, problems = set(), []
        for step, entries in cr.in_entries(run_sh).items():
            files = {p for e in entries for p in cr.expand_entry(e)}
            if any(re.search(r"\biter_osm\(", p.read_text()) for p in files):
                readers.add(step)
                problems += [f"step {step} reads {f} but IN[{step}] does not list it" for f in sorted(far - set(lists[step].split()))]
        self.assertLessEqual({"04", "13", "17", "20", "27"}, readers)  # guards the search
        self.assertEqual(problems, [], "\n" + "\n".join(problems))

    def test_step_04_tracks_the_open_buildings_of_every_region_that_asks_for_them(self):
        lists = dict(re.findall(r'^IN\[(\w+)\]="([^"]*)"', (HERE.parent / "run.sh").read_text(), re.M))
        regions = [json.loads(p.read_text()) for p in sorted((HERE / "regions").glob("*.json"))]
        want = {f"data/raw/{r['raw_dir']}/open_buildings/*.npz" for r in regions if r.get("open_buildings")}
        self.assertTrue(want)
        self.assertEqual(want - set(lists["04"].split()), set(), "new outlines would not rebuild step 04")

    def test_each_step_tracks_the_reference_tables_it_reads(self):
        """A committed table (tools/ref/*.json) named in a step's code, not only in its comments, is in its IN list."""
        tables = {p.name for p in (HERE / "ref").glob("*.json")}
        self.assertIn("obstacles_aip.json", tables)
        problems = []
        for step, entries in sorted(cr.in_entries(HERE.parent / "run.sh").items()):
            if step in SKIP_STEPS:
                continue
            listed = {e.rsplit("/", 1)[-1] for e in entries if e.startswith("tools/ref/")}
            for p in sorted(closure({p for e in entries for p in cr.expand_entry(e)})):
                names = {n.value for n in ast.walk(ast.parse(p.read_text())) if isinstance(n, ast.Constant) and isinstance(n.value, str)}
                used = {t for t in tables for n in names if n == t or n.endswith("/" + t)}
                problems += [f"step {step}: {pkg(p)} reads tools/ref/{t} but IN[{step}] does not list it" for t in sorted(used - listed)]
        self.assertEqual(problems, [], "\n" + "\n".join(problems))

    def test_a_layout_change_re_records_the_hashes_and_rebuilds_nothing(self):
        bash = next((b for b in ("/opt/homebrew/bin/bash", "/usr/local/bin/bash", "/bin/bash", "/usr/bin/bash")
                     if os.path.exists(b) and subprocess.run([b, "-c", "((BASH_VERSINFO[0] >= 4))"]).returncode == 0), None)
        if bash is None:
            self.skipTest("needs bash 4 (run_stale.sh uses associative arrays)")
        with tempfile.TemporaryDirectory() as tmp:
            w = Path(tmp)
            (w / "tools").mkdir()
            (w / "data/.stamps").mkdir(parents=True)
            shutil.copy(HERE / "code_hash.py", w / "tools/code_hash.py")
            (w / "tools/x.py").write_text("def f(a):\n    return a + 1\n")
            (w / "data/out.json").write_text("{}")
            (w / "data/.stamps/x.done").write_text("")
            # a record written before the move: another layout, the script under its old path
            (w / "data/.stamps/x.hashes").write_text("# code 2 layout 1\n0123456789abcdef0123456789abcdef01234567  tools/old_x.py\n")
            script = (
                'cd "$1"; STAMPS=data/.stamps; HASHPY=python3; declare -A OUT=([x]="data/out.json") IN=([x]="tools/x.py") DEP=() FORCE=()\n'
                'note() { echo "note: $*"; }; dry() { return 1; }\n'
                f'source "{HERE}/run_stale.sh"\n'
                'echo "before: $(why_run x)"; migrate_hashes x; echo "after: $(why_run x)"; sed -n 1p data/.stamps/x.hashes\n')
            out = subprocess.run([bash, "-c", script, "bash", str(w)], capture_output=True, text=True, check=True).stdout.splitlines()
            tag = subprocess.run([sys.executable, "-I", str(HERE / "code_hash.py"), "--tag"], capture_output=True, text=True).stdout.strip()
            self.assertIn("layout", tag)
            self.assertEqual("before: ", out[0], out)  # only moved: not stale
            self.assertIn("note: recorded what step x was built from", out)
            self.assertEqual("after: ", out[-2], out)  # the same step, up to date after the re-record
            self.assertEqual(tag, out[-1])

    def test_the_reader_sees_package_globs(self):
        steps = cr.in_entries(HERE.parent / "run.sh")
        files = {pkg(p) for e in steps["10"] for p in cr.expand_entry(e)}
        self.assertIn("building/geom.py", files)  # step 10 tracks the building package by glob
        self.assertIn("10_buildings.py", files)


if __name__ == "__main__":
    unittest.main()
