"""Self-check for the mesh file of a building tile (building/tile_file.py): an ordinary tile is one BLD4 block as before,
a very dense one is cut into cells that hold every triangle once, whole buildings, inside their part of the tile.
No data/ files needed. Run: tools/.venv/bin/python tools/test_building_tile_file.py
"""
import struct
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).parent))
from building import stats  # noqa: E402
from building import tile_file as TF  # noqa: E402

SIZE = 7680.0


def town(n):
    """n x n little buildings of two triangles over the tile, some of them across the cell borders."""
    p, ix = [], []
    for j in range(n):
        for i in range(n):
            x, y, o = (i + 0.5) * SIZE / n, (j + 0.5) * SIZE / n, len(p)
            p += [(x - 9, 5.0, -(y - 9)), (x + 9, 5.0, -(y - 9)), (x + 9, 5.0, -(y + 9)), (x - 9, 5.0, -(y + 9))]
            ix += [o, o + 1, o + 2, o, o + 2, o + 3]
    p = np.asarray(p, "<f4")
    c0 = np.arange(len(p) * 4).reshape(-1, 4) % 251
    return p, c0, (c0 * 7) % 253, np.asarray(ix)


def read(b):
    nv, ni = struct.unpack_from("<II", b, 4)
    p = np.frombuffer(b, "<f4", nv * 3, 12).reshape(-1, 3)
    c = np.frombuffer(b, np.uint8, nv * 8, 12 + nv * 12).reshape(2, -1, 4)
    ix = np.frombuffer(b, "<u4", ni, 12 + nv * 20)
    return p, c[0], c[1], ix, b[12 + nv * 20 + ni * 4:]


def corners(p, c0, c1, ix):
    return sorted(map(tuple, np.concatenate([p[ix], c0[ix], c1[ix]], 1).reshape(-1, 33).tolist()))


def test_an_ordinary_tile_is_the_same_file_as_before():
    p, c0, c1, ix = town(6)
    want = (b"BLD4" + struct.pack("<II", len(p), len(ix)) + p.tobytes() + c0.astype(np.uint8).tobytes()
            + c1.astype(np.uint8).tobytes() + ix.astype("<u4").tobytes() + b"LOOK" + bytes([5]))
    assert TF.pack(p, c0, c1, ix, 5, SIZE) == want
    assert TF.blocks(want) == [want]


def test_a_dense_tile_is_cut_into_cells_that_hold_everything():
    p, c0, c1, ix = town(23)
    old, TF.SPLIT_TRIS = TF.SPLIT_TRIS, 100
    try:
        b = TF.pack(p, c0, c1, ix, 5, SIZE)
    finally:
        TF.SPLIT_TRIS = old
    parts = [read(q) for q in TF.blocks(b)]
    assert b[:4] == b"BLD5" and len(parts) == TF.CELLS ** 2
    assert all(q[4] == b"LOOK" + bytes([5]) for q in parts)
    assert corners(p, c0.astype(np.uint8), c1.astype(np.uint8), ix) == sorted(sum((corners(*q[:4]) for q in parts), []))
    for q in parts:
        assert len(q[3]) % 6 == 0 and len(q[0]) == len(q[3]) // 6 * 4, "a building was cut"
        assert np.ptp(q[0][:, 0]) <= SIZE / TF.CELLS + 18 and np.ptp(q[0][:, 2]) <= SIZE / TF.CELLS + 18


def test_the_limit_is_above_every_city_before_bengaluru():
    assert TF.SPLIT_TRIS > 1_172_164  # Thiruvananthapuram: its published pack must not change


def test_the_budget_report_reads_both():
    import gzip
    import tempfile
    p, c0, c1, ix = town(23)
    c1[:, 0], c1[:, 3] = 3, np.tile([0, 0, 255, 255], len(p) // 4)
    with tempfile.TemporaryDirectory() as d:
        f = Path(d) / "1_1.bin"
        f.write_bytes(gzip.compress(TF.pack(p, c0, c1, ix, 5, SIZE)))
        one = stats.tile_stats(f)
        old, TF.SPLIT_TRIS = TF.SPLIT_TRIS, 100
        try:
            f.write_bytes(gzip.compress(TF.pack(p, c0, c1, ix, 5, SIZE)))
        finally:
            TF.SPLIT_TRIS = old
        many = stats.tile_stats(f)
    assert one[0] == "BLD4" and many[0] == "BLD5" and one[1:3] == many[1:3]
    assert one[3][3] == many[3][3] == 23 * 23


if __name__ == "__main__":
    tests = [v for k, v in list(globals().items()) if k.startswith("test_")]
    for t in tests:
        t()
        print("ok", t.__name__)
    print(f"all {len(tests)} passed")
