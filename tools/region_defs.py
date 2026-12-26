"""Region definitions as data: one json per region in tools/regions/, loaded once.

A region is a "grid" (a lon/lat bbox plus a rectangle of level-0 tiles), a "corridor" (a coast polyline widened by
sea_deg to the west and land_deg to the east) or "zones" (circles round airports and sights, with only the coarse
ring between them: gujarat). Regions are ordered by
their "order" field; a tile or point belongs to the first region that covers it, so a later
region never re-builds an earlier one's tiles. The pipeline tools take every number from here
(through common.py, which re-exports the old constants).

Keys of a region file (docs/USAGE.md "Adding a region"):
  id, label, order, kind                 name (= file name), display name, sort key, grid | corridor | zones
  grid:     bbox [lon0, lat0, lon1, lat1], tiles {"x": [tx0, tx1), "y": [ty0, ty1)} level-0 tile range
  corridor: coast [[lon, lat], ...] north to south, sea_deg, land_deg
  zones:    zones [[lon, lat, radius_km, "what"], ...]
  dem       {source, res_m}              must equal the world tile resolution (common.DEM_RES)
  imagery   {source, res_m, level}       source relative to data/raw; level = first level with imagery
  terrain_meta                           file under data/processed/terrain (default meta_<id>.json)
  airports  {icao_prefixes: [..]}        airport idents the ILS builder serves
  buildings {density}                    density (optional): zone_airport_m, zone_city_m, zone_town_m,
                                         small_m2, thin_every, airport_types; absent = never thinned.
                                         The region's building look (roofs, palette, towers) is its style
                                         card in tools/ref/building_styles.json (building/styles.py).
Optional, for a region far from the others (leh):
  raw_dir   folder under data/raw holding the region's own dem/ (GLO-30) and dem90/ (GLO-90), so its
            downloads are not inputs of the base steps in run.sh
  outer     {level, tiles {"x", "y"}, levels [..], imagery, res_m}: the region's own coarse ring, the
            level-`level` tile range, built at `levels` (39_region_outer.py) from GLO-90 and 80 m imagery
  open_buildings  {min_confidence, zones}: zones regions only; Google Open Buildings outlines fill what OSM lacks
            in the named circles (43_open_buildings.py fetches, open_buildings.py merges)
  osm       an OSM extract (relative to data/raw) read beside the Geofabrik ones (osm_regions.PBFS)
  extracts  ["northern-zone", ..]: Geofabrik extracts of India it needs besides the western and southern zone
            (39_fetch_region.py <region> osm fetches them; add each file to run.sh where leh.osm.pbf stands)
No import of common here (common imports this)."""
import json
import math
from dataclasses import dataclass, field
from pathlib import Path

REGION_DIR = Path(__file__).resolve().parent / "regions"
KINDS = ("grid", "corridor", "zones")
_COMMON = ("id", "label", "order", "kind", "dem", "imagery", "airports", "buildings")
_NEEDS = {"grid": ("bbox", "tiles"), "corridor": ("coast", "sea_deg", "land_deg"),
          "zones": ("zones",)}
_DENSITY = ("zone_airport_m", "zone_city_m", "zone_town_m", "small_m2", "thin_every", "airport_types")


@dataclass(frozen=True, eq=False)
class Region:
    id: str
    label: str
    order: int
    kind: str
    dem_source: str
    dem_res_m: float
    img_source: str
    img_res_m: float
    img_level: int
    terrain_meta: str
    icao_prefixes: tuple
    density: dict | None
    bbox: tuple | None = None
    tiles_x: tuple | None = None
    tiles_y: tuple | None = None
    coast: tuple = ()
    sea_deg: float = 0.0
    land_deg: float = 0.0
    zones: tuple = ()
    zone_names: tuple = ()
    open_buildings: dict | None = None
    raw_dir: str = ""
    outer: dict | None = None
    osm: str = ""
    extracts: tuple = ()
    _cache: dict = field(default_factory=dict, repr=False)

    def lonlat_polygon(self):
        """Outline in lon/lat, prepared: a corridor's Polygon or the union of a region's zones; None for a grid."""
        if self.kind == "grid":
            return None
        if "poly" not in self._cache:
            import shapely
            from shapely.geometry import Polygon
            if self.kind == "zones":
                self._cache["poly"] = _circles(self.zones)
                return self._cache["poly"]
            west = [(lon - self.sea_deg, lat) for lon, lat in self.coast]
            east = [(lon + self.land_deg, lat) for lon, lat in self.coast]
            poly = Polygon(west + east[::-1])
            shapely.prepare(poly)
            self._cache["poly"] = poly
        return self._cache["poly"]

    def _buffer(self, pad):
        key = ("buf", pad)
        if key not in self._cache:
            import shapely
            g = self.lonlat_polygon().buffer(pad)
            shapely.prepare(g)
            self._cache[key] = g
        return self._cache[key]

    def bounds(self):
        """(lon0, lat0, lon1, lat1) round the whole region."""
        return tuple(self.bbox) if self.kind == "grid" else self.lonlat_polygon().bounds

    def contains(self, lon, lat, pad=0.0):
        """Inside the bbox / corridor polygon, both padded by pad degrees."""
        if self.kind == "grid":
            b = self.bbox
            return b[0] - pad <= lon <= b[2] + pad and b[1] - pad <= lat <= b[3] + pad
        import shapely
        if pad:
            return bool(shapely.contains_xy(self._buffer(pad), lon, lat))
        poly = self.lonlat_polygon()
        if "bounds" not in self._cache:
            self._cache["bounds"] = poly.bounds
        bd = self._cache["bounds"]
        return bd[0] <= lon <= bd[2] and bd[1] <= lat <= bd[3] and bool(shapely.contains_xy(poly, lon, lat))


