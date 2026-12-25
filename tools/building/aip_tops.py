"""The real obstacles of the AIP (AD 2.10, tools/ref/obstacles_aip.json, written by tools/aip_obstacles.py) in the
building tiles of step 10 (FINDINGS_visual.md V11). The AIP gives a position and a top elevation, nothing else, so:

Buildings: the footprint that holds the point (the smallest one) takes the published roof elevation, up or down; else the
  nearest one within `tol` (8 m; 20 m where the AIP gives whole seconds) and of at least NEAR_AREA is only raised. Only
  class-rule heights change: a researched landmark or terminal, a building drawn as its building:part volumes and an OSM
  height or levels tag stay, but for a tag OVER_TAG m or more below the published roof inside its own outline. A published height is real, so the approach-surface cap (building/ols.py) does not apply.
  When the remark gives no roof for a building whose top is a mast or rod, the roof is ROD m lower (estimated).
  No footprint near and BLOCK_MIN m or more above the sim ground: a plain block; its plan is estimated (12 to 24 m
  square, narrower than the gap to the next building).
Chimneys and water tanks raise an untagged OSM one within OSM_NEAR m, else they are drawn with the default widths.
Masts, antennas, pylons and poles, and the masts and rods on roofs (from the drawn roof up): building/mast_mesh.py.
Heights stand on the sim's DEM: a top less than THIN_MIN above it (BLOCK_MIN for buildings), or a pole that comes out
  over 20 m high, is a DEM difference and is not drawn. Nothing new stands within CLEAR m of a runway, a taxiway or a stand.
"""
import json
import math
from dataclasses import dataclass, field

import numpy as np

from building import classes as bc
from building import footprints as bf
from building import mast_mesh as mm
from building import structure_tags as ST
from building import tags as BT

TOL, TOL_COARSE, NEAR_AREA = 8.0, 20.0, 60.0
ROD, BLOCK_MIN, THIN_MIN, LIT_MIN, ROOF_MIN = 3.0, 10.0, 10.0, 5.0, 3.0
MAX_H = {"pole": 20.0, "pylon": 130.0, "mast": 200.0, "stack": 300.0, "tank": 60.0, "building": 320.0}
CLEAR, OSM_NEAR, SAME, OVER_TAG = 30.0, 40.0, 3.0, 10.0
MARGIN = 60.0  # points this far outside a tile still set the height of a footprint filed under it
LOW = ("house", "shed", "informal")  # classes that cannot be as tall as APARTMENT_H
APARTMENT_H, TOWER_H = 13.0, 45.0
_CACHE = {}


@dataclass
class Ob:
    x: float
    y: float
    top: float
    kind: str
    body: float | None
    rod: bool
    lit: int
    marked: bool
    tol: float
    icao: str

    def roof(self):
        """Published (or, below a rod, estimated) roof elevation of a building."""
        return self.body if self.body is not None else self.top - (ROD if self.rod else 0.0)


@dataclass
class Plan:
    """What the AIP changes in one tile."""
    obs: list = field(default_factory=list)     # Ob inside the tile
    holds: dict = field(default_factory=dict)   # item index -> roof elevation of the AIP points inside its footprint
    near: dict = field(default_factory=dict)    # item index -> roof elevation of points within tol of it (raise only)
    blocks: list = field(default_factory=list)  # Fp of the missing buildings (appended to the items by the caller)
    clear: object = None                        # Clear: runways, taxiways, stands

    def apply(self, k, cls, h, base):
        """(class, height) of class-rule item k on ground base; its own (cls, h) when the AIP says nothing."""
        new = h
        if k in self.holds:
            new = max(self.holds[k] - base, 2.5)
        if k in self.near:
            new = max(new, self.near[k] - base)
        new = min(new, bc.MAX_TAGGED_H)
        if new >= APARTMENT_H and bc.CLASS_NAMES[cls] in LOW:
            cls = bc.CLS["tower" if new >= TOWER_H else "apartment"]
        return cls, new

    def beats(self, k, top):
        """True when a point inside item k is published OVER_TAG m or more above its tagged top elevation: OSM's levels
        are then wrong or older than the building (a tower on a tagged podium)."""
        return self.holds.get(k, -1e9) >= top + OVER_TAG


