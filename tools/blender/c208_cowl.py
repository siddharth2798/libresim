"""c208 exterior: the PT6 cowl's nose and small parts. Face with the engine air inlet (left, kidney) and the oil cooler
inlet (right), chin, exhaust duct (right), louvres, scoop and separator outlet (left), latches.

build(mats) -> list of objects. mats: fuse (atlas), fuse_white, black, exhaust, metal. Sizes and sides:
docs/knowledge/aircraft/c208_exterior.md section 4.
"""
import math

import numpy as np
from mathutils import Vector
from mathutils.geometry import tessellate_polygon

import c208_atlas as A
import c208_lib as L
import c208_shape as S
import c208_windows as W
from c208_fuselage import N_T, box, on_skin

ROLL = 0.045                     # radius of the nose ring's rolled edge
FACE_X = S.FUSE_X0 - ROLL
N_IN = 44                        # points round an inlet
CZ = S.THRUST_Z
EXHAUST_TIP = (1.98, 0.79, 0.86)
EXHAUST_DIR = (0.80, 0.33, -0.36)


def ring_yz(n, inset):
    """The nose ring outline (n points, counter-clockwise seen from the front: +y right of the aircraft first), inset (m)."""
    s = S.section(S.FUSE_X0)
    a = np.linspace(0, 2 * math.pi, n, endpoint=False)
    c, q = np.cos(a), np.sin(a)
    h = np.where(q > 0, s["zt"] - s["zm"], s["zm"] - s["zb"]) - inset
    return np.stack([(s["w"] - inset) * np.sign(c) * np.abs(c) ** (2 / s["nt"]), s["zm"] + h * np.sign(q) * np.abs(q) ** (2 / s["nt"])], 1)


def reach(phi, inset):
    """Distance from the propeller axis to the inset nose ring in direction phi (0 = right, up positive)."""
    p = ring_yz(720, inset) - (0.0, CZ)
    a = np.unwrap(np.arctan2(p[:, 1], p[:, 0]))
    return np.interp((phi - a[0]) % (2 * math.pi) + a[0], a, np.hypot(p[:, 0], p[:, 1]), period=None)


def inlet(phi0, half, r0, inset, power, grow):
    """Outline of an inlet that follows the spinner: angles phi0 +- half, from radius r0 out to the ring; grown by grow (m)."""
    t = np.linspace(0, 2 * math.pi, N_IN, endpoint=False)
    u = np.sign(np.cos(t)) * np.abs(np.cos(t)) ** (2 / power)
    v = np.sign(np.sin(t)) * np.abs(np.sin(t)) ** (2 / power)
    phi = phi0 + half * v
    p = r0 + (np.array([reach(f, inset) for f in phi]) - r0) * (u + 1) / 2
    q = np.stack([p * np.cos(phi), CZ + p * np.sin(phi)], 1)
    e = np.roll(q, -1, 0) - np.roll(q, 1, 0)
    return q + grow * np.stack([e[:, 1], -e[:, 0]], 1) / np.linalg.norm(e, axis=1, keepdims=True)


INLETS = {"engine": (math.pi, math.radians(35), 0.285, 0.062, 3.0, 0.024, 0.45),   # aircraft left
          "oil": (math.radians(3), math.radians(17), 0.300, 0.062, 5.0, 0.016, 0.22),
          "generator": (math.radians(-29), math.radians(6.5), 0.315, 0.070, 3.0, 0.009, 0.16)}


