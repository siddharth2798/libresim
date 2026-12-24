#!/usr/bin/env python3
"""Fingerprints decide what the pipeline redoes: the same from every Python (code_hash.py), and a tile step remakes exactly
the tiles whose inputs changed (made_from.py), shown on the real 21_shore.py over a small made-up coast. No data/ needed.

Both failed on 2026-12-17: 21_shore.py kept every tile that existed, so the shore of the old lakes stayed, and after a
Python upgrade no script could be compared.   Run: tools/.venv/bin/python tools/test_made_from.py"""
import contextlib
import gzip
import importlib.util
import io
import json
import os
import shutil
import subprocess
import sys
import tempfile
import time
import unittest
from pathlib import Path
from unittest import mock

import numpy as np

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import code_hash  # noqa: E402
import made_from as MF  # noqa: E402
import osm_regions  # noqa: E402


class Fingerprints(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.w = Path(self.tmp.name)

    def tearDown(self):
        self.tmp.cleanup()

    def hash_of(self, text, name="x.py"):
        (self.w / name).write_text(text)
        return code_hash.file_hash(self.w / name)

    def test_code_counts_and_comments_do_not(self):
        a = self.hash_of('"""Doc."""\nimport os\n\ndef f(a, *, b=None):\n    """doc"""\n    return f"{a!r:>3}" + str(b)\n')
        self.assertEqual(a, self.hash_of('import os  # why\ndef f(a, *, b = None):\n    return f"{a!r:>3}"+str(b)\n'))
        for other in ["b=0", "b=False", "b=''", "b=[]"]:
            self.assertNotEqual(a, self.hash_of(f'import os\ndef f(a, *, {other}):\n    return f"{{a!r:>3}}" + str(b)\n'), other)
        self.assertNotEqual(self.hash_of("def f():\n    return\n"), self.hash_of("def f():\n    return None\n"))
        self.assertNotEqual(self.hash_of("[x for x in y]"), self.hash_of("async def f():\n    [x async for x in y]"))

    def test_every_python_here_gives_the_same(self):
        files = sorted(str(p) for p in HERE.glob("*.py"))
        seen = {}
        for name in ["python3", "/usr/bin/python3", *(f"python3.{n}" for n in range(8, 20))]:
            exe = shutil.which(name)
            if exe and subprocess.run([exe, "-c", "import ast, sys; sys.exit(sys.version_info < (3, 8))"], capture_output=True).returncode == 0:
                out = subprocess.run([exe, "-I", str(HERE / "code_hash.py"), *files], capture_output=True, text=True).stdout
                version = subprocess.run([exe, "-V"], capture_output=True, text=True).stdout.strip()
                seen[version] = out
        first = next(iter(seen.values()))
        self.assertEqual(len(first.splitlines()), len(files))
        self.assertEqual([v for v, out in seen.items() if out != first], [], f"compared {sorted(seen)}")

    def test_the_time_in_a_gzip_header_is_not_content(self):
        a, b, c = self.w / "a.gz", self.w / "b.gz", self.w / "c.gz"
        a.write_bytes(gzip.compress(b"water" * 99, mtime=1))
        b.write_bytes(gzip.compress(b"water" * 99, mtime=99999))
        c.write_bytes(gzip.compress(b"Water" * 99, mtime=1))
        self.assertEqual(code_hash.bytes_hash(a), code_hash.bytes_hash(b))
        self.assertNotEqual(code_hash.bytes_hash(a), code_hash.bytes_hash(c))

    def test_the_cache_sees_a_big_file_change(self):
        big, store = self.w / "big.tif", str(self.w / "cache.json")
        big.write_bytes(b"a" * (code_hash.BIG + 1))
        one = code_hash.Cache(store, True)
        h = one.hash(str(big))
        one.save()
        self.assertEqual(code_hash.Cache(store).hash(str(big)), h)
        big.write_bytes(b"b" * (code_hash.BIG + 1))
        os.utime(big, ns=(time.time_ns(), time.time_ns() + 10**9))
        self.assertNotEqual(code_hash.Cache(store).hash(str(big)), h)


class OneAfterAnother:
    """Stands in for the process pool: workers of a fresh process would not see the folders of this test."""
    def __init__(self, *_a):
        pass

    def __enter__(self):
        return self

    def __exit__(self, *_a):
        pass

    def map(self, fn, jobs, chunksize=1):
        return map(fn, jobs)


class Shore(unittest.TestCase):
    """A row of five level-3 tiles (80 m a texel: a tile sees 92 texels into the next). Sea in the west of 0, in 2 a lake that
    comes within 40 texels of 1 and 3, 4 dry."""

    LAKE = [np.s_[300:420, 40:728]]
    WITH_ISLAND = [np.s_[300:360, 40:300], np.s_[300:420, 300:728]]  # in the west, in sight of 1 and not of 3

    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        w = Path(self.tmp.name)
        spec = importlib.util.spec_from_file_location("shore", HERE / "21_shore.py")
        self.m = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(self.m)
        self.script = w / "21_shore.py"
        shutil.copy(HERE / "21_shore.py", self.script)
        self.m.__file__ = str(self.script)
        self.m.LC, self.m.SD, self.m.ProcessPoolExecutor = w / "lc", w / "sd", OneAfterAnother
        self.stamps, MF.STAMPS = MF.STAMPS, w / "stamps"
        (w / "lc/3").mkdir(parents=True)
        self.n = self.m.N
        for x in range(5):
            self.lc(x, {0: [np.s_[:, :400]], 2: self.LAKE}.get(x, []))

    def tearDown(self):
        MF.STAMPS = self.stamps
        self.tmp.cleanup()

    def lc(self, x, water=()):
        a = np.zeros((self.n, self.n), np.uint8)
        for part in water:
            a[part] = 255
        (self.m.LC / "3" / f"{x}_0.r8.gz").write_bytes(gzip.compress(a.tobytes(), 1))

    def run_step(self, *args):
        """The tiles it wrote, by their column."""
        before = {p: p.stat().st_mtime_ns for p in self.m.SD.rglob("*.gz")}
        old, sys.argv = sys.argv, ["21_shore.py", *args]
        out, sys.stdout = sys.stdout, open(os.devnull, "w")
        try:
            self.m.main()
        finally:
            sys.stdout.close()
            sys.argv, sys.stdout = old, out
        return sorted(int(p.name.split("_")[0]) for p in self.m.SD.rglob("*.gz") if before.get(p) != p.stat().st_mtime_ns)

    def there(self):
        return sorted(int(p.name.split("_")[0]) for p in self.m.SD.rglob("*.gz"))

    def test_only_tiles_whose_water_changed_are_made_again(self):
        first = self.run_step()
        self.assertEqual(first, [0, 1, 2, 3], "water in or next to them; 4 has none in reach")
        self.assertEqual(self.run_step(), [], "nothing changed")
        self.lc(2, self.WITH_ISLAND)
        self.assertEqual(self.run_step(), [1, 2], "the lake's tile and the neighbour that sees the island; the rest is kept")
        self.assertEqual(self.run_step(), [])

    def test_a_tile_that_lost_its_water_loses_its_file(self):
        self.run_step()
        self.lc(2)
        self.run_step()
        self.assertEqual(self.there(), [0])
        self.assertEqual(self.run_step(), [], "an empty tile is known to be empty")
        (self.m.LC / "3" / "0_0.r8.gz").unlink()
        self.run_step()
        self.assertEqual(self.there(), [], "a tile that is no longer made goes too")

    def test_tiles_of_unknown_origin_and_missing_ones_are_made(self):
        self.run_step()
        (self.m.SD / "3" / "2_0.rg8.gz").unlink()
        self.assertEqual(self.run_step(), [2])
        shutil.rmtree(MF.STAMPS)
        self.assertEqual(self.run_step(), [0, 1, 2, 3], "files without a record: it cannot be known that they are current")

    def test_a_changed_script_makes_all_and_a_comment_none(self):
        self.run_step()
        self.script.write_text("# a comment\n" + self.script.read_text())
        self.assertEqual(self.run_step(), [])
        self.script.write_text(self.script.read_text().replace("FETCH_M = 7500.0", "FETCH_M = 7000.0"))
        self.assertEqual(self.run_step(), [0, 1, 2, 3])

    def test_only_and_force(self):
        self.run_step()
        self.lc(2, self.WITH_ISLAND)
        self.assertEqual(self.run_step("--only", "3:2_0"), [2])
        self.assertEqual(self.run_step(), [1], "--only did not call the others current")
        self.assertEqual(self.run_step("--force"), [0, 1, 2, 3])


def load_step(file):
    spec = importlib.util.spec_from_file_location("step_" + file[:2], HERE / file)
    m = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(m)
    return m


class OsmExtracts(unittest.TestCase):
    """The files steps 17, 20 and 27 keep from the OSM extracts are read again when a far region's own extract arrives or
    changes. Until 2026-12-25 they were not: Ladakh was built without roads, paved areas and levelled airport ground."""

    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.w = Path(self.tmp.name)
        self.far = self.w / "far.osm.pbf"
        (self.w / "west.osm.pbf").write_bytes(b"west")
        self.reads = 0

        def iter_osm(*_a):
            self.reads += 1
            return iter(())
        self.set(MF, "STAMPS", self.w / "stamps")
        self.set(osm_regions, "PBFS", [self.w / "west.osm.pbf"])
        self.set(osm_regions, "REGION_PBFS", [self.far])  # not fetched yet
        self.set(osm_regions, "iter_osm", iter_osm)

    def set(self, obj, name, value):
        p = mock.patch.object(obj, name, value)
        p.start()
        self.addCleanup(p.stop)

    def check(self, read):
        def reads(why, n):
            before = self.reads
            with contextlib.redirect_stdout(io.StringIO()):
                read()
            self.assertEqual(self.reads - before, n, why)
        reads("nothing kept yet", 1)
        reads("nothing changed", 0)
        self.far.write_bytes(b"far")
        reads("the far region's extract was fetched", 1)
        reads("nothing changed since", 0)
        self.far.write_bytes(b"far, edited")
        reads("the far region's extract changed", 1)
        (self.w / "west.osm.pbf").write_bytes(b"west, edited")
        reads("a main extract changed", 1)
        reads("nothing changed since", 0)

    def test_airport_outlines(self):
        m = load_step("17_airport_fixups.py")
        m.AERO_CACHE = self.w / "aerodromes.json"
        self.check(m.aerodromes)

    def test_an_outline_file_of_unknown_origin_is_read_again(self):
        m = load_step("17_airport_fixups.py")
        m.AERO_CACHE = self.w / "aerodromes.json"
        m.AERO_CACHE.write_text("[]")
        m.aerodromes()
        self.assertEqual(self.reads, 1)

    def test_ways(self):
        import ways_extract
        self.set(ways_extract, "CACHE", self.w / "ways.npz")
        self.check(ways_extract.load)

    def test_paved_areas(self):
        m = load_step("27_pavement.py")
        m.SURF_CACHE = self.w / "aeroway_areas.json"
        self.check(m.osm_areas)

    def test_roads_leave_out_a_region_that_was_never_fetched(self):
        m = load_step("20_roads_rivers.py")
        self.set(m.c, "RAW", self.w / "raw")
        self.set(m.R, "T", self.w / "terrain")
        far = [r.id for r in m.c.REGISTRY.regions if r.raw_dir]
        self.assertTrue(far)
        (self.w / "terrain/h/0").mkdir(parents=True)
        for i, region in enumerate(m.c.REGIONS):
            if region not in far:
                m.R.meta_path(region).write_text(json.dumps({"levels": [{"level": 0, "tiles": {f"{i}_0": [0, 1]}}]}))
                (self.w / f"terrain/h/0/{i}_0.r16").write_bytes(b"")
        with contextlib.redirect_stdout(io.StringIO()):
            self.assertEqual(len(m.level0_tiles()), len(m.c.REGIONS) - len(far))
            (self.w / "raw" / m.c.REGISTRY[far[0]].raw_dir / "dem").mkdir(parents=True)
            (self.w / "raw" / m.c.REGISTRY[far[0]].raw_dir / "dem/a.tif").write_bytes(b"")
            with self.assertRaises(FileNotFoundError, msg="fetched but not built: that is a mistake, not a region to skip"):
                m.level0_tiles()


if __name__ == "__main__":
    unittest.main(verbosity=1)
