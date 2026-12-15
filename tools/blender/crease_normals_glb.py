"""Recompute the vertex normals of named parts of a glb with a crease angle. Python + numpy, edits the file in place.

  tools/.venv/bin/python tools/blender/crease_normals_glb.py <file.glb> <node> [<node> ...] [--crease 65]
  tools/.venv/bin/python tools/blender/crease_normals_glb.py <file.glb> --check

The C172 rudder (`rudder_1`) came out of the conversion with normals smoothed across its sharp edges, some pointing
to the other side of the aircraft although every face is wound correctly. The lighting of a pixel whose normal faces
away from the camera breaks down (black, with coloured fringes). Each corner's new normal is the mean of the faces
that meet at its position within `crease` degrees of its own face, weighted by their angle there, so it can never face
away from its face. Positions, UVs and winding stay; a vertex whose corners now differ is split. Idempotent.
--check only lists the faces with a corner normal facing away (game/tests/test_exterior_normals.gd guards the same).
convert_c172p.py calls repair() after its export.
"""
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
from separate_coplanar_glb import accessor, put_view, read_glb, write_glb  # noqa: E402

WELD_M = 1e-4  # corners closer than this are one point
SAME = 1e-3  # normals closer than this are equal
ARRAY_BUFFER, ELEMENT_ARRAY_BUFFER = 34962, 34963


def read(js, bin_, idx):
    a, off, stride, comp, nc = accessor(js, bin_, idx)
    size = comp[1] * nc
    raw = np.frombuffer(bytes(bin_[off:off + stride * (a["count"] - 1) + size]), np.uint8)
    rows = np.lib.stride_tricks.as_strided(raw, (a["count"], size), (stride, 1))
    return np.frombuffer(rows.tobytes(), "<" + {"f": "f4", "H": "u2", "I": "u4"}[comp[0]]).reshape(-1, nc)


def face_normals(corners):
    """(unit normal, area) of each triangle; a degenerate one gets a zero normal."""
    n = np.cross(corners[:, 1] - corners[:, 0], corners[:, 2] - corners[:, 0])
    ln = np.linalg.norm(n, axis=1)
    return n / np.maximum(ln, 1e-12)[:, None] * (ln > 1e-10)[:, None], ln / 2


def crease_normals(corners, crease_deg):
    """(triangles, 3, 3) corner normals of (triangles, 3, 3) corner positions."""
    fn, _ = face_normals(corners)
    _, point = np.unique(np.round(corners.reshape(-1, 3) / WELD_M).astype(np.int64), axis=0, return_inverse=True)
    point = point.reshape(-1, 3)
    weight = np.zeros(point.shape)
    for k in range(3):
        a, b = corners[:, (k + 1) % 3] - corners[:, k], corners[:, (k + 2) % 3] - corners[:, k]
        ln = np.maximum(np.linalg.norm(a, axis=1) * np.linalg.norm(b, axis=1), 1e-12)
        weight[:, k] = np.arccos(np.clip(np.einsum("ij,ij->i", a, b) / ln, -1.0, 1.0))
    at = {}
    for t, k in np.ndindex(point.shape):
        at.setdefault(point[t, k], []).append((t, k))
    limit = np.cos(np.radians(crease_deg))
    out = np.zeros(corners.shape)
    for t, k in np.ndindex(point.shape):
        s = sum((fn[u] * weight[u, j] for u, j in at[point[t, k]] if fn[u] @ fn[t] >= limit), np.zeros(3))
        ln = np.linalg.norm(s)
        out[t, k] = s / ln if ln > 1e-9 else fn[t]
    return out


def facing_away(corners, normals):
    """(which triangles have a corner normal facing away from them, areas)."""
    fn, area = face_normals(corners)
    return np.einsum("ij,ikj->ik", fn, normals).min(axis=1) < 0.0, area


def primitives(js):
    for nd in js["nodes"]:
        if "mesh" in nd:
            for pr in js["meshes"][nd["mesh"]]["primitives"]:
                yield nd["name"], pr


def repair(path, nodes, crease_deg=65.0):
    """Recompute the normals of `nodes`; returns the names changed. The file is written only when something changed."""
    js, bin_ = read_glb(path)
    missing = set(nodes) - {n for n, _ in primitives(js)}
    if missing:
        raise SystemExit("no such node with a mesh: " + ", ".join(sorted(missing)))
    changed = []
    for name, pr in primitives(js):
        if name not in nodes:
            continue
        at = pr["attributes"]
        idx = read(js, bin_, pr["indices"]).reshape(-1, 3).astype(np.int64)
        corners = read(js, bin_, at["POSITION"])[idx].astype(np.float64)
        old = read(js, bin_, at["NORMAL"])[idx]
        new = crease_normals(corners, crease_deg)
        if np.abs(new - old).max() < SAME:
            print(name, "already right")
            continue
        before, area = facing_away(corners, old)
        # one vertex per (old vertex, new normal): every other attribute is copied from the old vertex
        key = np.column_stack([idx.reshape(-1), np.round(new.reshape(-1, 3) / SAME).astype(np.int64)])
        _, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True)
        src = idx.reshape(-1)[first]
        for sem, acc in at.items():
            data = new.reshape(-1, 3)[first].astype("<f4") if sem == "NORMAL" else read(js, bin_, acc)[src]
            put_view(js, bin_, js["accessors"][acc], data.tobytes(), len(src), ARRAY_BUFFER)
        ia = js["accessors"][pr["indices"]]
        ia["componentType"] = 5123 if len(src) < 65535 else 5125
        put_view(js, bin_, ia, inv.reshape(-1).astype("<u2" if len(src) < 65535 else "<u4").tobytes(), idx.size,
                 ELEMENT_ARRAY_BUFFER)
        print("%s: %d faces (%.4f m2) had a normal facing away, now %d; %d vertices, were %d" % (
            name, before.sum(), area[before].sum(), facing_away(corners, new)[0].sum(), len(src), idx.max() + 1))
        changed.append(name)
    if changed:
        write_glb(path, js, bin_)
    return changed


def check(path):
    js, bin_ = read_glb(path)
    for name, pr in primitives(js):
        idx = read(js, bin_, pr["indices"]).reshape(-1, 3).astype(np.int64)
        away, area = facing_away(read(js, bin_, pr["attributes"]["POSITION"])[idx].astype(np.float64),
                                 read(js, bin_, pr["attributes"]["NORMAL"])[idx])
        if away.any():
            print("%-24s %4d faces, %.5f m2" % (name, away.sum(), area[away].sum()))


if __name__ == "__main__":
    args = sys.argv[1:]
    crease = 65.0
    if "--crease" in args:
        i = args.index("--crease")
        crease = float(args[i + 1])
        del args[i:i + 2]
    if "--check" in args:
        check(args[0])
    else:
        repair(args[0], args[1:], crease)
