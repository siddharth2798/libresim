"""The mesh file of a building tile (read by game/world/buildings.gd): one BLD4 block, or for a very dense tile a
BLD5 file of several.

The game draws a tile whole as soon as a part of it is in range. A tile is 7.7 km wide and Low draws buildings to 4 km,
so most of what it drew over a dense city lay beyond that: central Bengaluru (92,000 buildings in one OSM tile, Mumbai has
34,000) came to twice the triangles of any city before it. A tile of more than SPLIT_TRIS triangles is therefore cut into
CELLS x CELLS cells, each a mesh with its own draw distance and its own test against the view. Nothing is left out.

BLD4: b"BLD4", u32 vertices, u32 indices, the vertex and index arrays (10_buildings.py), b"LOOK", u8 regional look.
BLD5: b"BLD5", u32 count, then per cell u32 bytes and a whole BLD4 block. A triangle belongs to the cell of its building's
middle, so no building is cut; an empty cell is left out.
"""
import struct

import numpy as np

SPLIT_TRIS = 1_200_000  # above every tile built before Bengaluru (Thiruvananthapuram: 1.17 M), so those files stay the same
CELLS = 4


def block(p, c0, c1, ix, palette):
    """One BLD4 block."""
    return (b"BLD4" + struct.pack("<II", len(p), len(ix)) + np.asarray(p, "<f4").tobytes() + np.asarray(c0, np.uint8).tobytes()
            + np.asarray(c1, np.uint8).tobytes() + np.asarray(ix, "<u4").tobytes() + b"LOOK" + bytes([palette]))


def owners(tri, nv):
    """Building number per triangle: the runs of vertices that triangles tie together (a building's lie in a row)."""
    reach = np.arange(nv)
    np.maximum.at(reach, tri.min(1), tri.max(1))
    ends = np.maximum.accumulate(reach)  # the last vertex that the vertices so far are tied to
    first = np.concatenate([[True], ends[:-1] < np.arange(1, nv)])
    return (np.cumsum(first) - 1)[tri[:, 0]]


def cells(p, ix, size):
    """Cell number (row * CELLS + column) per triangle. p in the tile's render axes: x east, z minus north."""
    tri = np.asarray(ix).reshape(-1, 3)
    own = owners(tri, len(p))
    n = np.maximum(np.bincount(own), 1)
    mid = [np.bincount(own, v[tri].mean(1)) / n for v in (p[:, 0], -p[:, 2])]
    col, row = (np.clip((m / size * CELLS).astype(int), 0, CELLS - 1) for m in mid)
    return (row * CELLS + col)[own]


def pack(p, c0, c1, ix, palette, size):
    """The file's bytes before compression."""
    p, c0, c1, ix = np.asarray(p, "<f4"), np.asarray(c0, np.uint8), np.asarray(c1, np.uint8), np.asarray(ix, "<u4")
    if len(ix) // 3 <= SPLIT_TRIS:
        return block(p, c0, c1, ix, palette)
    tri, cell, out = ix.reshape(-1, 3), cells(p, ix, size), []
    for k in np.unique(cell):
        used, local = np.unique(tri[cell == k], return_inverse=True)
        out.append(block(p[used], c0[used], c1[used], local.reshape(-1), palette))
    return b"BLD5" + struct.pack("<I", len(out)) + b"".join(struct.pack("<I", len(b)) + b for b in out)


def blocks(b):
    """The BLD1 to BLD4 blocks of a file's bytes."""
    if b[:4] != b"BLD5":
        return [b]
    out, o = [], 8
    for _ in range(struct.unpack_from("<I", b, 4)[0]):
        n = struct.unpack_from("<I", b, o)[0]
        out.append(b[o + 4:o + 4 + n])
        o += 4 + n
    return out
