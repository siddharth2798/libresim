"""c208 cockpit: instrument panel (G1000 NXi-style: two PFDs and an MFD), standby instruments, glareshield, switch and
breaker panels. The moving controls are in c208_controls.py.

panel(mats) -> objects. Screens are separate meshes: screen_pfd_l, screen_mfd, screen_pfd_r (and face_sby_* for the
standby dials); screen_spec(name) is their aircraft.json cockpit.screens entry.
"""
import math

import numpy as np

import c208_lib as L
from c208_fuselage import tube
from c208_gear import lathe

PX0, PZ0, PZ1, LEAN = 3.56, 1.50, 2.06, 0.055  # panel face: x at the bottom, z range, lean forward at the top
NRM = np.array((PZ1 - PZ0, 0.0, LEAN)) / math.hypot(PZ1 - PZ0, LEAN)   # face normal (toward the pilot)
UP = np.array((-LEAN, 0.0, PZ1 - PZ0)) / math.hypot(PZ1 - PZ0, LEAN)  # up along the face
SCREEN_W, SCREEN_H = 0.208, 0.156
SCREENS = {"pfd_l": (-0.43, 1.86), "mfd": (0.0, 1.86), "pfd_r": (0.43, 1.86)}
SBY = {"sby_asi": (-0.215, 1.95), "sby_ai": (-0.215, 1.86), "sby_alt": (-0.215, 1.77)}
GLARE_Z = 2.075
SWITCH_Z = 1.62   # lower-left switch row centre


def face(y, z, out=0.0):
    """Point on the panel face at (y, z), pushed `out` metres toward the pilot."""
    return np.array((PX0 - LEAN * (z - PZ0) / (PZ1 - PZ0), y, z)) + NRM * out


def box(md, c, size, mat, ex=(1, 0, 0), ey=(0, 1, 0), ez=(0, 0, 1)):
    c, ex, ey, ez = (np.asarray(v, float) for v in (c, ex, ey, ez))
    h = np.asarray(size, float) / 2
    p = {(i, j, k): md.vert(c + i * h[0] * ex + j * h[1] * ey + k * h[2] * ez) for i in (-1, 1) for j in (-1, 1) for k in (-1, 1)}
    for q in ([(-1, -1, 1), (1, -1, 1), (1, 1, 1), (-1, 1, 1)], [(-1, 1, -1), (1, 1, -1), (1, -1, -1), (-1, -1, -1)],
              [(1, -1, -1), (1, 1, -1), (1, 1, 1), (1, -1, 1)], [(-1, -1, 1), (-1, 1, 1), (-1, 1, -1), (-1, -1, -1)],
              [(-1, 1, -1), (-1, 1, 1), (1, 1, 1), (1, 1, -1)], [(1, -1, -1), (1, -1, 1), (-1, -1, 1), (-1, -1, -1)]):
        md.face([p[k] for k in q], None, mat)


def on_face(md, y, z, w, h, d, mat, out=0.0):
    """A box lying on the panel face: w wide (y), h tall (along the face), d deep (toward the pilot)."""
    box(md, face(y, z, out + d / 2), (w, h, d), mat, ex=(0, 1, 0), ey=UP, ez=NRM)


def sphere(md, c, r, mat, n=10):
    lathe(md, c, (0, 0, 1), [(max(r * math.sin(a), 0.001), -r * math.cos(a)) for a in np.linspace(0, math.pi, 7)], n, mat)


def glareshield(md, mat):
    """Slab from the windshield base to a padded lip over the screens, as wide as the cabin's inner skin allows."""
    import c208_shape as S
    top, bot = [], []
    for x in np.linspace(3.04, PX0 + 0.03, 9):
        z = GLARE_Z - 0.03 * (PX0 + 0.03 - x) / 0.55
        t = S.theta_for_z(np.array(x), np.array(z))
        w = float(S.fuse_point(np.array(x), t, 1.0, 0.05)[1])
        top.append([(x, -w, z), (x, w, z)])
        bot.append([(x, -w, z - 0.035), (x, w, z - 0.035)])
    md.grid(top, None, mat)
    md.grid(bot, None, mat, flip=True)
    a, b = top[-1], bot[-1]
    md.face([md.vert(b[0]), md.vert(b[1]), md.vert(a[1]), md.vert(a[0])], None, mat)


