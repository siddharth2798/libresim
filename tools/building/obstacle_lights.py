"""Red obstacle lights of the AIP's lit obstacles -> data/processed/obstacles.json, read by game/world/obstacle_lights.gd:
  {icao: [[x, y, z, type], ...]}   world metres, z m AMSL; type 0 low intensity (steady red), 1 medium (flashing red)

Lit is what the AIP says (AD 2.10 Marking/LGT "LGTD", or the remark): an obstacle it lists as not lit stays dark, even where
A14 Chapter 6 would light it. How it is lit is not published, so the type follows A14 6.2/6.3 by height above the sim ground
(docs/knowledge/airports/obstacle_marking_lighting.md): below 45 m low intensity, from 45 m medium, and on a mast or stack
over 45 m low intensity ones between, at most 52 m apart, on two opposite sides.
A light sits on what the sim draws: at the published top, but no higher than LIFT above the drawn volume there (the .col
tile), or OPEN above the ground where nothing is drawn (a glide path hut, a wind sock)."""
import gzip
import json
import math
import struct

import numpy as np

from building import aip_tops as AT
from building import mast_mesh as mm

MEDIUM_FROM, STEP = 45.0, 52.0
LIFT, OPEN, MERGE = 4.0, 10.0, 10.0


def pack_col(vols):
    """The COL1 bytes (before gzip) of [(ring, z bottom, z top)]; the layout is in 10_buildings.py."""
    return b"COL1" + struct.pack("<I", len(vols)) + b"".join(
        struct.pack("<Hff", len(r), z0, z1) + r.astype("<f4").tobytes() for r, z0, z1 in vols)


def read_col(path):
    """[(ring, z bottom, z top)] of a COL1 tile ([] when absent)."""
    if not path.exists():
        return []
    d = gzip.decompress(path.read_bytes())
    n, o, out = struct.unpack_from("<I", d, 4)[0], 8, []
    for _ in range(n):
        m, z0, z1 = struct.unpack_from("<Hff", d, o)
        out.append((np.frombuffer(d, "<f4", m * 2, o + 10).reshape(m, 2).astype(float), z0, z1))
        o += 10 + m * 8
    return out


def lights_of(o, ground, roofs):
    """[[x, y, z, type]] of one lit obstacle on `ground`, with the tops `roofs` of the volumes drawn at its place."""
    z = min(o.top, max(roofs) + LIFT) if roofs else min(o.top, ground + OPEN)
    z = max(z, ground + 1.0, max(roofs, default=ground))
    h = z - ground
    out = [[o.x, o.y, z + 0.3, 1 if h >= MEDIUM_FROM else 0]]
    if h > MEDIUM_FROM and roofs and o.kind in ("mast", "pylon", "stack"):
        n = math.ceil(h / STEP)
        r = 4.5 if o.kind == "stack" else mm.mast_radius(h) + 0.3
        out += [[o.x + s * r, o.y, ground + h * k / n, 0] for k in range(1, n) for s in (-1, 1)]
    return out


def merged(rows):
    """rows without the tops within MERGE m (in plan) of a higher one: one roof, one light."""
    out = []
    for r in sorted(rows, key=lambda r: -r[2]):
        if all(math.hypot(r[0] - q[0], r[1] - q[1]) >= MERGE for q in out):
            out.append(r)
    return out


def write(ref, col_dir, heights, size, dst):
    """obstacles.json at dst from the extract ref, the .col tiles in col_dir and heights(tx, ty).at(x, y)."""
    tiles, out = {}, {}
    for o in AT.load(ref):
        if o.lit:
            tiles.setdefault((math.floor(o.x / size), math.floor(o.y / size)), []).append(o)
    for (tx, ty), obs in sorted(tiles.items()):
        hts = heights(tx, ty)
        vols = read_col(col_dir / f"{tx}_{ty}.col")
        for o in obs:
            ground = float(hts.at(np.array([o.x]), np.array([o.y]))[0])
            roofs = [z1 for r, _, z1 in vols if (np.abs(r[0] - (o.x, o.y)) < 400.0).all() and AT.ring_dist(r, o.x, o.y) < 1.0]
            tops, mid = out.setdefault(o.icao, ([], []))
            first, *rest = lights_of(o, ground, roofs)
            tops.append(first)
            mid += rest
    data = {k: [[round(v, 1) for v in r[:3]] + [r[3]] for r in merged(tops) + mid] for k, (tops, mid) in sorted(out.items())}
    dst.write_text(json.dumps(data, separators=(",", ":")))
    return data
