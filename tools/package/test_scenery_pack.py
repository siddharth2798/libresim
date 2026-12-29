#!/usr/bin/env python3
"""Splitting data/ into region packs (scenery_pack.py) and the check of what is on GitHub (check_draft.py), without Godot
and without a network: python3 tools/package/test_scenery_pack.py"""
import hashlib
import json
import os
import sys
import tarfile
import tempfile
import time
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import check_draft  # noqa: E402
import scenery_pack as sp  # noqa: E402

# a level-0 tile in the middle of each region (7,680 m tiles; south_m in regions.json)
TILES = {"leh": "0_222", "gujarat": "0_40", "mumbai_pune": "0_-3", "konkan_goa": "4_-48", "karnataka": "0_-70", "kerala": "0_-100"}


def make_data(d: Path, text="scenery", big=0) -> Path:
    """A small data/ with shared files, a base tile south of the starter's line, a coarse tile, and tiles in every region.
    `text` goes into the starter's files and `big` random bytes into Kerala's."""
    for sub in ["terrain/h/0", "terrain/h/3", "buildings"]:
        (d / sub).mkdir(parents=True, exist_ok=True)
    meta = {"tile_n": 2, "h_scale": 0.1, "h_offset": -100.0, "tile_size_m": 7680.0, "levels": [
        {"level": 0, "size_m": 7680, "tiles": {"0_-3": [0, 1], "0_-8": [0, 1]}}, {"level": 1, "tiles": {}}, {"level": 2, "tiles": {}},
        {"level": 3, "tiles": {"0_-13": [0, 1]}}]}
    (d / "terrain/meta.json").write_text(json.dumps(meta))
    (d / "airports.json").write_text(json.dumps([text]))
    (d / "DATA-LICENSES.txt").write_text("licences")
    (d / "terrain/h/0/0_-8.r16").write_text("base tile south of the line")
    (d / "terrain/h/3/0_-13.r16").write_text("coarse tile over Kerala")
    for region, t in TILES.items():
        (d / f"terrain/h/0/{t}.r16").write_text(text if region == "mumbai_pune" else region)
        (d / f"buildings/{t}.json").write_text(region)
    if big:
        (d / f"terrain/h/0/1_-100.r16").write_bytes(os.urandom(big))
    return d


