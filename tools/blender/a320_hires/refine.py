"""High-detail A320 exterior: Blender -b --factory-startup --python tools/blender/a320_hires/refine.py [-- <out.glb>]

Reads the coarse exterior.glb (75.7k triangles, git revision COARSE; never its own output), corrects its shape to the
Airbus / EASA drawings (shape.py), tessellates it (tess.py) and adds parts (parts.py). Node names, pivots, materials, UVMap and the AO UV set are kept, so the game code needs no change.
Writes models/exterior.glb and the moved engine pivots in models/exterior_pivots.json; with <out.glb>, only that file.
Needs data/raw/fg/a320 (tools/24_a320_models_fetch.sh) for the wipers. Then: import, and tools/30_planform.py a320.
"""
import json
import os
import subprocess
import sys
import tempfile

import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.kdtree import KDTree

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import bio  # noqa: E402
import holes  # noqa: E402
from make import Skin, material, new_object  # noqa: E402
import parts  # noqa: E402
import cabin  # noqa: E402
import decals  # noqa: E402
import second  # noqa: E402
import shape  # noqa: E402
import tess  # noqa: E402
import tess_extra  # noqa: E402
import walls  # noqa: E402

ROOT = os.path.abspath(os.path.join(HERE, "../../.."))
MODELS = "game/aircraft/a320/models/"
COARSE = "e42f842"  # the last revision with the coarse model
AC = os.path.join(ROOT, "data/raw/fg/a320/Models/Fuselage/res/A320-216.ac")
PANELS = ("Hstabs", "Elevator", "Aileron", "Flap", "Slat", "Spoiler", "Rudder", "MLGGearDoor", "MLGWingDoor", "NLGFore", "NLGAft")
# Antennas and probes added to the old model a second time, away from where Airbus draws them (Fig. 2-11-0-991-003);
# the body already carries the set at the right places.
WRONG = ("detail_gps_1", "detail_gps_2", "detail_vhf_upper", "detail_vhf_lower", "detail_pitot_l", "detail_pitot_r",
         "detail_pitot_standby", "detail_aoa_l", "detail_aoa_r", "detail_tat")
CREASE = {"wheel": 42.0}


def shift(o, d):
    m = o.matrix_world.copy()
    m.translation += Vector(d)
    o.matrix_world = m
    bpy.context.view_layer.update()


def shift_data(o, d):
    P = np.empty(len(o.data.vertices) * 3)
    o.data.vertices.foreach_get("co", P)
    w = bio.points_world(o, P.reshape(-1, 3)) + d
    o.data.vertices.foreach_set("co", bio.points_local(o, w).ravel())


def move_engines():
    for o in list(bpy.data.objects):
        n = o.name
        side = 0
        if n.startswith(("pivot_fan_", "pivot_reverser_")):
            side = -1 if n.split("_")[2][0] == "L" else 1
        elif n.startswith("pivot_fairing_") and n.endswith("_pylon"):
            side = -1 if "_L_" in n else 1
        elif n.startswith(("detail_inlet_", "detail_fan_blur_")):
            side = -1 if n.endswith("_l") else 1
            if o.parent is None:
                shift_data(o, shape.engine_shift(side))
            continue
        if side:
            shift(o, shape.engine_shift(side))


def warp(o, fn):
    P = np.empty(len(o.data.vertices) * 3)
    o.data.vertices.foreach_get("co", P)
    w = fn(bio.points_world(o, P.reshape(-1, 3)))
    o.data.vertices.foreach_set("co", bio.points_local(o, w).ravel())


