"""Region definitions are data (tools/regions/*.json, loaded by tools/region_defs.py).
Run: tools/.venv/bin/python tools/test_regions.py   (needs GDAL + shapely, no data/ files).

1. GOLDEN: values captured from the hard-coded constants before they moved into json (common.py
   COAST / CORRIDOR_* / BBOX / X_MIN.., region_tiles, osm_regions.in_regions / region_of). The
   loaded values must reproduce them exactly: tile lists (count + hash) at levels 0-2, polygon
   bounds and area, point queries on a lon/lat sweep.
2. A region file edit changes the result (so the numbers really come from data).
3. A throw-away third region in a temp dir works everywhere and nothing assumes two regions.
`--capture` prints the snapshot (how GOLDEN was made, on the old code)."""
import hashlib
import json
import sys
import tempfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import common as c  # noqa: E402
import osm_regions as R  # noqa: E402

POINTS = {"kochi": (76.2673, 9.9312), "mumbai": (72.8679, 19.0887), "pune": (73.9197, 18.5821),
          "goa": (73.83, 15.38), "kolhapur": (74.24, 16.70), "open_sea": (71.0, 17.0),
          "sea_in_corridor": (73.05, 17.0), "bengaluru": (77.59, 12.97), "delhi": (77.1, 28.6),
          "north_edge": (73.4, 19.31), "grid_corner": (72.75, 18.30)}
PADS = (0.0, 0.1, 1.0)


def h(obj):
    return hashlib.sha256(repr(obj).encode()).hexdigest()[:16]


def snapshot():
    s = {"regions": list(c.REGIONS), "bbox": list(c.BBOX), "xy": [c.X_MIN, c.X_MAX, c.Y_MIN, c.Y_MAX],
         "coast": h(c.COAST), "n_coast": len(c.COAST),
         "corridor": [c.CORRIDOR_SEA_DEG, c.CORRIDOR_LAND_DEG, c.CORRIDOR_IMG_RES, c.CORRIDOR_IMG_LEVEL]}
    for r in c.REGIONS:
        for lv in range(3):
            t = c.region_tiles(r, lv)
            s[f"tiles_{r}_{lv}"] = [len(t), h(t), t[0], t[-1]]
    ll, w = c.corridor_lonlat(), c.corridor_world()
    s["ll_bounds"], s["ll_area"] = list(ll.bounds), ll.area
    s["w_bounds"], s["w_area"], s["w_n"] = list(w.bounds), w.area, len(w.exterior.coords)
    s["grid_tiles"] = [len(R.grid_tiles()), h(sorted(R.grid_tiles()))]
    s["corridor_tiles"] = [len(R.corridor_tiles()), h(sorted(R.corridor_tiles()))]
    for name, (lon, lat) in POINTS.items():
        s[f"pt_{name}"] = [[R.in_regions(lon, lat, p), R.in_corridor(lon, lat, p), c.in_bbox(lon, lat, p)]
                           for p in PADS] + [R.region_of(lon, lat)]
    sweep = [(lo / 4, la / 4) for lo in range(4 * 70, 4 * 79) for la in range(4 * 8, 4 * 21)]
    for p in PADS:
        s[f"sweep_{p}"] = h([R.in_regions(lo, la, p) for lo, la in sweep])
    s["sweep_of"] = h([R.region_of(lo, la) for lo, la in sweep])
    return s


GOLDEN_FILE = Path(__file__).parent / "test_regions_golden.json"  # `--capture` output of the old code


def check(name, ok, detail=""):
    if not ok:
        raise AssertionError(f"{name} {detail}")
    print(f"ok  {name}")


def same(a, b):
    """Golden comparison: floats within 1e-9 (relative; the last digits of a projected coordinate differ between
    GDAL / PROJ builds: a Mac and a GitHub runner gave -38515.050770463386 and -38515.05077046346), everything
    else (ints, hashes, strings, bools) exactly."""
    if isinstance(a, float) or isinstance(b, float):
        ok = isinstance(a, (int, float)) and isinstance(b, (int, float)) and not isinstance(a, bool) and not isinstance(b, bool)
        return ok and abs(a - b) <= 1e-9 * max(1.0, abs(a), abs(b))
    if isinstance(a, list) and isinstance(b, list):
        return len(a) == len(b) and all(same(x, y) for x, y in zip(a, b))
    return a == b


