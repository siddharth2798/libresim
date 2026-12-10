"""c208 exterior: fixed tricycle gear (spring main legs, steerable nose leg) and the 4-blade propeller with spinner.

build(mats) -> (objects, pivots). Pivots as convert_c172p: pivot_steer_nose (strut axis, up) carrying pivot_wheel_nose;
pivot_wheel_main_L / _R and pivot_wheel_nose with +X toward -y (+angle rolls forward); pivot_prop +X aft (spin sign -1
turns it clockwise seen from behind, the PT6's direction). Tyres use the material "wheel_mat" (AircraftModel.lift_tyres).
"""
import math

import numpy as np

import c208_atlas as A
import c208_lib as L
import c208_shape as S
from c208_fuselage import tube


def _frame(axis):
    a = np.asarray(axis, float)
    a /= np.linalg.norm(a)
    ref = np.array((0, 0, 1.0)) if abs(a[2]) < 0.9 else np.array((1.0, 0, 0))
    u = np.cross(a, ref)
    u /= np.linalg.norm(u)
    return a, u, np.cross(a, u)


def lathe(md, centre, axis, profile, n, mat, cap_ends=False):
    """Revolve profile [(radius, offset along axis), ...] about axis through centre. Outward faces for a profile that
    runs from -axis to +axis over the outside."""
    a, u, v = _frame(axis)
    c = np.asarray(centre, float)
    rings = [[c + a * off + r * (math.cos(t) * u + math.sin(t) * v) for t in np.linspace(0, 2 * math.pi, n + 1)[:-1]]
             for r, off in profile]
    ids = [[md.vert(p) for p in rg] for rg in rings]
    for i in range(len(rings) - 1):
        for j in range(n):
            k = (j + 1) % n
            md.face([ids[i][j], ids[i][k], ids[i + 1][k], ids[i + 1][j]], None, mat)
    if cap_ends:
        for i, sg in ((0, -1), (len(rings) - 1, 1)):
            cc = md.vert(c + a * profile[i][1])
            for j in range(n):
                tri = [ids[i][j], ids[i][(j + 1) % n], cc]
                md.face(tri if sg > 0 else tri[::-1], None, mat)


def tyre_profile(r, w):
    """Tyre section from the inner bead round the tread to the other bead (radius, axial offset)."""
    out = []
    for t in np.linspace(-math.pi / 2, math.pi / 2, 11):
        out.append((r - 0.42 * w * (1 - math.cos(t)) * 0.9 + 0.0, 0.5 * w * math.sin(t)))
    rim = r * 0.55
    return [(rim, -0.5 * w * 0.8)] + out + [(rim, 0.5 * w * 0.8)]


def wheel(md, centre, r, w, m_tyre, m_hub, m_black, n=24):
    ax = (0, 1.0, 0)
    lathe(md, centre, ax, tyre_profile(r, w), n, m_tyre)
    h = 0.5 * w * 0.80
    lathe(md, centre, ax, [(0.001, -h - 0.02), (0.05, -h - 0.02), (0.08, -h), (r * 0.56, -h), (r * 0.56, h), (0.08, h),
                           (0.05, h + 0.02), (0.001, h + 0.02)], n, m_hub)