def load(path, fwd=None):
    """[Ob] of every aerodrome in the extract at path ([] when absent); fwd(lon, lat) -> world metres."""
    if not path.exists():
        return []
    if fwd is None:
        import common as c
        fwd = c.transformer()
    out = []
    for icao, a in json.loads(path.read_text())["aerodromes"].items():
        tol = TOL_COARSE if a["res_s"] >= 1.0 else TOL
        for lat, lon, top, kind, body, rod, lit, marked in a["rows"]:
            x, y = fwd(lon, lat)
            out.append(Ob(float(x), float(y), top, kind, body, bool(rod), lit, bool(marked), tol, icao))
    return out


class Clear:
    """Where nothing new may stand: within CLEAR m of a runway or taxiway edge or a stand."""

    def __init__(self, out_dir):
        self.seg, self.pts = [], []
        f = out_dir / "runways.json"
        if f.exists():
            d = json.loads(f.read_text())
            for r in d["runways"]:
                self.seg.append([*(r["ends"][i][k] for i in (0, 1) for k in ("x", "y")), r["width"] * 0.5])
            for t in d["taxiways"]:
                self.seg += [[*p[:2], *q[:2], t["width"] * 0.5] for p, q in zip(t["pts"], t["pts"][1:])]
        f = out_dir / "airport_ops.json"
        if f.exists():
            self.pts = [[s["x"], s["y"]] for a in json.loads(f.read_text()).values() for s in a.get("stands", [])]
        self.seg, self.pts = np.asarray(self.seg, float).reshape(-1, 5), np.asarray(self.pts, float).reshape(-1, 2)

    def ok(self, x, y):
        if len(self.pts) and np.hypot(self.pts[:, 0] - x, self.pts[:, 1] - y).min() < CLEAR:
            return False
        if not len(self.seg):
            return True
        a, b, p = self.seg[:, :2], self.seg[:, 2:4], np.array([x, y])
        return bool((_seg_dist(a, b, p) - self.seg[:, 4]).min() >= CLEAR)


def _seg_dist(a, b, p):
    d = b - a
    t = np.clip(((p - a) * d).sum(1) / np.maximum((d * d).sum(1), 1e-9), 0.0, 1.0)
    return np.hypot(*(a + d * t[:, None] - p).T)


def inside(ring, x, y):
    x0, y0 = ring[:, 0], ring[:, 1]
    x1, y1 = np.roll(x0, -1), np.roll(y0, -1)
    cross = (y0 > y) != (y1 > y)
    return bool((x < x0 + (x1 - x0) * (y - y0) / np.where(cross, y1 - y0, 1.0))[cross].sum() % 2)


def ring_dist(ring, x, y):
    return 0.0 if inside(ring, x, y) else float(_seg_dist(ring, np.roll(ring, -1, 0), np.array([x, y])).min())


def in_box(ob, x0, y0, size, margin=0.0):
    return x0 - margin <= ob.x < x0 + size + margin and y0 - margin <= ob.y < y0 + size + margin


def cached(ref, out_dir):
    """(obstacles, Clear), once per process."""
    if (ref, out_dir) not in _CACHE:
        obs = load(ref)
        _CACHE[ref, out_dir] = (obs, Clear(out_dir) if obs else None)
    return _CACHE[ref, out_dir]


def plan(data, items, ground, x0, y0, size):
    """The Plan of the tile [x0, x0 + size] x [y0, y0 + size] with footprints items; data = cached(...)."""
    out = Plan(clear=data[1])
    near = [o for o in data[0] if in_box(o, x0, y0, size, MARGIN)]
    out.obs = [o for o in near if in_box(o, x0, y0, size)]
    blds = [o for o in near if o.kind == "building"]
    if not blds:
        return out
    lo = np.array([f.ring.min(0) for f in items]).reshape(-1, 2)
    hi = np.array([f.ring.max(0) for f in items]).reshape(-1, 2)
    for o in sorted(blds, key=lambda o: -o.top):
        p, reach = np.array([o.x, o.y]), 2.0 * TOL_COARSE
        idx = np.nonzero(((lo - reach <= p) & (p <= hi + reach)).all(1))[0]
        dist = {int(k): ring_dist(items[k].ring, o.x, o.y) for k in idx}
        holders = [k for k, d in dist.items() if d == 0.0]
        if holders:
            k = min(holders, key=lambda k: items[k].area)
            out.holds[k] = max(out.holds.get(k, -1e9), o.roof())
            continue
        close = [k for k, d in dist.items() if d <= o.tol and items[k].area >= NEAR_AREA]
        if close:
            k = min(close, key=dist.get)
            out.near[k] = max(out.near.get(k, -1e9), o.roof())
        elif in_box(o, x0 + TOL, y0 + TOL, size - 2 * TOL):  # at a tile's rim its footprint may be the neighbour's
            _block(out, o, len(items), min(dist.values(), default=1e3), ground)
    return out