def seam_normals(m, N, reach=0.02):
    """Fuselage sections meet without shared points: give both borders the mean normal, so no shading step shows."""
    key, twin = tess.twins(m, tess.face_normals(m))
    a, b, _ = tess.halfedges(m.F)
    h = np.flatnonzero(twin < 0)
    pid = np.unique(np.r_[a[h], b[h]])
    pid = pid[np.abs(m.P[pid, 1]) < 2.4]
    lab = shape.components(m.F, len(m.P))
    vn = np.zeros((len(m.P), 3))
    np.add.at(vn, m.F.ravel(), N.reshape(-1, 3))
    vn = tess.unit(vn)
    kd = KDTree(len(pid))
    for i, p in enumerate(pid):
        kd.insert(m.P[p], i)
    kd.balance()
    new = {}
    for p in pid:
        near = [(d, pid[i]) for _, i, d in kd.find_range(m.P[p], reach) if lab[pid[i]] != lab[p] and vn[pid[i]] @ vn[p] > 0.9]
        if near:
            q = min(near)[1]
            new[p] = tess.unit(vn[p] + vn[q])
    n = N.reshape(-1, 3)
    f = m.F.ravel()
    hit = np.flatnonzero(np.isin(f, np.array(list(new), np.int64)))
    for c in hit:
        if n[c] @ new[f[c]] > 0.9:
            n[c] = new[f[c]]
    return len(new)


def add_const(m, N, part, uv, mat):
    """Append a part to a mesh with one constant UV (the coarse antenna's own paint)."""
    P, F = part
    q = tess.Mesh(P, F, np.zeros((len(F), 3, m.A.shape[2])) + uv, np.full(len(F), mat))
    tess.classify(q, 45)
    n = tess.corner_normals(q)
    o = len(m.P)
    m.P, m.F, m.A, m.M = np.vstack([m.P, q.P]), np.vstack([m.F, q.F + o]), np.vstack([m.A, q.A]), np.r_[m.M, q.M]
    return np.vstack([N, n])


def spinner(o):
    """The spinner was a flat disc with a spiral on it, floating in front of the hub cone: make it the cone's painted skin."""
    m = bio.read(o)
    c = (m.P.max(0) + m.P.min(0)) / 2
    rad = np.ptp(m.P[:, 1]) / 2
    fn = tess.face_normals(m)
    f = np.flatnonzero(fn @ np.linalg.inv(bio.world(o)[:3, :3]) @ np.array([1.0, 0, 0]) < 0)
    W = bio.points_world(o, m.P)
    cw = (W.max(0) + W.min(0)) / 2
    q = W[m.F[f]].reshape(-1, 3) - cw
    K, *_ = np.linalg.lstsq(np.c_[q[:, 1:], np.ones(len(q))], m.A[f].reshape(-1, m.A.shape[2]), rcond=None)
    r = np.linspace(0, 1, 15) ** 1.15 * rad
    r[0] = 1e-4
    P, F = parts.revolve([(-6.684 + np.sqrt(x * x + .012 ** 2), x) for x in r], 0, cw[1], cw[2], 64, True)
    n = np.cross(P[F[:, 1]] - P[F[:, 0]], P[F[:, 2]] - P[F[:, 0]])
    if n[:, 0].sum() > 0:
        F = F[:, ::-1]
    A = np.c_[P[F].reshape(-1, 3)[:, 1:] - cw[1:], np.ones(len(F) * 3)] @ K
    q = tess.weld(bio.points_local(o, P), F, A.reshape(len(F), 3, -1), np.zeros(len(F), np.int64), 1e-6)
    tess.classify(q, 60)
    bio.write(o, q, tess.corner_normals(q), [u.name for u in o.data.uv_layers])
    return len(q.F)


def wipers(path):
    """Windscreen wipers of the upstream model, which the first conversion left out."""
    sys.path.insert(0, os.path.dirname(HERE))
    import ac3d_parse as ac
    _, root = ac.parse(path)
    out = []
    for o, wv in ac.walk(root):
        if o.name in ("WindshildWiperL", "WindshildWiperR"):
            F = [(r[0][0], r[i][0], r[i + 1][0]) for fl, _, r in o.surfs if not fl & 0xF for i in range(1, len(r) - 1)]
            out.append((np.array([ac.to_fg(v) for v in wv]), np.array(F)))
    return parts.merge(out)


def write_pivots():
    """exterior_pivots.json follows the glb: the engine pivots moved with the engines."""
    path = os.path.join(ROOT, MODELS, "exterior_pivots.json")
    table = json.load(open(path))
    for name, e in table.items():
        o = bpy.data.objects.get("pivot_" + name)
        if o is None or not name.startswith(("fan_", "reverser_")) and not name.endswith("_pylon"):
            continue
        d = np.array(o.matrix_world.translation) - e["p1"]
        for k in ("p1", "p2"):
            e[k] = [round(float(v), 5) for v in np.array(e[k]) + d]
    json.dump(table, open(path, "w"), indent=1)


