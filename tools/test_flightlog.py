#!/usr/bin/env python3
"""Tests of tools/flightlog.py on a made-up flight log folder (run by hand: python3 tools/test_flightlog.py). Standard library only."""
import contextlib
import gzip
import io
import json
import os
import sys
import tempfile
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import flightlog  # noqa: E402

CSV = "t,ias,agl,vs\n# units: s,kt,ft,fpm\n# a blank cell is the value of the row above\n0,70,500,-500\n1,,480,\n2,68,-,-450\n5,,,\n"
EVENTS = [{"t": 0.0, "type": "start"}, {"t": 1.5, "type": "touchdown", "wheel": "LEFT_MAIN", "sink_fpm": 120, "vlat_ms": 0.1, "vlong_ms": 26.0, "slip_deg": 0.2,
           "pitch_deg": 3.0, "bank_deg": 0.0, "ias_kt": 57.1, "along_m": 120, "cross_m": -1.0, "landing": 1}, {"t": 4.0, "type": "end", "reason": "left"}]


def make(folder, stem, score, sink):
    text = "#file header.json\n{\"aircraft\":\"c172\"}\n#file csv\n%s#file events.jsonl\n%s\n" % (CSV, "\n".join(json.dumps(e) for e in EVENTS))
    with gzip.open(os.path.join(folder, stem + ".log.gz"), "wt") as f:
        f.write(text)
    d = {"stem": stem, "flight": {"date": "2026-12-08T10:00:00", "aircraft": "c172", "id": "spot_juhu"}, "outcome": {"kind": "complete", "score": score},
         "touchdown": {"sink_fpm": sink}, "extremes": {"ias_max_kt": 80.0}, "events": {"touchdown": 1}, "flags": [{"t": 1.5, "code": "x", "text": "y"}]}
    json.dump(d, open(os.path.join(folder, stem + ".summary.json"), "w"))
    open(os.path.join(folder, stem + ".summary.md"), "w").write("# Flight %s\n- score: %d\n" % (stem, score))


def run(folder, *args):
    out = io.StringIO()
    with contextlib.redirect_stdout(out):
        flightlog.main(["--dir", folder] + list(args))
    return out.getvalue()


class FlightLogTool(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.d = self.tmp.name
        make(self.d, "2026-12-08_1000_c172_spot_juhu", 900, 120)
        make(self.d, "2026-12-08_1100_a320_xwind_pune", 500, 300)
        open(os.path.join(self.d, "latest.stem"), "w").write("2026-12-08_1100_a320_xwind_pune\n")

    def tearDown(self):
        self.tmp.cleanup()

    def test_rows_fill_blank_cells_from_the_row_above(self):
        cols, units, data = flightlog.rows(CSV)
        self.assertEqual(cols, ["t", "ias", "agl", "vs"])
        self.assertEqual(units, "s,kt,ft,fpm")
        self.assertEqual([r["ias"] for r in data], [70.0, 70.0, 68.0, 68.0])
        self.assertIsNone(data[2]["agl"])  # "-" is no value
        self.assertEqual(data[3]["vs"], -450.0)

    def test_list_and_summary_latest(self):
        lines = run(self.d, "list").strip().split("\n")
        self.assertEqual(len(lines), 2)
        self.assertIn("spot_juhu\tcomplete\t900", lines[0])
        self.assertIn("score: 500", run(self.d, "summary"))
        self.assertIn("score: 900", run(self.d, "summary", "spot_juhu"))

    def test_window_selects_rows_columns_and_events(self):
        out = run(self.d, "window", "spot", "--t0", "0.5", "--t1", "2.5", "--cols", "ias,vs")
        lines = out.strip().split("\n")
        self.assertEqual(lines[0], "t\tias\tvs")
        self.assertEqual(lines[1:3], ["1\t70\t-500", "2\t68\t-450"])
        self.assertIn("# events", out)
        self.assertIn("1.5\ttouchdown\twheel=LEFT_MAIN", out)
        self.assertNotIn("\n5\t", out)

    def test_touchdowns_compare_and_cols(self):
        td = run(self.d, "touchdowns", "a320").strip().split("\n")
        self.assertEqual(td[0].split("\t")[:5], ["t", "type", "wheel", "n", "sink_fpm"])
        self.assertTrue(td[1].startswith("1.5\ttouchdown\tLEFT_MAIN\t-\t120"))
        cmp_out = run(self.d, "compare", "spot", "a320")
        self.assertIn("touchdown.sink_fpm\t120\t300", cmp_out)
        self.assertIn("outcome.score\t900\t500", cmp_out)
        self.assertIn("t,ias" if False else "t\tias", run(self.d, "cols", "spot"))

    def test_plain_files_are_read_too_and_a_bad_stem_is_an_error(self):
        open(os.path.join(self.d, "2026-12-08_1200_c172_free.csv"), "w").write(CSV)
        open(os.path.join(self.d, "2026-12-08_1200_c172_free.events.jsonl"), "w").write("\n".join(json.dumps(e) for e in EVENTS) + "\n")
        self.assertIn("1\t70", run(self.d, "window", "1200", "--t0", "0", "--t1", "9", "--cols", "ias"))
        with self.assertRaises(SystemExit):
            run(self.d, "summary", "2026-12-08")  # ambiguous
        with self.assertRaises(SystemExit):
            run(self.d, "window", "nothing", "--t0", "0", "--t1", "1")

    def test_unknown_column_names_the_columns(self):
        with self.assertRaises(SystemExit) as c:
            run(self.d, "window", "spot", "--t0", "0", "--t1", "9", "--cols", "nope")
        self.assertIn("columns are t,ias,agl,vs", str(c.exception))


if __name__ == "__main__":
    unittest.main()