def _block(out, o, first, gap, ground):
    h = o.roof() - float(ground(np.array([o.x]), np.array([o.y]))[0])
    if not BLOCK_MIN <= h <= MAX_H["building"] or (out.clear and not out.clear.ok(o.x, o.y)):
        return
    gap = min([gap] + [ring_dist(f.ring, o.x, o.y) for f in out.blocks])
    if gap <= TOL:  # a lower roof of a building that has its block
        return
    r = max(min(max(h / 3.0, 12.0), 24.0, 1.8 * gap), 6.0) * 0.5
    ring = np.array([(o.x - r, o.y - r), (o.x + r, o.y - r), (o.x + r, o.y + r), (o.x - r, o.y + r)])
    b = BT.Bld(id=(int(abs(o.x) * 10) << 24) ^ int(abs(o.y) * 10))  # a stable hash seed; no tags
    out.holds[first + len(out.blocks)] = o.roof()
    out.blocks.append(bf.Fp(b, 0, ring, 4 * r * r, ring.mean(0)))


def structures(p, osm, ground):
    """The tile's OSM structures with the AIP's stacks and tanks: an untagged near one takes the published height."""
    kinds = {"stack": (ST.CHIMNEY,), "tank": (ST.WATER, ST.TANK)}
    out = list(osm)
    for o in (o for o in p.obs if o.kind in kinds):
        h = o.top - float(ground(np.array([o.x]), np.array([o.y]))[0]) + 0.3
        if not THIN_MIN <= h <= MAX_H[o.kind]:
            continue
        near = [s for s in out if s.kind in kinds[o.kind] and math.hypot(s.x - o.x, s.y - o.y) < OSM_NEAR]
        if near:
            s = min(near, key=lambda s: math.hypot(s.x - o.x, s.y - o.y))
            if not math.isfinite(s.height):
                s.height = h
        elif p.clear.ok(o.x, o.y):
            d = min(max(h / 12.0, 2.0), 8.0) if o.kind == "stack" else math.nan
            out.append(ST.Structure(int(abs(o.x) * 10), kinds[o.kind][0], h, d, o.x, o.y))
    return out


def thin(p, vols, ground):
    """[mast_mesh.Thin] of the tile: masts, pylons and poles, from the drawn roof when a building volume of vols
    [(ring, z0, z1)] holds the point, else from the ground; and the masts and rods on published buildings."""
    out, pylons = [], [o for o in p.obs if o.kind == "pylon"]
    boxes = [(r.min(0), r.max(0)) for r, _, _ in vols]
    lo, hi = (np.array([b[i] for b in boxes]).reshape(-1, 2) for i in (0, 1))
    for o in sorted(p.obs, key=lambda o: -o.top):
        rod = o.kind == "building" and o.rod
        if not rod and o.kind not in ("mast", "pylon", "pole"):
            continue
        q = np.array([o.x, o.y])
        roofs = [vols[k][2] for k in np.nonzero(((lo <= q) & (q <= hi)).all(1))[0] if inside(vols[k][0], o.x, o.y)]
        z0 = max(roofs) if roofs else float(ground(np.array([o.x]), np.array([o.y]))[0]) - 0.3
        h, low = o.top - z0, ROOF_MIN if roofs else LIT_MIN if o.lit else 6.0 if o.kind == "pole" else THIN_MIN
        if rod and (not roofs or h > 30.0):  # its building is not under it, or stands on another ground
            continue
        if not low <= h <= MAX_H.get("mast" if rod else o.kind) or not (roofs or p.clear.ok(o.x, o.y)):
            continue
        if any(math.hypot(t.x - o.x, t.y - o.y) < SAME for t in out):
            continue
        t = mm.Thin("mast" if rod else o.kind, o.x, o.y, z0, o.top, o.marked or (o.lit > 0 and not roofs))
        others = [r for r in pylons if r is not o and math.hypot(r.x - o.x, r.y - o.y) < 600.0]
        if o.kind == "pylon" and others:
            r = min(others, key=lambda r: math.hypot(r.x - o.x, r.y - o.y))
            t.azimuth = math.atan2(r.y - o.y, r.x - o.x)
        out.append(t)
    return out