def test_same_tolerates_only_float_noise():
    check("float noise is the same", same([-38515.050770463386], [-38515.05077046346]) and same(1.0, 1.0 + 1e-13))
    check("a real difference is not", not same(1.0, 1.001) and not same([1.0, 2.0], [1.0, 2.001]))
    check("ints, hashes and lengths stay exact", not same(1, 2) and not same("ab12", "ab13") and not same([1.0], [1.0, 2.0]))
    check("a bool is not a number", not same(True, 1.0))


def test_golden():
    snap = json.loads(json.dumps(snapshot()))
    golden = json.loads(GOLDEN_FILE.read_text())
    for k, v in golden.items():
        check(f"golden {k}", same(snap[k], v), f"\n  got  {snap[k]}\n  want {v}")
    check("golden covers every key", set(golden) == set(snap))


def test_loaded_values():
    """Values with no golden hash above: what the old code hard-coded elsewhere (04/05/10/14/building_density)."""
    import region_defs
    reg = region_defs.default()
    mp, kk = reg["mumbai_pune"], reg["konkan_kerala"]
    check("kinds/order", [(r.id, r.kind, r.order) for r in reg.regions] == [
        ("mumbai_pune", "grid", 0), ("konkan_kerala", "corridor", 1), ("leh", "grid", 2),
        ("gujarat", "zones", 3), ("kerala_south", "zones", 4), ("karnataka_inland", "zones", 5)])
    check("dem 30 m", mp.dem_res_m == kk.dem_res_m == c.DEM_RES == 30.0)
    check("imagery", (mp.img_source, mp.img_res_m, mp.img_level) == ("imagery/s2.tif", 10.0, 0)
          and (kk.img_source, kk.img_res_m, kk.img_level) == ("imagery/corridor/s2_corridor.vrt", 20.0, 1))
    check("terrain meta files", (mp.terrain_meta, kk.terrain_meta) == ("meta.json", "meta_konkan_kerala.json"))
    from building import styles as BS  # the building look moved from the region file to its style card (B5)
    check("roof pitch", (BS.style_for("mumbai_pune", 0.0).pitch_prob,
                         BS.style_for("konkan_kerala", -300000.0).pitch_prob) == (0.18, 0.8))
    check("density", mp.density is None and kk.density == {
        "zone_airport_m": 8000.0, "zone_city_m": 6000.0, "zone_town_m": 3000.0, "small_m2": 60.0, "thin_every": 4,
        "airport_types": ["small_airport", "medium_airport", "large_airport"]})
    check("icao prefixes", reg.icao_prefixes() == ("VA", "VO", "VI"))  # VI: Leh (VILH), the Ladakh add-on
    check("airport region tag", R.BASE_REGION == "mumbai_pune" and reg.fallback.id == "konkan_kerala")
    check("owners", R.tile_region(0, 0) == "mumbai_pune" and R.tile_region(55, -126) == "konkan_kerala")
    check("tile_region = old GRID test (10_buildings, building_density)",
          all(R.tile_region(*t) == "mumbai_pune" for t in c.region_tiles("mumbai_pune", 0))
          and all(R.tile_region(*t) == "leh" for t in c.region_tiles("leh", 0))
          and R.grid_tiles() == set(c.region_tiles("mumbai_pune", 0)) | set(c.region_tiles("leh", 0))
          and all(R.tile_region(*t) == "konkan_kerala" for t in R.corridor_tiles()))
    import building_density
    check("thinned regions", [r.id for r in building_density.thinned_regions()] == [
        "konkan_kerala", "gujarat", "kerala_south", "karnataka_inland"])