def face(md, m_white, m_black, m_metal):
    """The nose ring's rolled edge, the flat face and the ducts, in the body paint of the cowl's top."""
    u1 = A.fuse_uv(1.10, 0.25, 1)
    u4 = [u1] * 4
    n = 2 * N_T
    out = []
    for q in np.linspace(0, math.pi / 2, 8):
        yz = ring_yz(n, ROLL * (1 - math.cos(q)))
        out.append([(S.FUSE_X0 - ROLL * math.sin(q), y, z) for y, z in yz])
    ids = [[md.vert(p) for p in r] for r in out]
    for i in range(len(ids) - 1):
        for j in range(n):
            k = (j + 1) % n
            md.face([ids[i][j], ids[i + 1][j], ids[i + 1][k], ids[i][k]], u4, m_white)
    loops, lids = [out[-1]], [ids[-1]]
    for phi0, half, r0, inset, power, lip, depth in INLETS.values():
        rows = [(1.0, 0.0), (0.86, 0.55), (0.5, 0.92), (0.0, 1.0), (-0.35, 0.75), (-0.5, 0.1)]      # rolled lip: grow, forward
        rings = [(g * lip, FACE_X - f * lip) for g, f in rows] + [(-0.6 * lip, FACE_X + 0.05), (-1.3 * lip, FACE_X + depth)]
        pts = [[(x, y, z) for y, z in inlet(phi0, half, r0, inset, power, g)] for g, x in rings]
        rid = [[md.vert(p) for p in r] for r in pts]
        for i in range(len(rid) - 1):
            for j in range(N_IN):
                k = (j + 1) % N_IN
                md.face([rid[i][j], rid[i][k], rid[i + 1][k], rid[i + 1][j]], u4, m_white if i < 5 else m_black)
        c = md.vert(np.mean(pts[-1], 0))
        for j in range(N_IN):
            md.face([rid[-1][j], rid[-1][(j + 1) % N_IN], c], None, m_black)
        loops.append(pts[0][::-1])
        lids.append(rid[0][::-1])
    flat = [i for r in lids for i in r]
    for tri in tessellate_polygon([[Vector((y, z, 0)) for _, y, z in lp] for lp in loops]):
        a, b, c = (np.array(md.v[flat[i]]) for i in tri)
        t = [flat[i] for i in tri]
        md.face(t if np.cross(b - a, c - a)[0] < 0 else t[::-1], [u1] * 3, m_white)
    x0 = S.SPINNER_TIP_X + S.SPINNER_L
    a = np.linspace(0, 2 * math.pi, 32, endpoint=False)          # the propeller shaft between spinner and cowl
    md.grid([[(x, 0.15 * math.cos(t), CZ + 0.15 * math.sin(t)) for x in (x0, FACE_X + 0.01)] for t in a], None, m_metal, close_u=True, flip=True)


def patch(md, side, x0, x1, z0, z1, off, mat, n=(3, 3), paint=False):
    """A piece of skin between two stations and two heights, pushed out by off(u, v) or a number; paint: the skin's own."""
    rows, uvs = [], []
    for u in np.linspace(0, 1, n[0]):
        x = x0 + u * (x1 - x0)
        t = S.theta_for_z(np.full(n[1], x), np.linspace(z1, z0, n[1])) * side
        o = np.array([off(u, v) if callable(off) else off for v in np.linspace(0, 1, n[1])])
        a, b = (W.skin(np.stack([np.full(n[1], x), t], 1), k) for k in (0.0, 0.01))
        rows.append(a + (b - a) * 100 * o[:, None])
        uvs.append([A.fuse_uv(x, abs(q), side) for q in t])
    md.grid(rows, uvs if paint else None, mat, flip=side < 0)
    return rows


def louvre(md, x, z0, z1, m_white, m_black, side=-1):
    """One vertical louvre: the skin swells out aft, with a dark open edge at the back."""
    w, h = 0.026, 0.011
    rows = patch(md, side, x, x + w, z0, z1, lambda u, v: 0.001 + h * u ** 1.5 * (1 - abs(2 * v - 1) ** 4), m_white, (5, 7), True)
    foot = patch(L.MeshData(), side, x, x + w + 0.004, z0, z1, 0.0012, m_black, (2, 7))
    md.grid([rows[-1], foot[-1]], None, m_black)
    md.grid([rows[-1], foot[-1]], None, m_black, flip=True)


