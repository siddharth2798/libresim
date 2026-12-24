"""Near-only house shapes of the regional looks (docs/BUILDINGS-PLAN.md 'Regional looks'): verandahs on detached
houses (Goa, Konkan, Kerala) and set-back upper rooms on flat roofs (Ladakh). They are not meshes: each is one
instance of a unit shape that game/world/building_shapes.gd draws, within the preset's near-detail range only, so the
base mesh stays as light as before and Low draws none.

They follow the BDT1 payload in a tile's .det file (building/clutter.py); an older game stops reading before them:
  b"SHP1", u8 look (building_looks.json index), u8 0, u16 group count, then per cell and shape:
  u8 i, u8 j (cell, as BDT1), u8 shape (0 verandah, 1 upper room), u8 0, u32 n,
  n * 16 f32: a Godot MultiMesh buffer (3 x 4 row-major transform relative to the cell centre, y = height AMSL; then
  custom data = pid * 4 + roof kind (0 tile, 1 metal, 2 cement, 3 flat), the two wall-height bytes, mean roof grey),
  from which the shader picks the very colours of the house (world/building_palette.gdshaderinc building_id).
Unit shapes: x along the wall (-0.5..0.5), y up (0..1); verandah z = 0 at the wall to 1 outward, room z -0.5..0.5.
"""
import struct

import numpy as np

from building import clutter as cl
from building import roofs as br

VERANDAH, UPPER_ROOM = 0, 1
FLAT = 3  # roof kind of a flat roof
MIN_AREA, MAX_AREA = 45.0, 240.0  # small houses only
V_DEPTH, V_HEIGHT, V_WIDTH = 2.4, 2.5, 0.72  # metres, metres, share of the wall
MIN_WALL = 2.8  # walls at least this high carry a verandah roof
MAX_CROWD = 1  # building/context.py crowding: neighbours at least 3 m away
R_SIZE, R_HEIGHT, R_SHIFT = 0.52, 2.8, 0.38  # upper room: share of the footprint, metres, shift to a corner


class Shapes:
    """Instances of one tile by (cell i, cell j, shape)."""

    def __init__(self, x0, y0):
        self.x0, self.y0 = x0, y0
        self.groups = {}

    def add(self, shape, at, z, u, size, custom):
        """at = world (x, y); u = unit vector along the wall; size = (along, up, outward) metres."""
        n = int(cl.TILE_CELLS)
        i, j = (min(max(int((p - o) // cl.CELL), 0), n - 1) for p, o in zip(at, (self.x0, self.y0)))
        ox = at[0] - self.x0 - (i + 0.5) * cl.CELL
        oz = -(at[1] - self.y0) + (j + 0.5) * cl.CELL
        w, h, d = size
        # render axes: along (ux, 0, -uy), up, outward = right of the wall's direction (uy, 0, ux)
        self.groups.setdefault((i, j, shape), []).append(
            (u[0] * w, 0.0, u[1] * d, ox, 0.0, h, 0.0, z, -u[1] * w, 0.0, u[0] * d, oz, *custom))

    def count(self, shape):
        return sum(len(v) for k, v in self.groups.items() if k[2] == shape)


def add(shapes, card, cls_name, ring, area, base, h, roof, crowd, rnd, first_c0, first_c1):
    """The near-only shapes of one house; returns how many. first_c0 / first_c1: the CUSTOM0 / CUSTOM1 bytes of its first
    mesh vertex (building/geom.py), which decide its colours."""
    if cls_name not in ("house", "unclassified") or not MIN_AREA <= area < MAX_AREA or not br.quad_ok(ring):
        return 0
    kind = FLAT if roof is None else min(roof.kind, 2)
    custom = (float((first_c0[3] >> 2) * 4 + kind), float(first_c1[0]), float(first_c1[1]),
              float(sum(int(v) for v in first_c0[:3]) / 3.0))
    e = np.roll(ring, -1, 0) - ring
    length = np.hypot(e[:, 0], e[:, 1])
    if rnd(70) < card.verandah and crowd <= MAX_CROWD and h >= MIN_WALL:
        k = int(np.argmax(length[:2])) + (2 if rnd(72) < 0.5 else 0)  # one of the two long walls
        mid = ring[k] + e[k] * 0.5
        shapes.add(VERANDAH, mid, base + 0.3, e[k] / length[k], (length[k] * V_WIDTH, V_HEIGHT, V_DEPTH), custom)
        return 1
    if roof is None and rnd(71) < card.upper_room:
        c = ring.mean(0)
        corner = ring[int(rnd(73) * 4)]
        shapes.add(UPPER_ROOM, c + (corner - c) * R_SHIFT, base + h, e[0] / length[0],
                   (length[0] * R_SIZE, R_HEIGHT, length[1] * R_SIZE), custom)
        return 1
    return 0


def pack(shapes, look):
    """The SHP1 block (before gzip), b"" when the tile has none."""
    if not shapes.groups:
        return b""
    out = [b"SHP1", struct.pack("<BBH", look, 0, len(shapes.groups))]
    for (i, j, shape), rows in sorted(shapes.groups.items()):
        out.append(struct.pack("<BBBBI", i, j, shape, 0, len(rows)) + np.asarray(rows, "<f4").tobytes())
    return b"".join(out)