def test_zones():
    """A "zones" region is circles round airports: inside one is the region, between two is not, tiles never overlap
    an earlier region's."""
    import region_defs
    reg = region_defs.default()
    for rid, inside, between in (("gujarat", ((72.63, 23.07), (72.74, 21.11), (69.67, 23.29)), (71.6, 23.6)),
                                 ("kerala_south", ((76.92, 8.48), (72.18, 10.82)), (74.5, 9.6)),
                                 ("karnataka_inland", ((77.71, 13.20), (76.66, 12.23), (75.08, 15.36), (76.96, 17.31)), (76.4, 14.2))):
        check(f"{rid}: its airports are inside", all(reg[rid].contains(*p) and reg.region_of(*p) == rid for p in inside))
        check(f"{rid}: the land or sea between them is not", not reg[rid].contains(*between))
        check(f"{rid}: a pad widens the circles", reg[rid].contains(*between, pad=2.0))
        tiles = set(c.region_tiles(rid, 0))
        earlier = set().union(*(c.region_tiles(r.id, 0) for r in reg.before(reg[rid])))
        check(f"{rid}: no tile of an earlier region", tiles and not tiles & earlier)
        check(f"{rid}: has its own raw folder and coarse ring", bool(reg[rid].raw_dir and reg[rid].outer))
    west = reg["gujarat"].lonlat_polygon().bounds
    ring = region_defs._circles([(72.0, 23.0, 110.8)]).bounds
    check("a circle is round on the ground, not in degrees", abs(ring[3] - 24.0) < 1e-6 and abs(ring[2] - 72.0 - 1.0863604) < 1e-6)
    check("the union spans every circle", west[0] < 69.0 and west[3] > 23.3)


def write_dir(tmp, edits=None, extra=()):
    """Copy the committed region files to tmp (optionally edited per id), add extra region dicts."""
    import shutil
    import region_defs
    for f in region_defs.REGION_DIR.glob("*.json"):
        shutil.copy(f, tmp / f.name)
    for rid, fn in (edits or {}).items():
        d = json.loads((tmp / f"{rid}.json").read_text())
        fn(d)
        (tmp / f"{rid}.json").write_text(json.dumps(d))
    for d in extra:
        (tmp / f"{d['id']}.json").write_text(json.dumps(d))
    return tmp


def common_fields(rid, order, **kw):
    d = {"id": rid, "label": rid, "order": order, "dem": {"source": "x", "res_m": 30.0},
         "imagery": {"source": f"imagery/{rid}/s2.vrt", "res_m": 20.0, "level": 1},
         "airports": {"icao_prefixes": ["EG"]}, "buildings": {}}
    d.update(kw)
    return d


# orders far above the real regions', so a new region does not collide with them
THROWAWAY = [common_fields("test_gulf", 90, kind="corridor", sea_deg=0.3, land_deg=0.8,
                           coast=[[82.60, 22.30], [82.50, 21.00], [82.70, 20.20]]),  # where no real region is
             common_fields("test_chennai", 91, kind="grid", bbox=[79.5, 13.0, 80.2, 13.5],
                           tiles={"x": [88, 95], "y": [-82, -78]})]


def test_edit_changes_result():
    import region_defs
    with tempfile.TemporaryDirectory() as t:
        base = region_defs.load(write_dir(Path(t)))
        check("copy of the committed files = committed values",
              c.region_tiles("konkan_kerala", 1, base) == c.region_tiles("konkan_kerala", 1))
    with tempfile.TemporaryDirectory() as t:
        wide = region_defs.load(write_dir(Path(t), {"konkan_kerala": lambda d: d.update(land_deg=2.5)}))
        check("land_deg edit adds tiles", len(c.region_tiles("konkan_kerala", 1, wide)) > len(c.region_tiles("konkan_kerala", 1)))
        check("land_deg edit moves the polygon", wide["konkan_kerala"].lonlat_polygon().bounds[2] > 77.29)
        check("a region file edit moves in_regions", wide.contains(77.4, 12.0) and not c.REGISTRY.contains(77.4, 12.0))