def small_parts(md, m_white, m_black, m_metal):
    for k in range(15):
        louvre(md, 1.36 + 0.043 * k, 1.27, 1.45, m_white, m_black)
    for k in range(9):
        louvre(md, 2.10 + 0.043 * k, 1.14, 1.27, m_white, m_black)
    patch(md, -1, 2.24, 2.47, 1.87, 1.985, 0.0025, m_black, (5, 5))                       # flush scoop, upper left
    patch(md, -1, 2.24, 2.44, 1.88, 1.975, lambda u, v: 0.0045 * (1 - u) + 0.0026 * u, m_white, (5, 5), True)
    patch(md, -1, 1.70, 1.96, 1.075, 1.145, 0.0025, m_black, (5, 3))                      # inertial separator outlet
    patch(md, -1, 2.36, 2.50, 1.44, 1.55, 0.0025, m_black, (3, 3))                        # ground power socket door
    patch(md, -1, 2.367, 2.493, 1.447, 1.543, 0.0045, m_white, (3, 3), True)
    for side in (-1, 1):
        for x in (1.02, 1.42, 1.86, 2.28):                                                 # cowl latches along the joint
            p, n = on_skin(x, float(joint_z(x)), side, 0.002)
            up = np.array((0, 0, 1.0)) - n * n[2]
            up /= np.linalg.norm(up)
            box(md, p, up * 0.055, np.cross(n, up) * 0.013, n * 0.003, m_black)


def joint_z(x):
    """Height of the joint between the upper and lower cowl: it slopes down from the ring to the firewall."""
    return 1.74 - 0.10 * (np.asarray(x, float) - S.FUSE_X0)


def chin(md, mat):
    """The keel under the cowl that carries the nose leg and runs back over the pod's nose."""
    xs = 1.12 + 1.75 * 0.5 * (1 - np.cos(np.linspace(0, math.pi, 26)))
    for side in (-1, 1):
        rows, uvs = [], []
        for x in xs:
            f = (x - xs[0]) / (xs[-1] - xs[0])
            k = math.sqrt(max(1 - max(1 - f / 0.45, 0) ** 2, 0)) if f < 0.45 else max(1 - (max(f - 0.62, 0) / 0.38) ** 2.4, 0.0)
            w, d = 0.10 + 0.17 * k, 0.17 * k
            top = float(S.section(x)["zb"]) + 0.05
            t = np.linspace(0, math.pi / 2, 12)
            rows.append([(x, side * w * math.sin(q) ** 0.75, top - (d + 0.03) * math.cos(q) ** 0.75) for q in t[::-1]])
            uvs.append([A.uv(A.POD_RECT[side], A.FUSE, 0.5, 0.05)] * 12)
        md.grid(rows, uvs, mat, flip=side < 0)


def exhaust(md, m_ex, m_black):
    """The single duct on the right: out of the lower cowl, then down and back, an oval mouth facing aft and out."""
    from c208_solids import solids, add
    p = solids.spline([(1.34, 0.36, 1.27), (1.47, 0.52, 1.17), (1.62, 0.65, 1.06), (1.79, 0.73, 0.95), EXHAUST_TIP], 6)
    r = np.interp(np.linspace(0, 1, len(p)), (0, 0.3, 1), (0.085, 0.10, 0.108))
    add(md, solids.tube(p, r, 32, 1.35, closed=(True, False)), m_ex, outward_from=p)
    d = solids.unit(p[-1] - p[-2])
    q = np.vstack([p[-1] + d * 0.001, p[-1] - d * 0.012, p[-1] - d * 0.05, p[-1] - d * 0.09])
    add(md, solids.tube(q, (r[-1], r[-1] - 0.007, r[-1] - 0.012, r[-1] - 0.035), 32, 1.35, closed=(False, True)), m_black, outward_from=q, inside=True)


def build(mats):
    md = L.MeshData()
    face(md, 0, 1, 2)
    small_parts(md, 0, 1, 2)
    obs = [L.make_object("cowl_nose", md, [mats["fuse"], mats["black"], mats["metal"]], 40.0)]
    md = L.MeshData()
    chin(md, 0)
    obs.append(L.make_object("cowl_chin", md, [mats["fuse"]], 40.0))
    md = L.MeshData()
    exhaust(md, 0, 1)
    obs.append(L.make_object("exhaust_stack", md, [mats["exhaust"], mats["black"]], 50.0))
    return obs