def coarse():
    path = os.path.join(tempfile.mkdtemp(), "coarse.glb")
    with open(path, "wb") as f:
        subprocess.run(["git", "-C", ROOT, "show", COARSE + ":" + MODELS + "exterior.glb"], stdout=f, check=True)
    return path


def main(dst=None):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=coarse())
    bpy.context.view_layer.update()
    rep = {"before": {}, "after": {}}
    for n in WRONG:
        bpy.data.objects.remove(bpy.data.objects[n])
    move_engines()
    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    for o in meshes:
        if o.name in ("Hstabs", "ElevatorL", "ElevatorR") or (o.parent and o.parent.name in ("ElevatorL", "ElevatorR")):
            warp(o, shape.tailplane)
        elif o.name in ("detail_wick_04", "detail_wick_08"):
            warp(o, shape.sharklet)
    for o in meshes:
        uv = [u.name for u in o.data.uv_layers]
        m = bio.read(o)
        rep["before"][o.name] = len(m.F)
        blades = []
        if o.name == "body":
            blades = shape.fix_body(m)
        tess.classify(m, 40)
        cap = shape.cap if o.name == "body" else shape.cap_panel if o.name.startswith(PANELS) else (lambda p, L: 0.045)
        q = tess.refine(m, tol=0.0008, ang=8.0, cap=walls.cap(m, cap))
        bad, tot, at = walls.show_through(m, q)
        if bad:
            print("THROUGH", o.name, bad, "of", tot, at)
        if o.name == "body":
            q = tess_extra.subdivide(q, lambda p: np.abs(p[:, 1]) > 16.1, 0.11)
            q.P = shape.sharklet(q.P)
        N = tess.corner_normals(q)
        if o.name == "body":
            rep["seam_points"] = seam_normals(q, N)
            skin = Skin(q, N)
            for lo, hi, a in blades:
                N = add_const(q, N, parts.antenna(lo, hi), a, 0)
            rep["antennas"] = len(blades)
            q, N = holes.cut(q, N)
            q, N, lines = second.skin_pass(q, N, skin)
            layers = uv
        N = tess_extra.face_forward(q, N)
        bio.write(o, q, N, uv)
        rep["after"][o.name] = len(q.F)
    for n in ("detail_spinner_l", "detail_spinner_r"):
        rep["after"][n] = spinner(bpy.data.objects[n])
    dark = material("a320_exhaust", (.17, .16, .15), .42, .85)
    trim = material("a320_trim", (.62, .63, .65), .35, .7)
    rims, panes = parts.windows(skin.hit)
    new_object("detail_metalwork", parts.merge([parts.exhaust(-1), parts.exhaust(1), parts.fan_duct(-1), parts.fan_duct(1), wipers(AC)]), dark)
    new_object("detail_window_trim", rims, trim, 60)
    new_object("detail_cabin_glass", panes, bpy.data.materials["a320_glass"], uv=cabin.glow_uv(panes[0]), layers=("UVMap", "UV2"))
    second.add_parts(second.context(skin, layers, trim), lines)
    for o in bpy.data.objects:
        if o.type == "MESH" and o.name not in rep["after"]:
            rep["after"][o.name] = len(o.data.polygons)
    print("PARTS", json.dumps({k: v for k, v in rep["after"].items() if k not in rep["before"]}))
    bpy.ops.export_scene.gltf(filepath=dst or os.path.join(ROOT, MODELS, "exterior.glb"), export_format="GLB", export_yup=True, export_apply=True, export_cameras=False, export_lights=False,
                              export_image_format="AUTO", export_copyright="GPL-2.0-only; derived from FlightGear A320-family (see third_party/a320-family/SOURCE.md)")
    decals.hide_undressed(dst or os.path.join(ROOT, MODELS, "exterior.glb"))
    rep["total_before"], rep["total_after"] = sum(rep["before"].values()), sum(rep["after"].values())
    print("TOTAL", rep["total_before"], "->", rep["total_after"], "seam", rep["seam_points"], "antennas", rep["antennas"])
    if dst is None:
        write_pivots()


main(*(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []))