def nose_gear(mats):
    x, y, z = S.NOSE_WHEEL
    top = np.array((x + 0.08, 0.0, 1.12))
    low = np.array((x, 0.0, z + S.NOSE_R + 0.10))
    steer = L.empty("pivot_steer_nose", tuple(low), tuple(top))
    md = L.MeshData()
    tube(md, [top + (0, 0, 0.02), low + (0, 0, 0.05)], 0.048, 0, n=14)
    tube(md, [top - (0.02, 0, 0.25), top - (0.04, 0, 0.40)], 0.062, 0, n=14)  # oleo body
    for s in (-1, 1):  # fork legs beside the tyre
        tube(md, [low + (0, s * 0.115, 0.04), (x, s * 0.115, z)], 0.022, 0, n=8, squash=1.6)
    tube(md, [low + (0, -0.125, 0.04), low + (0, 0.125, 0.04)], 0.035, 0, n=8)  # fork crown
    fender = []
    for t in np.linspace(math.radians(-20), math.radians(110), 9):
        fender.append([(x - (S.NOSE_R + 0.05) * math.sin(t) * -1, s * 0.11, z + (S.NOSE_R + 0.05) * math.cos(t)) for s in (-1, 1)])
    md.grid(fender, None, 1)
    md.grid(fender, None, 1, flip=True)
    strut = L.make_object("nose_strut", md, [mats["metal"], mats["fuse_white"]], 40.0)
    L.reparent([strut], steer)
    wpiv = L.empty("pivot_wheel_nose", (x, 0.1, z), (x, -0.1, z), parent=steer)
    md = L.MeshData()
    wheel(md, (x, 0, z), S.NOSE_R, S.NOSE_W, 0, 1, 2, n=22)
    nw = L.make_object("nose_wheel", md, [mats["tyre"], mats["hub"], mats["black"]], 45.0)
    L.reparent([nw], wpiv)
    return [strut, nw], {"steer_nose": {"p1": list(low), "p2": list(top)},
                         "wheel_nose": {"p1": [x, 0.1, z], "p2": [x, -0.1, z], "parent": "steer_nose"}}


def main_gear(side, mats):
    sn = "L" if side < 0 else "R"
    x, y, z = S.MAIN_WHEEL_X, side * S.MAIN_TRACK_Y, S.MAIN_R
    root = np.array((x - 0.05, side * 0.66, 1.10))
    foot = np.array((x, side * (S.MAIN_TRACK_Y - S.MAIN_W / 2 - 0.07), z + 0.02))
    md = L.MeshData()
    r = A.LEG_RECT[side]
    rows, k = [], 8
    for f in np.linspace(0, 1, 7):
        p = root + (foot - root) * f
        chord, th = 0.15 - 0.05 * f, 0.055 - 0.02 * f
        rows.append([p + np.array((chord * (0.5 if math.cos(t) < 0 else 0.6) * math.cos(t), 0, th * 0.5 * math.sin(t)))
                     for t in np.linspace(0, 2 * math.pi, k + 1)[:-1]])
    ids = [[md.vert(p) for p in rw] for rw in rows]
    for i in range(len(rows) - 1):
        for j in range(k):
            jj = (j + 1) % k
            q = [ids[i][j], ids[i][jj], ids[i + 1][jj], ids[i + 1][j]]
            uv = [A.uv(r, A.FUSE, i / 6, j / k), A.uv(r, A.FUSE, i / 6, (j + 1) / k), A.uv(r, A.FUSE, (i + 1) / 6, (j + 1) / k),
                  A.uv(r, A.FUSE, (i + 1) / 6, j / k)]
            md.face(q[::-1] if side > 0 else q, uv[::-1] if side > 0 else uv, 0)
    leg = L.make_object("main_leg_" + sn, md, [mats["fuse"]], 40.0)
    md = L.MeshData()
    ax = (x, side * (S.MAIN_TRACK_Y - S.MAIN_W / 2 - 0.02), z)
    lathe(md, ax, (0, side, 0), [(0.001, -0.025), (0.13, -0.025), (0.13, 0.01), (0.001, 0.01)], 20, 0)  # brake disc
    tube(md, [(x - 0.13, side * (S.MAIN_TRACK_Y - S.MAIN_W / 2 - 0.05), z + 0.06), (x - 0.10, side * (S.MAIN_TRACK_Y - S.MAIN_W / 2 - 0.05), z + 0.10)],
         0.04, 1, n=8)  # caliper
    brake = L.make_object("brake_" + sn, md, [mats["metal"], mats["black"]], 40.0)
    p1, p2 = (x, side * (S.MAIN_TRACK_Y - 0.1), z), (x, side * (S.MAIN_TRACK_Y + 0.1), z)
    if side > 0:
        p1, p2 = p2, p1
    wp = L.empty("pivot_wheel_main_" + sn, p1, p2)
    md = L.MeshData()
    wheel(md, (x, y, z), S.MAIN_R, S.MAIN_W, 0, 1, 2)
    wh = L.make_object("main_wheel_" + sn, md, [mats["tyre"], mats["hub"], mats["black"]], 45.0)
    L.reparent([wh], wp)
    return [leg, brake, wh], {"wheel_main_" + sn: {"p1": list(p1), "p2": list(p2)}}