class Pack(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory(prefix="libresim pack ")
        self.w = Path(self.tmp.name)
        self.data = make_data(self.w / "src/data")

    def tearDown(self):
        self.tmp.cleanup()

    def out(self, name):
        (self.w / name).mkdir()
        return self.w / name

    def test_every_file_is_in_exactly_one_region(self):
        s = sp.split(self.data, sp.regions())
        files = sorted(f for l in s.values() for f in l)
        self.assertEqual(files, sorted(p.relative_to(self.data).as_posix() for p in self.data.rglob("*") if p.is_file()))
        for shared in ["airports.json", "terrain/meta.json", "terrain/h/0/0_-8.r16", "terrain/h/3/0_-13.r16"]:
            self.assertIn(shared, s["mumbai_pune"])
        for region, t in TILES.items():
            self.assertIn(f"terrain/h/0/{t}.r16", s[region])
            self.assertIn(f"buildings/{t}.json", s[region])

    def test_a_box_takes_its_tiles_before_the_lines(self):
        """A box decides before any line; Agatti and Thiruvananthapuram come with Kerala, not as packs of their own."""
        self.assertEqual(sp.region_at(-134000.0, -877000.0, sp.regions()), "kerala")
        self.assertEqual(sp.region_at(200000.0, -877000.0, sp.regions()), "kerala")
        self.assertEqual(sp.region_at(386000.0, -1130000.0, sp.regions()), "kerala")
        self.assertEqual(sp.region_at(-382000.0, 507000.0, sp.regions()), "gujarat")
        self.assertEqual(sp.region_at(-60000.0, 135000.0, sp.regions()), "mumbai_pune")  # Dahanu, built with Gujarat, is Maharashtra
        self.assertEqual(sp.region_at(131000.0, -320000.0, sp.regions()), "karnataka")  # Belagavi, at Goa's latitude
        self.assertEqual(sp.region_at(467000.0, -610000.0, sp.regions()), "karnataka")  # Bengaluru, east of every box
        self.assertEqual(sp.region_at(378000.0, -156000.0, sp.regions()), "karnataka")  # Kalaburagi, at Ratnagiri's latitude
        self.assertEqual(sp.region_at(522240.0, -768000.0, sp.regions()), "karnataka")  # the far ground south-east of Bengaluru

    def test_a_new_state_wins_its_land_wherever_it_stands_in_the_list(self):
        """Until 2026-12-26 Gujarat's box reached to Jaipur and Indore and Karnataka's to Kurnool: a pack added after them got nothing."""
        for name, e, n in [("Jaipur", 240000.0, 896000.0), ("Udaipur", 51000.0, 650000.0), ("Indore", 247000.0, 442000.0), ("Delhi", 362000.0, 1093000.0),
                           ("Srinagar", 127000.0, 1689000.0), ("Hyderabad", 536000.0, -160000.0), ("Kurnool", 511000.0, -331000.0), ("Coimbatore", 398000.0, -852000.0)]:
            new = {"id": "new", "boxes": [[e - 15360.0, n - 15360.0, e + 15360.0, n + 15360.0]]}
            self.assertEqual(sp.region_at(e, n, sp.regions() + [new]), "new", name)

    def test_no_two_packs_claim_the_same_land(self):
        packs = [(r["id"], b) for r in sp.regions() for b in r.get("boxes", [])]
        for i, (a, p) in enumerate(packs):
            for b, q in packs[:i]:
                self.assertFalse(p[0] < q[2] and q[0] < p[2] and p[1] < q[3] and q[1] < p[3], f"{a} {p} and {b} {q}")

    def test_ladakh_is_an_add_on_and_never_in_the_starter(self):
        (self.data / "terrain/h/4").mkdir(parents=True)
        (self.data / "terrain/h/4/3_14.r16").write_text("coarse tile over Ladakh")
        s = sp.split(self.data, sp.regions())
        self.assertEqual(sorted(s["leh"]), sorted(["buildings/0_222.json", "terrain/h/0/0_222.r16", "terrain/h/4/3_14.r16"]))
        self.assertFalse([f for f in s["mumbai_pune"] if "_222." in f or "3_14" in f])

    def test_pack_holds_its_list_licences_and_files_and_nothing_else(self):
        out = self.out("out")
        n = sp.pack_all(self.data, out, sp.regions())
        for p in n["packs"]:
            f = out / p["files"][0]["name"]
            self.assertEqual(f.name, f"libresim-scenery-{p['region']}-{p['id']}.tar.gz")
            self.assertEqual(hashlib.sha256(f.read_bytes()).hexdigest(), p["files"][0]["sha256"])
            self.assertIn(f"/scenery-{p['region']}-{p['id']}/", p["files"][0]["url"])
            with tarfile.open(f) as t:
                names = t.getnames()
                own = json.load(t.extractfile(f"packs/{p['region']}.json"))
            self.assertEqual(names, [f"packs/{p['region']}.json", "DATA-LICENSES.txt"] + ["data/" + x for x in own["files"]])
            self.assertEqual((own["id"], own["bytes"]), (p["id"], p["bytes"]))

    def test_same_data_same_bytes_and_only_a_changed_region_gets_a_new_id(self):
        regs = sp.regions()
        a = sp.pack_all(self.data, self.out("one"), regs)
        os.utime(self.data / "airports.json", (time.time() + 999, 1000))
        self.assertEqual(a, sp.pack_all(self.data, self.out("two"), regs))
        (self.data / f"buildings/{TILES['kerala']}.json").write_text("more houses")
        b = sp.pack_all(self.data, self.out("three"), regs)
        changed = [p["region"] for p, q in zip(a["packs"], b["packs"]) if p["id"] != q["id"]]
        self.assertEqual(changed, ["kerala"])

    def test_a_licence_of_one_region_is_in_its_pack_and_changes_no_other_id(self):
        regs, out = sp.regions(), self.out("out")
        packs = {p["region"]: p for p in sp.pack_all(self.data, out, regs)["packs"]}
        for region, has in [("gujarat", True), ("kerala", True), ("mumbai_pune", True), ("karnataka", True), ("konkan_goa", False)]:
            with tarfile.open(out / packs[region]["files"][0]["name"]) as t:
                text = t.extractfile("DATA-LICENSES.txt").read().decode()
            self.assertTrue(text.startswith("licences"))
            self.assertEqual("Open Buildings v3 by Google" in text, has, region)
        bare = [{k: v for k, v in r.items() if k != "licence"} for r in regs]
        without = {p["region"]: p["id"] for p in sp.pack_all(self.data, self.out("bare"), bare)["packs"]}
        self.assertEqual({r for r in without if without[r] != packs[r]["id"]}, {"gujarat", "karnataka", "kerala", "mumbai_pune"})

    def test_big_pack_comes_in_parts(self):
        make_data(self.data, big=30000)
        out = self.out("out")
        p = next(p for p in sp.pack_all(self.data, out, sp.regions(), limit=12000)["packs"] if p["region"] == "kerala")
        self.assertEqual([f["name"][-3:] for f in p["files"]], [".aa", ".ab", ".ac"])
        whole = b"".join((out / f["name"]).read_bytes() for f in p["files"])
        (self.w / "whole.tar.gz").write_bytes(whole)
        with tarfile.open(self.w / "whole.tar.gz") as t:
            self.assertIn(f"data/terrain/h/0/1_-100.r16", t.getnames())

    def test_empty_region_stops_the_build(self):
        (self.data / f"terrain/h/0/{TILES['karnataka']}.r16").unlink()
        (self.data / f"buildings/{TILES['karnataka']}.json").unlink()
        with self.assertRaises(SystemExit):
            sp.pack_all(self.data, self.out("out"), sp.regions())

    def test_check_finds_a_region_that_is_not_complete_on_github(self):
        packs = sp.pack_all(self.data, self.out("out"), sp.regions())["packs"]

        def assets(fs):
            return {"assets": [{"name": f["name"], "size": f["size"], "digest": "sha256:" + f["sha256"]} for f in fs]}
        up = {check_draft.tag(p): assets(p["files"]) for p in packs}
        update = {"payload": json.dumps({"version": "1.0.0", "packages": {}, "scenery": {"packs": packs}})}
        self.assertEqual(check_draft.problems(update, "1.0.0", assets([]), up), [])
        up[check_draft.tag(packs[3])]["assets"][0]["digest"] = "sha256:0"
        self.assertEqual(len(check_draft.problems(update, "1.0.0", assets([]), up)), 1)
        del up[check_draft.tag(packs[1])]
        self.assertEqual(len(check_draft.problems(update, "1.0.0", assets([]), up)), 2)


if __name__ == "__main__":
    unittest.main(verbosity=1)