def test_third_region():
    """A throw-away third (and fourth) region, nothing committed: every API handles it, nothing assumes two."""
    import region_defs
    with tempfile.TemporaryDirectory() as t:
        reg = region_defs.load(write_dir(Path(t), extra=THROWAWAY))
        real = ("mumbai_pune", "konkan_kerala", "leh", "gujarat", "kerala_south", "karnataka_inland")
        check("the new regions come last, in order", reg.ids == real + ("test_gulf", "test_chennai"))
        for lv in range(3):  # earlier regions are untouched by later ones
            for rid in c.REGIONS:
                check(f"{rid} L{lv} unchanged", c.region_tiles(rid, lv, reg) == c.region_tiles(rid, lv))
        owner = {}
        for rid in reg.ids:
            tiles = c.region_tiles(rid, 0, reg)
            check(f"{rid} L0 has tiles", len(tiles) > 0, str(len(tiles)))
            check(f"{rid} L0 disjoint from earlier regions", not (set(tiles) & set(owner)))
            owner.update({tl: rid for tl in tiles})
        check("test_chennai tile rectangle", c.region_tiles("test_chennai", 0, reg) == sorted(
            (x, y) for x in range(88, 95) for y in range(-82, -78)))
        check("test_chennai at L1 is the covering rectangle", c.region_tiles("test_chennai", 1, reg)[0] == (44, -41))
        poly = c.corridor_lonlat("test_gulf", reg)
        check("test_gulf polygon", abs(poly.bounds[0] - 82.2) < 1e-9 and abs(poly.bounds[3] - 22.3) < 1e-9)
        check("corridor_lonlat() unions every corridor", c.corridor_lonlat(regions=reg).area > poly.area + c.corridor_lonlat().area - 1e-9)
        check("in_regions: gulf, chennai, old regions", reg.contains(82.6, 21.5) and reg.contains(79.8, 13.2)
              and reg.contains(76.27, 9.93) and reg.contains(72.87, 19.09) and not reg.contains(80.0, 25.0))
        check("region_of picks the covering region", [reg.region_of(*p) for p in
              ((72.87, 19.09), (76.27, 9.93), (82.6, 21.5), (79.8, 13.2))] ==
              ["mumbai_pune", "konkan_kerala", "test_gulf", "test_chennai"])
        check("region_of outside everything = fallback (first corridor)", reg.region_of(0.0, 0.0) == "konkan_kerala")
        check("icao prefixes union", reg.icao_prefixes() == ("VA", "VO", "VI", "EG"))
        check("only test_gulf is a new corridor", [r.id for r in reg.corridors] == ["konkan_kerala", "test_gulf"])
        check("default registry untouched", c.REGISTRY.ids == real)


def test_validation():
    import region_defs
    bad = [common_fields("x_bad_kind", 90, kind="blob"),
           common_fields("x_no_coast", 90, kind="corridor", sea_deg=0.1, land_deg=0.1),
           {k: v for k, v in common_fields("x_no_dem", 90, kind="grid", bbox=[0, 0, 1, 1], tiles={"x": [0, 1], "y": [0, 1]}).items() if k != "dem"}]
    for d in bad:
        with tempfile.TemporaryDirectory() as t:
            try:
                region_defs.load(write_dir(Path(t), extra=[d]))
            except ValueError as e:
                check(f"{d['id']} rejected", True, str(e))
            else:
                check(f"{d['id']} rejected", False)
    with tempfile.TemporaryDirectory() as t:
        write_dir(Path(t))
        (Path(t) / "wrong_name.json").write_text(json.dumps(common_fields("other", 92, kind="grid", bbox=[0, 0, 1, 1], tiles={"x": [0, 1], "y": [0, 1]})))
        try:
            region_defs.load(Path(t))
        except ValueError as e:
            check("id must equal the file name", "file name" in str(e))
        else:
            check("id must equal the file name", False)


def main():
    if "--capture" in sys.argv:
        print("{\n" + ",\n".join(f"{json.dumps(k)}: {json.dumps(v)}" for k, v in snapshot().items()) + "\n}")
        return
    test_same_tolerates_only_float_noise()
    test_golden()
    test_loaded_values()
    test_zones()
    test_edit_changes_result()
    test_third_region()
    test_validation()
    print("all region tests passed")


if __name__ == "__main__":
    main()