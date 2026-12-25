"""Where every pixel of the fuselage paint sheet sits on the aircraft: position and normal in model metres (x aft, y sideways,
z up; nose at -x), rasterised from exterior.glb. Input of the wear and roughness maps (a320_surface_maps.py)."""
import importlib.util
from pathlib import Path

import numpy as np

TOOLS = Path(__file__).resolve().parent.parent
sp = importlib.util.spec_from_file_location("masks", TOOLS / "25_a320_livery_masks.py")
glb = importlib.util.module_from_spec(sp)
sp.loader.exec_module(glb)


def bake(path, size, material="a320_fuselage"):
    """(P, N, part): float32 (size, size, 3) twice, and the mesh number of each pixel (-1 = empty), with the mesh names."""
    js, blob = glb.glb_json_bin(Path(path))
    mat = next(i for i, m in enumerate(js["materials"]) if m.get("name") == material)
    P, N = np.zeros((size, size, 3), np.float32), np.zeros((size, size, 3), np.float32)
    part, names = np.full((size, size), -1, np.int32), []
    turn = np.array([[1, 0, 0], [0, 0, -1], [0, 1, 0]], np.float32)  # glTF (x, up, -y) -> (x, y right, z up)
    at = {n["mesh"]: n for n in js["nodes"] if "mesh" in n}
    for mi, mesh in enumerate(js["meshes"]):
        for prim in mesh["primitives"]:
            if prim.get("material") != mat or "TEXCOORD_0" not in prim["attributes"]:
                continue
            a = prim["attributes"]
            pos = glb.accessor(js, blob, a["POSITION"]) + np.array(at.get(mi, {}).get("translation", (0, 0, 0)), np.float32)
            nor = glb.accessor(js, blob, a["NORMAL"])
            uv = glb.accessor(js, blob, a["TEXCOORD_0"]) * size - .5
            tri = glb.accessor(js, blob, prim["indices"]).reshape(-1, 3)
            names.append(mesh["name"])
            _fill(P, N, part, len(names) - 1, pos @ turn.T, nor @ turn.T, uv, tri, size)
    return P, N, part, names


def _fill(P, N, part, number, pos, nor, uv, tri, size):
    for t in tri:
        q = uv[t]
        x0, y0 = np.floor(q.min(0)).astype(int).clip(0)
        x1, y1 = (np.ceil(q.max(0)).astype(int) + 1).clip(None, size)
        if x1 <= x0 or y1 <= y0:
            continue
        a, b, c = q
        d = (b[0] - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (b[1] - a[1])
        if abs(d) < 1e-9:
            continue
        X, Y = np.arange(x0, x1) - a[0], (np.arange(y0, y1) - a[1])[:, None]
        s = (X * (c[1] - a[1]) - (c[0] - a[0]) * Y) / d
        r = ((b[0] - a[0]) * Y - X * (b[1] - a[1])) / d
        m = (s >= -.02) & (r >= -.02) & (s + r <= 1.02)
        if not m.any():
            continue
        w = np.stack([1 - s - r, s, r], -1)[m]
        view = (slice(y0, y1), slice(x0, x1))
        P[view][m] = w @ pos[t]
        N[view][m] = w @ nor[t]
        part[view][m] = number


def spread(a, empty, grow=8):
    """Copies the nearest filled pixel into empty ones, grow pixels far: no seams with mipmaps."""
    from scipy import ndimage as nd
    d, i = nd.distance_transform_edt(empty, return_indices=True)
    out = a.copy()
    m = empty & (d <= grow)
    out[m] = a[i[0][m], i[1][m]]
    return out