def panel(m):
    md = L.MeshData()
    PN, GL, BZ, KY = 0, 1, 2, 3
    on_face(md, 0.0, 1.78, 1.56, 0.58, 0.04, PN, -0.04)                     # the panel itself
    glareshield(md, GL)
    for k, (y, z) in SCREENS.items():
        on_face(md, y, z, 0.275, 0.215, 0.028, BZ)
        for i in range(6):                                                    # softkeys along the bottom
            on_face(md, y - 0.095 + i * 0.038, z - 0.093, 0.026, 0.012, 0.034, KY)
        for s in (-1, 1):                                                     # knobs at the bezel corners
            lathe(md, face(y + s * 0.118, z + 0.082, 0.028), NRM, [(0.012, 0.0), (0.012, 0.012), (0.001, 0.012)], 10, KY)
    for k, (y, z) in SBY.items():
        lathe(md, face(y, z, 0.0), NRM, [(0.043, 0.0), (0.043, 0.012), (0.038, 0.014), (0.001, 0.010)], 20, BZ)
    on_face(md, 0.0, 1.665, 0.30, 0.11, 0.02, BZ)                             # audio / radio panel under the MFD
    on_face(md, -0.42, SWITCH_Z, 0.46, 0.07, 0.012, BZ)                       # switch panel (lower left)
    on_face(md, 0.42, SWITCH_Z, 0.40, 0.07, 0.012, BZ)                        # circuit breakers (lower right)
    for i in range(14):
        lathe(md, face(0.25 + i * 0.026, SWITCH_Z + (0.015 if i % 2 else -0.015), 0.012), NRM, [(0.006, 0.0), (0.006, 0.01), (0.001, 0.01)], 6, KY)
    obs = [L.make_object("panel", md, [m["panel"], m["glare"], m["bezel"], m["key"]], 40.0)]
    for k, (y, z) in SCREENS.items():                                         # the glass displays (drawn by the game)
        md = L.MeshData()
        c = face(y, z, 0.0285)
        ex, ey = np.array((0, 1.0, 0)), UP
        q = [c - ex * SCREEN_W / 2 - ey * SCREEN_H / 2, c + ex * SCREEN_W / 2 - ey * SCREEN_H / 2,
             c + ex * SCREEN_W / 2 + ey * SCREEN_H / 2, c - ex * SCREEN_W / 2 + ey * SCREEN_H / 2]
        md.face([md.vert(p) for p in q], [(0, 0), (1, 0), (1, 1), (0, 1)], 0)
        obs.append(L.make_object("screen_" + k, md, [m["screen"]], None))
    for k, (y, z) in SBY.items():
        md = L.MeshData()
        c = face(y, z, 0.013)
        ids = [md.vert(c + 0.037 * (math.cos(t) * np.array((0, 1, 0)) + math.sin(t) * UP)) for t in np.linspace(0, 2 * math.pi, 21)[:-1]]
        cc = md.vert(c)
        for i in range(len(ids)):
            md.face([ids[i], ids[(i + 1) % len(ids)], cc], None, 0)
        obs.append(L.make_object("face_" + k, md, [m["screen"]], None))
    return obs


def screen_spec(k):
    y, z = SCREENS[k]
    c = face(y, z, 0.0285)
    return {"centre": [round(float(v), 4) for v in c], "width": SCREEN_W, "height": SCREEN_H, "u_dir": [0.0, 1.0, 0.0],
            "v_dir": [round(float(v), 4) for v in UP], "normal": [round(float(v), 4) for v in NRM]}
