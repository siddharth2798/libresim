"""Every aerodrome the sim builds has a complete sheet against the rules for Indian airports (tools/airport_rules.py,
docs/knowledge/airports/india_all_aerodromes.md), and the rules and the AIP extract hold together. Needs no data/.
Run: tools/.venv/bin/python tools/test_airport_rules.py"""
import copy
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import aip_india as ai  # noqa: E402
import airport_rules as ar  # noqa: E402

RL, FACTS, SHEETS = ar.rules(), ar.facts(), ar.sheets()


def built(ident, ends, length, width):
    return {"airport": ident, "ends": [{"ident": e} for e in ends], "length": length, "width": width}


def test_every_sheet_is_complete():
    for ident, s in SHEETS.items():
        assert not ar.sheet_problems(ident, s, FACTS.get(ident), RL), ar.sheet_problems(ident, s, FACTS.get(ident), RL)


def test_every_aip_aerodrome_of_the_sim_has_a_sheet():
    """An airport added to aerodromes_aip.json (the build's AIP facts) without a sheet fails here, in CI too."""
    missing = [i for i in ar.read("aerodromes_aip.json")["aerodromes"] if i not in SHEETS]
    assert not missing, f"add {missing} to tools/ref/airport_sheets.json: india_all_aerodromes.md section 11"


def test_faulty_sheets_are_caught():
    good = SHEETS["VOML"]
    for change in (lambda s: s["topics"].pop("boundary"), lambda s: s["topics"].update(rff=["done", "x"]),
                   lambda s: s["topics"].update(rff=["built", " "]), lambda s: s.update(official=[]),
                   lambda s: s.update({"class": "unlicensed"}), lambda s: s["topics"].update(colour=["built", "x"])):
        s = copy.deepcopy(good)
        change(s)
        assert ar.sheet_problems("VOML", s, FACTS["VOML"], RL)


def test_audit():
    ok = built("VAKP", ("07", "25"), 1782.0, 45.0)
    assert ar.audit([ok], SHEETS, FACTS, RL) == ([], [])
    assert "no sheet" in ar.audit([built("VOTV", ("14", "32"), 3400.0, 45.0)], SHEETS, FACTS, RL)[0][0]
    assert "wide" in ar.audit([dict(ok, width=30.0)], SHEETS, FACTS, RL)[0][0]
    assert "long" in ar.audit([dict(ok, length=1500.0)], SHEETS, FACTS, RL)[0][0]
    assert "not among" in ar.audit([ok, built("VAKP", ("01", "19"), 900.0, 45.0)], SHEETS, FACTS, RL)[0][0]
    # stopways may be drawn with the runway (Pune: 2540 m and 517 m of stopways)
    assert ar.audit([built("VAPO", ("28", "10"), 2873.0, 46.0)], SHEETS, FACTS, RL) == ([], [])
    bad, known = ar.audit([built("VA1M", ("28", "10"), 1274.0, 45.0)], SHEETS, FACTS, RL)
    assert not bad and len(known) == 1, "Karad's width is a recorded difference"
    bad, known = ar.audit([built("VA1M", ("28", "10"), 1274.0, 30.0)], SHEETS, FACTS, RL)
    assert len(bad) == 1 and "remove it" in bad[0], "a difference that is gone must leave the sheet"


def test_classes():
    for i, want in {"VABB": "licensed", "VAPO": "defence", "VILH": "defence", "VOPN": "published", "VEUK": "licensed"}.items():
        assert ar.classify(i, FACTS[i]) == want, i
    assert ar.classify("IN-0404", None, "small_airport") == "unlicensed"
    assert ar.classify("IN-0004", None, "heliport") == "heliport"
    assert {ar.classify(i, a) for i, a in FACTS.items()} == {"licensed", "defence", "published"}


def test_rules_quote_the_law():
    b = RL["classes"]["licensed"]["boundary"]
    assert (b["wall_m"], b["top_m"]) == (2.438, 0.457), "Aircraft (Security) Rules 2023, r 17: 8 ft and 1.5 ft"
    assert sorted(map(int, RL["rff"]["categories"])) == list(range(1, 11))
    assert all(len(v) == len(RL["rff"]["keys"]) for v in RL["rff"]["categories"].values())
    for a in FACTS.values():
        assert a.get("no_ad2") or 1 <= a["rff"] <= 10


def test_heights():
    side, out = ar.heights(2500.0)
    assert abs(side[150] - 10.0 / 7.0) < 1e-6 and abs(side[400] - 260.0 / 7.0) < 1e-6 and abs(out[3000] - 58.8) < 1e-6
    assert ar.heights(900.0)[0][300] is None, "above 45 m the transitional surface ends"


def test_extract():
    assert len(FACTS) >= 130 and all(a.get("no_ad2") or (a["arp"] and a["elev_ft"] is not None and a["runways"]) for a in FACTS.values())
    page = ("<p>AD 2.12</p><td>see AD 2.23</td><p>AD 2.13</p><p>AD 2.23</p>DGCA India has granted exemption for the following: "
            "(i) Fence within the strip of RWY 27. (ii) Hangar. <p>AD 2.24</p>")
    page = page.replace("see AD 2.23", "REFER AD 2.23")
    got = ai.exemptions(page)
    assert len(got) == 1 and "(ii) Hangar" in got[0], "a cross-reference is not the heading, and a list stays whole"
    assert any("Security fence" in x for x in FACTS["VABB"]["exemptions"])


if __name__ == "__main__":
    for name, fn in list(globals().items()):
        if name.startswith("test_"):
            fn()
            print("ok", name)