def _circles(zones):
    """Union of the zones' circles (km on the ground, so ellipses in degrees), prepared."""
    import shapely
    from shapely.geometry import Polygon
    from shapely.ops import unary_union
    rings = []
    for lon, lat, km in zones:
        ry = km / 110.8
        rx = ry / math.cos(math.radians(lat))
        rings.append(Polygon([(lon + rx * math.cos(t * math.pi / 32), lat + ry * math.sin(t * math.pi / 32)) for t in range(64)]))
    out = unary_union(rings)
    shapely.prepare(out)
    return out


class Registry:
    """Regions in order. Cheap lookups; tile sets are cached by common.region_tiles."""

    def __init__(self, regions):
        self.regions = tuple(sorted(regions, key=lambda r: (r.order, r.id)))
        self.by_id = {r.id: r for r in self.regions}
        if len(self.by_id) != len(self.regions):
            raise ValueError("duplicate region id")
        self.tiles = {}

    def __getitem__(self, rid):
        return self.by_id[rid]

    @property
    def ids(self):
        return tuple(r.id for r in self.regions)

    @property
    def first_grid(self):
        return next((r for r in self.regions if r.kind == "grid"), None)

    @property
    def corridors(self):
        return tuple(r for r in self.regions if r.kind == "corridor")

    @property
    def fallback(self):
        """Region for a point or tile no region covers (legacy: everything outside the grid belonged
        to the corridor): the first corridor, else the first region."""
        return (self.corridors or self.regions)[0]

    def contains(self, lon, lat, pad=0.0):
        """True inside any region (bbox or corridor polygon, padded by pad degrees)."""
        return any(r.contains(lon, lat, pad) for r in self.regions)

    def region_of(self, lon, lat):
        """Id of the first region covering the point, else the fallback region's id."""
        for r in self.regions:
            if r.contains(lon, lat):
                return r.id
        return self.fallback.id

    def before(self, region):
        return tuple(r for r in self.regions if (r.order, r.id) < (region.order, region.id))

    def icao_prefixes(self):
        out = []
        for r in self.regions:
            out += [p for p in r.icao_prefixes if p not in out]
        return tuple(out)


def _region(d, where):
    kind = d.get("kind")
    if kind not in KINDS:
        raise ValueError(f"{where}: kind must be one of {KINDS}")
    for k in _COMMON + _NEEDS[kind]:
        if k not in d:
            raise ValueError(f"{where}: missing key {k!r}")
    dens = d["buildings"].get("density")
    if dens is not None and any(k not in dens for k in _DENSITY):
        raise ValueError(f"{where}: buildings.density needs {_DENSITY}")
    kw = {}
    if kind == "grid":
        kw = {"bbox": tuple(float(v) for v in d["bbox"]),
              "tiles_x": tuple(int(v) for v in d["tiles"]["x"]), "tiles_y": tuple(int(v) for v in d["tiles"]["y"])}
    elif kind == "zones":
        kw = {"zones": tuple((float(z[0]), float(z[1]), float(z[2])) for z in d["zones"]),
              "zone_names": tuple(str(z[3]) for z in d["zones"]), "open_buildings": d.get("open_buildings")}
        unknown = set((kw["open_buildings"] or {}).get("zones", ())) - set(kw["zone_names"])
        if unknown:
            raise ValueError(f"{where}: open_buildings names no such zone: {sorted(unknown)}")
    else:
        kw = {"coast": tuple((float(a), float(b)) for a, b in d["coast"]),
              "sea_deg": float(d["sea_deg"]), "land_deg": float(d["land_deg"])}
    im = d["imagery"]
    return Region(id=d["id"], label=d["label"], order=int(d["order"]), kind=kind,
                  dem_source=d["dem"]["source"], dem_res_m=float(d["dem"]["res_m"]),
                  img_source=im["source"], img_res_m=float(im["res_m"]), img_level=int(im["level"]),
                  terrain_meta=d.get("terrain_meta") or f"meta_{d['id']}.json",
                  icao_prefixes=tuple(d["airports"]["icao_prefixes"]),
                  density=dens, raw_dir=d.get("raw_dir", ""), outer=d.get("outer"), osm=d.get("osm", ""), extracts=tuple(d.get("extracts", ())), **kw)


def load(source=REGION_DIR):
    """Registry from a folder of *.json (file name = id) or a list of json files."""
    files = sorted(Path(source).glob("*.json")) if Path(source).is_dir() else [Path(p) for p in source]
    regions = []
    for f in files:
        r = _region(json.loads(f.read_text()), f.name)
        if f.stem != r.id:
            raise ValueError(f"{f.name}: id {r.id!r} must equal the file name")
        regions.append(r)
    if not regions:
        raise ValueError(f"no region files in {source}")
    return Registry(regions)


_DEFAULT = None


def default():
    """The committed regions (tools/regions/), parsed once per process."""
    global _DEFAULT
    if _DEFAULT is None:
        _DEFAULT = load()
    return _DEFAULT
