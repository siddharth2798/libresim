"""Bridge from the numpy solids (tools/blender/hires) to the c208 mesh builder (c208_lib.MeshData)."""
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent / "hires"))

import prop  # noqa: E402,F401
import solids  # noqa: E402


def add(md, part, mat, uvs=None, outward_from=None, inside=False, turn=0.0):
    """Append a solid (P, F). mat = slot, or a function of the triangle centres (n, 3) -> slots; uvs = one UV per point.
    outward_from: a centre line for open solids: the faces are turned away from it (inside: towards it). turn: UV height of one
    turn round the solid, so that the faces over the seam do not run back across the whole island."""
    P, F = part
    if outward_from is not None:
        c = P[F].mean(1)
        line = np.asarray(outward_from, float)
        near = line[np.argmin(np.linalg.norm(c[:, None] - line[None], axis=2), axis=1)]
        n = np.cross(P[F[:, 1]] - P[F[:, 0]], P[F[:, 2]] - P[F[:, 0]])
        if (np.einsum("ij,ij->i", n, c - near).sum() > 0) == inside:
            F = F[:, ::-1]
    slots = mat(P[F].mean(1)) if callable(mat) else np.full(len(F), mat)
    base = len(md.v)
    md.v += [tuple(map(float, p)) for p in P]
    for f, m in zip(F, slots):
        uv = None if uvs is None else [uvs[int(i)] for i in f]
        if turn and max(q[1] for q in uv) - min(q[1] for q in uv) > turn * 0.51:
            lo = min(q[1] for q in uv)
            uv = [(u, v - turn if v - lo > turn * 0.51 else v) for u, v in uv]
        md.face([base + int(i) for i in f], uv, int(m))