def blade(md, phi, m_blade, m_tip):
    """One blade at angle phi round the axis (0 = straight up); clockwise rotation seen from behind."""
    cx, cz = S.PROP_X, S.THRUST_Z
    rs = np.linspace(0.24, S.PROP_R, 16)
    secs = []
    for r in rs:
        f = (r - 0.24) / (S.PROP_R - 0.24)
        chord = 0.15 + 0.10 * math.sin(min(f / 0.45, 1) * math.pi / 2) - 0.11 * max(f - 0.75, 0) / 0.25
        chord = max(chord, 0.04) if f < 0.999 else 0.03
        beta = math.radians(52 - 36 * f)
        th = 0.045 * (1 - 0.75 * f)
        pts = []
        for t in np.linspace(0, 2 * math.pi, 11)[:-1]:
            c, s = 0.5 * chord * math.cos(t), 0.5 * th * math.sin(t) * (1.0 if math.cos(t) > -0.2 else 0.6)
            # chord along the motion (+y for the top blade, LE forward), thickness along the axis
            ty = c * math.cos(beta) - s * math.sin(beta)
            tx = -c * math.sin(beta) - s * math.cos(beta)
            pts.append((tx, ty, r))
        secs.append((pts, r))
    cp, sp = math.cos(phi), math.sin(phi)
    rings = [[(cx + tx, ty * cp + rr * sp, cz - ty * sp + rr * cp) for tx, ty, rr in pts] for pts, _ in secs]
    ids = [[md.vert(p) for p in rg] for rg in rings]
    for i in range(len(rings) - 1):
        mat = m_tip if rs[i] > S.PROP_R - 0.11 else m_blade
        for j in range(10):
            k = (j + 1) % 10
            md.face([ids[i][j], ids[i][k], ids[i + 1][k], ids[i + 1][j]], None, mat)


def prop(mats):
    md = L.MeshData()
    for k in range(4):
        blade(md, k * math.pi / 2 + math.pi / 4, 0, 1)
    prof = [(0.001, S.SPINNER_TIP_X)] + [(0.27 * (1 - ((0.73 - xx) / 0.49) ** 2) ** 0.62, xx) for xx in np.linspace(0.27, 0.73, 12)]
    lathe(md, (0, 0, S.THRUST_Z), (1, 0, 0), [(r, x) for r, x in prof], 28, 2)
    ob = L.make_object("propeller", md, [mats["prop"], mats["prop_tip"], mats["spinner"]], 40.0)
    p1, p2 = (S.SPINNER_TIP_X, 0.0, S.THRUST_Z), (S.SPINNER_TIP_X + 1.0, 0.0, S.THRUST_Z)
    e = L.empty("pivot_prop", p1, p2)
    L.reparent([ob], e)
    return [ob], {"prop": {"p1": list(p1), "p2": list(p2)}}


def build(mats):
    obs, piv = [], {}
    for part in (nose_gear(mats), main_gear(-1, mats), main_gear(1, mats), prop(mats)):
        obs += part[0]
        piv.update(part[1])
    for v in piv.values():
        v["p1"] = [round(float(c), 4) for c in v["p1"]]
        v["p2"] = [round(float(c), 4) for c in v["p2"]]
    return obs, piv
