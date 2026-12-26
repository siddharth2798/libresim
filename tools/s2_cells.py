"""S2 cell tokens from lon/lat, just enough to pick the files of Google Open Buildings (43_open_buildings.py), which are
cut by S2 cell. No dependency: the projection and curve are those of the S2 library (quadratic s/t, Hilbert order)."""
import math

_POS_TO_IJ = ((0, 1, 3, 2), (0, 2, 3, 1), (3, 2, 0, 1), (3, 1, 0, 2))
_IJ_TO_POS = tuple(tuple(row.index(ij) for ij in range(4)) for row in _POS_TO_IJ)
_POS_TO_ORIENT = (1, 0, 0, 3)  # swap = 1, invert = 2


def _face_uv(x, y, z):
    ax = max(range(3), key=lambda k: abs((x, y, z)[k]))
    face = ax if (x, y, z)[ax] > 0 else ax + 3
    u, v = {0: lambda: (y / x, z / x), 1: lambda: (-x / y, z / y), 2: lambda: (-x / z, -y / z),
            3: lambda: (z / x, y / x), 4: lambda: (z / y, -x / y), 5: lambda: (-y / z, -x / z)}[face]()
    return face, u, v


def _st(u):
    return 0.5 * math.sqrt(1 + 3 * u) if u >= 0 else 1 - 0.5 * math.sqrt(1 - 3 * u)


def token(lon, lat, level):
    """Token (hex, without trailing zeros) of the level-`level` cell holding the point."""
    la, lo = math.radians(lat), math.radians(lon)
    face, u, v = _face_uv(math.cos(la) * math.cos(lo), math.cos(la) * math.sin(lo), math.sin(la))
    i, j = (min(max(int(_st(w) * (1 << 30)), 0), (1 << 30) - 1) for w in (u, v))
    orient, pos = face & 1, 0
    for k in range(level):
        bit = 29 - k
        p = _IJ_TO_POS[orient][(i >> bit & 1) << 1 | (j >> bit & 1)]
        pos = pos << 2 | p
        orient ^= _POS_TO_ORIENT[p]
    cell = ((face << 2 * level | pos) << 1 | 1) << (60 - 2 * level)
    return f"{cell:016x}".rstrip("0")


def cells_of_boxes(boxes, level, step=0.05):
    """Tokens of every cell touching the lon/lat boxes [(lon0, lat0, lon1, lat1)], sampled every `step` degrees (a level-6
    cell is about 1.3 degrees wide)."""
    out = set()
    for a, b, d, e in boxes:
        nx, ny = max(1, math.ceil((d - a) / step)), max(1, math.ceil((e - b) / step))
        out |= {token(a + (d - a) * x / nx, b + (e - b) * y / ny, level) for x in range(nx + 1) for y in range(ny + 1)}
    return out
